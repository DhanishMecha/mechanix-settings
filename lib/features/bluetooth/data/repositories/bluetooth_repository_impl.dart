import 'dart:async';

import 'package:bluez/bluez.dart';
import 'package:collection/collection.dart';
import 'package:dbus/dbus.dart';
import 'package:mechanix_settings/core/utils/app_logger.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/bluetooth_adapter.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/bluetooth_device.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/bluetooth_exceptions.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/enums.dart';
import 'package:mechanix_settings/features/bluetooth/data/repositories/bluetooth_repository.dart';

class BluetoothRepositoryImpl implements BluetoothRepository {
  static const _batteryInterface = 'org.bluez.Battery1';
  static const _batteryPercentageProperty = 'Percentage';

  /// How long to wait for BlueZ to report a requested power change.
  static const _powerChangeTimeout = Duration(seconds: 5);

  /// A MAC address with `:` or `-`, the name an unnamed device ends up with:
  /// BlueZ's default alias, or the address fallback in [_mapToBluetoothDevice].
  static final _macAddressPattern = RegExp(
    r'^([0-9A-Fa-f]{2}[:-]){5}([0-9A-Fa-f]{2})$',
  );

  final BlueZClient? _injectedClient;
  final DBusRemoteObjectManager? _injectedBatteryObjectManager;
  late BlueZClient _client;
  BlueZAdapter? _adapter;
  bool _connected = false;

  /// The adapter the user chose, which keeps its place over added ones.
  String? _chosenAddress;

  /// System bus owned by this repository (null when a client is injected).
  /// Shared by [BlueZClient] and battery tracking so only one D-Bus
  /// connection is opened.
  DBusClient? _bus;

  /// `org.bluez` object manager used to track `org.bluez.Battery1`, which the
  /// bluez package receives but does not expose.
  DBusRemoteObjectManager? _batteryObjectManager;
  StreamSubscription<DBusSignal>? _batterySub;

  /// Battery percentage keyed by BlueZ device object path.
  final Map<String, int> _batteryLevels = {};

  /// [client] and [batteryObjectManager] are injectable for tests. When a
  /// client is injected without a battery object manager, battery tracking
  /// is disabled.
  BluetoothRepositoryImpl({
    BlueZClient? client,
    DBusRemoteObjectManager? batteryObjectManager,
  }) : _injectedClient = client,
       _injectedBatteryObjectManager = batteryObjectManager;

  final _powerController = StreamController<bool>.broadcast();
  final _discoverableController = StreamController<bool>.broadcast();
  final _scanningController = StreamController<bool>.broadcast();
  final _localNameController = StreamController<String>.broadcast();
  final _devicesController =
      StreamController<List<BluetoothDevice>>.broadcast();
  final _adaptersController =
      StreamController<List<BluetoothAdapter>>.broadcast();

  StreamSubscription<List<String>>? _adapterPropsSub;
  StreamSubscription<BlueZAdapter>? _adapterAddedSub;
  StreamSubscription<BlueZAdapter>? _adapterRemovedSub;
  StreamSubscription<BlueZDevice>? _deviceAddedSub;
  StreamSubscription<BlueZDevice>? _deviceRemovedSub;
  final Map<String, StreamSubscription> _devicePropSubs = {};

  @override
  Stream<bool> get powerStream => _powerController.stream;

  @override
  Stream<bool> get discoverableStream => _discoverableController.stream;

  @override
  Stream<bool> get scanningStream => _scanningController.stream;

  @override
  Stream<List<BluetoothDevice>> get devicesStream => _devicesController.stream;

  @override
  Stream<String> get localNameStream => _localNameController.stream;

  @override
  Stream<List<BluetoothAdapter>> get adaptersStream =>
      _adaptersController.stream;

  @override
  Future<void> init() async {
    await _ensureConnected();
  }

  Future<void> _ensureConnected() async {
    if (_connected) return;

    try {
      final injectedClient = _injectedClient;
      if (injectedClient != null) {
        _client = injectedClient;
        _batteryObjectManager = _injectedBatteryObjectManager;
      } else {
        final bus = DBusClient.system();
        _bus = bus;
        _client = BlueZClient(bus: bus);
        await _client.connect();
        _batteryObjectManager = DBusRemoteObjectManager(
          bus,
          name: 'org.bluez',
          path: DBusObjectPath('/'),
        );
      }
      _connected = true;
      _followAdapterChanges();

      if (_client.adapters.isEmpty) {
        AppLogger.i('No Bluetooth adapter found');
        return;
      }

      // Start on the first adapter, the one BlueZ lists first; one added
      // while the app is open takes over, see _followAdapterChanges.
      final adapter = _client.adapters.first;
      AppLogger.i('Using first bluetooth adapter: ${adapter.address}');
      await _useAdapter(adapter);
    } catch (e, stackTrace) {
      AppLogger.e(
        'Failed to initialize Bluetooth repository: $e',
        stack: stackTrace,
      );

      // Release the bus if connecting failed so a later retry starts clean.
      if (!_connected) {
        await _bus?.close();
        _bus = null;
        _batteryObjectManager = null;
      }
    }
  }

  /// Starts using [adapter]: reports its state and follows its devices.
  /// [scanning] reports a scan this app has just started on it, which BlueZ
  /// may not have reported yet.
  Future<void> _useAdapter(
    BlueZAdapter adapter, {
    bool scanning = false,
  }) async {
    _adapter = adapter;

    // Device subscriptions belong to the previous adapter's devices.
    for (final subscription in _devicePropSubs.values) {
      subscription.cancel();
    }
    _devicePropSubs.clear();

    _setupAdapterListeners(scanning: scanning);
    _setupClientListeners();
    await _initBatteryTracking();

    await _emitDevices();
    _emitAdapters();
  }

  void _emitAdapters() {
    _adaptersController.add([
      for (final adapter in _client.adapters)
        BluetoothAdapter(
          address: adapter.address,
          name: adapter.alias,
          isInUse: adapter.address == _adapter?.address,
        ),
    ]);
  }

  /// BlueZ removes its adapter and adds it back as a new object when
  /// bluetoothd restarts, and an adapter can also appear after start-up.
  /// Follow both, so the app never keeps an adapter BlueZ no longer updates.
  /// An adapter that is added while the app is open takes over, unless the
  /// user chose another; when the adapter in use is removed, the first of
  /// those left is used.
  void _followAdapterChanges() {
    _adapterAddedSub = _client.adapterAdded.listen((adapter) async {
      final chosen = _chosenAddress;
      if (_adapter != null && chosen != null && adapter.address != chosen) {
        _emitAdapters();
        return;
      }

      try {
        AppLogger.i('Using added bluetooth adapter: ${adapter.address}');
        await _useAdapter(adapter);
      } catch (e, stack) {
        AppLogger.e('Failed to use bluetooth adapter: $e', stack: stack);
      }
    });

    _adapterRemovedSub = _client.adapterRemoved.listen((adapter) async {
      if (adapter.address != _adapter?.address) {
        _emitAdapters();
        return;
      }

      AppLogger.i('Bluetooth adapter removed: ${adapter.address}');

      // The bluez package drops the adapter from this list before reporting
      // its removal.
      final remaining = _client.adapters;
      if (remaining.isNotEmpty) {
        try {
          final first = remaining.first;
          AppLogger.i('Using remaining bluetooth adapter: ${first.address}');
          await _useAdapter(first);
          return;
        } catch (e, stack) {
          AppLogger.e('Failed to use bluetooth adapter: $e', stack: stack);
        }
      }

      _adapterPropsSub?.cancel();
      _adapterPropsSub = null;
      _adapter = null;

      _powerController.add(false);
      _discoverableController.add(false);
      _scanningController.add(false);
      _devicesController.add([]);
      _emitAdapters();
    });
  }

  Future<void> _initBatteryTracking() async {
    final manager = _batteryObjectManager;
    if (manager == null || _batterySub != null) return;

    try {
      // Subscribe before reading the snapshot so no change is missed.
      _batterySub = manager.signals.listen(
        _onBatterySignal,
        onError: (Object e, StackTrace stack) {
          AppLogger.e('Bluetooth battery signal error: $e', stack: stack);
        },
      );

      final objects = await manager.getManagedObjects();
      objects.forEach((path, interfaces) {
        final level = _readBatteryPercentage(interfaces[_batteryInterface]);
        if (level != null) {
          _batteryLevels[path.value] = level;
        }
      });
    } catch (e, stack) {
      AppLogger.e(
        'Failed to initialize bluetooth battery tracking: $e',
        stack: stack,
      );
    }
  }

  void _onBatterySignal(DBusSignal signal) {
    try {
      final bool changed;

      if (signal is DBusObjectManagerInterfacesAddedSignal) {
        final level = _readBatteryPercentage(
          signal.interfacesAndProperties[_batteryInterface],
        );
        changed =
            level != null && _setBatteryLevel(signal.changedPath.value, level);
      } else if (signal is DBusObjectManagerInterfacesRemovedSignal) {
        changed =
            signal.interfaces.contains(_batteryInterface) &&
            _batteryLevels.remove(signal.changedPath.value) != null;
      } else if (signal is DBusPropertiesChangedSignal &&
          signal.propertiesInterface == _batteryInterface) {
        final level = _readBatteryPercentage(signal.changedProperties);
        changed = level != null && _setBatteryLevel(signal.path.value, level);
      } else {
        return;
      }

      if (changed) {
        _emitDevices();
      }
    } catch (e, stack) {
      AppLogger.e(
        'Failed to handle bluetooth battery signal: $e',
        stack: stack,
      );
    }
  }

  bool _setBatteryLevel(String path, int level) {
    if (_batteryLevels[path] == level) return false;
    _batteryLevels[path] = level;
    return true;
  }

  int? _readBatteryPercentage(Map<String, DBusValue>? properties) {
    final value = properties?[_batteryPercentageProperty];
    return value is DBusByte ? value.value.clamp(0, 100) : null;
  }

  void _setupAdapterListeners({bool scanning = false}) {
    _adapterPropsSub?.cancel();

    final adapter = _adapter;
    if (adapter == null) return;

    _powerController.add(adapter.powered);
    _discoverableController.add(adapter.discoverable);
    _scanningController.add(scanning || adapter.discovering);
    _localNameController.add(adapter.alias);

    _adapterPropsSub = adapter.propertiesChanged.listen((props) {
      if (props.contains('Powered')) {
        final powered = adapter.powered;

        AppLogger.i('Bluetooth power changed: $powered');

        _powerController.add(powered);

        if (powered) {
          _setupClientListeners();
          _emitDevices();
        } else {
          _devicesController.add([]);
          _scanningController.add(false);
        }
      }

      if (props.contains('Discoverable')) {
        _discoverableController.add(adapter.discoverable);
      }

      if (props.contains('Discovering')) {
        _scanningController.add(adapter.discovering);
      }

      if (props.contains('Alias')) {
        _localNameController.add(adapter.alias);
        _emitAdapters();
      }
    });
  }

  void _setupClientListeners() {
    _deviceAddedSub?.cancel();
    _deviceAddedSub = _client.deviceAdded.listen((device) {
      if (!_isOnCurrentAdapter(device)) return;
      _subscribeToDeviceProps(device);
      _emitDevices();
    });

    _deviceRemovedSub?.cancel();
    _deviceRemovedSub = _client.deviceRemoved.listen((device) {
      if (!_isOnCurrentAdapter(device)) return;
      _devicePropSubs[device.address]?.cancel();
      _devicePropSubs.remove(device.address);
      _emitDevices();
    });

    for (final device in _client.devices.where(_isOnCurrentAdapter)) {
      _subscribeToDeviceProps(device);
    }
  }

  /// [BlueZClient.devices] holds the devices of every adapter; only those of
  /// the adapter in use are shown.
  bool _isOnCurrentAdapter(BlueZDevice device) {
    try {
      return device.adapter.address == _adapter?.address;
    } on TypeError {
      // The device's adapter is already gone: bluez's `adapter` getter
      // fails its null check.
      return false;
    }
  }

  void _subscribeToDeviceProps(BlueZDevice device) {
    if (_devicePropSubs.containsKey(device.address)) {
      return;
    }

    _devicePropSubs[device.address] = device.propertiesChanged.listen((props) {
      // Skip frequent changes like RSSI that the device list does not show.
      if (props.any(_shownDeviceProperties.contains)) {
        _emitDevices();
      }
    });
  }

  /// BlueZ device properties that [_mapToBluetoothDevice] reads.
  static const _shownDeviceProperties = {
    'Name',
    'Alias',
    'Icon',
    'Connected',
    'Paired',
  };

  Future<void> _emitDevices() async {
    final devices = await _getDevicesList();
    _devicesController.add(devices);
  }

  Future<List<BluetoothDevice>> _getDevicesList() async {
    if (!_connected) {
      return [];
    }

    final devices = <BluetoothDevice>[];

    for (final device in _client.devices.where(_isOnCurrentAdapter)) {
      final mapped = _mapToBluetoothDevice(device);

      // Ignore anonymous scanned devices that only expose MAC address.
      if (!mapped.isSaved && _macAddressPattern.hasMatch(mapped.name)) {
        continue;
      }

      devices.add(mapped);
    }

    return devices;
  }

  BluetoothDevice _mapToBluetoothDevice(BlueZDevice device) {
    final name = device.name.isNotEmpty
        ? device.name
        : device.alias.isNotEmpty
        ? device.alias
        : device.address;

    return BluetoothDevice(
      name: name,
      type: _typeFromIcon(device.icon),
      isConnected: device.connected,
      isSaved: device.paired,
      macAddress: device.address,
      batteryPercentage: device.connected
          ? _batteryLevels[device.path.value]
          : null,
    );
  }

  /// Maps BlueZ's `Icon`, which it derives from the device class or BLE
  /// appearance. The launcher's pairing dialog uses the same names.
  static BluetoothDeviceType _typeFromIcon(String icon) {
    return switch (icon) {
      'phone' => BluetoothDeviceType.mobile,
      'computer' => BluetoothDeviceType.computer,
      'audio-headset' || 'audio-headphones' => BluetoothDeviceType.headphones,
      'audio-card' || 'multimedia-player' => BluetoothDeviceType.speaker,
      'input-keyboard' => BluetoothDeviceType.keyboard,
      'input-mouse' => BluetoothDeviceType.mouse,
      'input-gaming' => BluetoothDeviceType.gamepad,
      'input-tablet' => BluetoothDeviceType.pen,
      'video-display' || 'camera-video' => BluetoothDeviceType.tv,
      'camera-photo' => BluetoothDeviceType.camera,
      'printer' => BluetoothDeviceType.printer,
      _ => BluetoothDeviceType.unknown,
    };
  }

  @override
  Future<List<BluetoothDevice>> getPairedDevices() async {
    await _ensureConnected();
    final devices = await _getDevicesList();
    return devices.where((device) => device.isSaved).toList();
  }

  @override
  Future<bool> isBluetoothEnabled() async {
    final adapter = await getBluezAdapter();
    return adapter?.powered ?? false;
  }

  @override
  Future<bool> isDiscoverable() async {
    final adapter = await getBluezAdapter();
    return adapter?.discoverable ?? false;
  }

  @override
  Future<bool> togglePower(bool enable) async {
    final adapter = await getBluezAdapter();

    if (adapter == null) {
      throw Exception('Bluetooth adapter not found');
    }

    AppLogger.i(
      'Adapter state: '
      'powered=${adapter.powered}, '
      'discovering=${adapter.discovering}',
    );

    if (adapter.powered == enable) {
      return true;
    }

    try {
      // Listen before asking, so the change cannot be missed.
      final poweredChanged = Completer<void>();
      final subscription = adapter.propertiesChanged.listen((_) {
        if (adapter.powered == enable && !poweredChanged.isCompleted) {
          poweredChanged.complete();
        }
      });

      try {
        await adapter.setPowered(enable);

        if (adapter.powered != enable) {
          await poweredChanged.future.timeout(_powerChangeTimeout);
        }
      } on TimeoutException {
        AppLogger.e('Timed out waiting for bluetooth power to change');
      } finally {
        // Cancelling a broadcast subscription takes effect at once.
        unawaited(subscription.cancel());
      }

      AppLogger.i('Bluetooth power updated. powered=${adapter.powered}');

      return adapter.powered == enable;
    } catch (e, stack) {
      AppLogger.e('Failed to toggle bluetooth power: $e', stack: stack);
      rethrow;
    }
  }

  Future<BlueZAdapter?> getBluezAdapter() async {
    await _ensureConnected();
    return _adapter;
  }

  @override
  Future<void> startDiscovery() async {
    try {
      final adapter = await getBluezAdapter();

      if (adapter == null) {
        AppLogger.e('Bluetooth adapter not found');
        return;
      }

      if (!adapter.powered) {
        return;
      }

      await _startDiscoveryOn(adapter);

      _scanningController.add(true);
    } catch (e, stack) {
      AppLogger.e('Failed to start bluetooth discovery: $e', stack: stack);
    }
  }

  Future<void> _startDiscoveryOn(BlueZAdapter adapter) async {
    if (adapter.discovering) return;

    try {
      await adapter.startDiscovery();
    } on BlueZInProgressException {
      // This app's scan already runs; BlueZ has not reported it yet.
    }
  }

  Future<void> _stopDiscoveryOn(BlueZAdapter adapter) async {
    try {
      await adapter.stopDiscovery();
    } on BlueZFailedException catch (e) {
      // BlueZ answers "Failed: No discovery started" when this app has no
      // scan of its own, e.g. it was already stopped. Nothing to stop.
      AppLogger.i('Discovery already stopped (${e.message})');
    }
  }

  @override
  Future<void> stopDiscovery() async {
    try {
      final adapter = await getBluezAdapter();

      if (adapter == null) {
        return;
      }

      await _stopDiscoveryOn(adapter);

      _scanningController.add(false);
    } catch (e, stack) {
      AppLogger.e('Failed to stop bluetooth discovery: $e', stack: stack);
    }
  }

  @override
  Future<void> pairDevice(String address) async {
    try {
      await _ensureConnected();

      final device = _findDevice(address);

      if (device == null) {
        throw Exception('Device not found: $address');
      }

      AppLogger.i(
        'Pairing with ${device.alias.isNotEmpty ? device.alias : device.address}',
      );

      await device.pair();

      await _ensureTrusted(device);

      AppLogger.i('Pair request completed for ${device.address}');
    } on DBusMethodResponseException catch (e, stack) {
      if (_pairingCancelledErrors.contains(e.errorName)) {
        AppLogger.i('Pairing cancelled for $address (${e.errorName})');
        throw const BluetoothPairingCancelledException();
      }
      AppLogger.e('Failed to pair bluetooth device: $e', stack: stack);
      rethrow;
    } catch (e, stack) {
      AppLogger.e('Failed to pair bluetooth device: $e', stack: stack);
      rethrow;
    }
  }

  /// Marks [device] trusted so it can reconnect and use its services
  /// without asking the agent again. A failure is logged, not thrown:
  /// the pairing itself has already succeeded.
  Future<void> _ensureTrusted(BlueZDevice device) async {
    if (device.trusted) return;

    try {
      await device.setTrusted(true);
      AppLogger.i('Marked bluetooth device as trusted: ${device.address}');
    } catch (e, stack) {
      AppLogger.e('Failed to trust bluetooth device: $e', stack: stack);
    }
  }

  /// BlueZ errors raised when the user cancels or rejects pairing.
  static const _pairingCancelledErrors = {
    'org.bluez.Error.AuthenticationCanceled',
    'org.bluez.Error.AuthenticationRejected',
  };

  /// BlueZ's message when the other device no longer has the pairing key.
  static const _keyMissingError = 'br-connection-key-missing';

  @override
  Future<void> connectToDevice(String address) async {
    try {
      await _ensureConnected();

      final device = _findDevice(address);

      if (device == null) {
        throw Exception('Device not found: $address');
      }

      AppLogger.i(
        'Connecting to ${device.alias.isNotEmpty ? device.alias : device.address}',
      );

      await device.connect();

      AppLogger.i('Connect request completed for ${device.address}');
    } catch (e, stack) {
      if (e is BlueZFailedException && e.message == _keyMissingError) {
        AppLogger.e('Pairing key missing for $address: $e', stack: stack);
        throw const BluetoothKeyMissingException();
      }
      AppLogger.e('Failed to connect bluetooth device: $e', stack: stack);
      rethrow;
    }
  }

  @override
  Future<void> disconnectFromDevice(String address) async {
    try {
      await _ensureConnected();

      final device = _findDevice(address);

      if (device == null) {
        throw Exception('Device not found: $address');
      }

      await device.disconnect();

      AppLogger.i(
        'Disconnect request completed for ${device.alias.isNotEmpty ? device.alias : device.address}',
      );
    } catch (e, stack) {
      AppLogger.e('Failed to disconnect bluetooth device: $e', stack: stack);
      rethrow;
    }
  }

  @override
  Future<void> forgetDevice(String address) async {
    try {
      await _ensureConnected();

      final device = _findDevice(address);

      if (device == null) {
        throw Exception('Device not found: $address');
      }

      if (_adapter == null) {
        throw Exception('Bluetooth adapter not available');
      }

      // Disconnect before removing device. BlueZ replies to Disconnect only
      // once the device is disconnected, so no extra wait is needed.
      if (device.connected) {
        await device.disconnect();
      }

      await _adapter!.removeDevice(device);

      AppLogger.i('Forgot bluetooth device: ${device.address}');
    } catch (e, stack) {
      AppLogger.e('Failed to forget bluetooth device: $e', stack: stack);
      rethrow;
    }
  }

  @override
  Future<String> getLocalDeviceName() async {
    await _ensureConnected();

    // BlueZ's Alias falls back to the system name (the hostname, or Name in
    // main.conf) when the user has not set one.
    final displayName = _adapter?.alias ?? '';

    AppLogger.i('Local bluetooth device name: $displayName');

    return displayName;
  }

  @override
  Future<void> updateLocalDeviceName(String name) async {
    try {
      await _ensureConnected();

      if (_adapter == null) {
        throw Exception('Bluetooth adapter not available');
      }

      await _adapter!.setAlias(name);

      AppLogger.i('Updated local bluetooth device name to "$name"');
    } catch (e, stack) {
      AppLogger.e('Failed to update bluetooth device name: $e', stack: stack);
      rethrow;
    }
  }

  @override
  Future<void> setDiscoverable(bool discoverable) async {
    try {
      await _ensureConnected();

      if (_adapter == null) {
        throw Exception('Bluetooth adapter not available');
      }

      await _adapter!.setDiscoverable(discoverable);

      AppLogger.i('Bluetooth discoverable set to $discoverable');
    } catch (e, stack) {
      AppLogger.e('Failed to set bluetooth discoverable: $e', stack: stack);
      rethrow;
    }
  }

  @override
  Future<void> useAdapter(String address) async {
    await _ensureConnected();

    final adapter = _client.adapters.firstWhereOrNull(
      (adapter) => adapter.address == address,
    );
    if (adapter == null) {
      throw Exception('Bluetooth adapter not found: $address');
    }

    _chosenAddress = address;
    final previous = _adapter;
    if (address == previous?.address) return;

    // The scan moves to the new adapter before the switch is reported, so
    // it carries on without a gap.
    var scanning = false;
    if (previous != null && previous.discovering) {
      try {
        await _stopDiscoveryOn(previous);
        if (adapter.powered) {
          await _startDiscoveryOn(adapter);
          scanning = true;
        }
      } catch (e, stack) {
        AppLogger.e('Failed to move bluetooth discovery: $e', stack: stack);
      }
    }

    AppLogger.i('Using chosen bluetooth adapter: $address');
    await _useAdapter(adapter, scanning: scanning);
  }

  BlueZDevice? _findDevice(String address) {
    return _client.devices.firstWhereOrNull(
      (device) => device.address == address && _isOnCurrentAdapter(device),
    );
  }

  @override
  Future<void> close() async {
    await _batterySub?.cancel();
    _batterySub = null;
    _batteryLevels.clear();
    _batteryObjectManager = null;

    await _adapterPropsSub?.cancel();
    await _adapterAddedSub?.cancel();
    await _adapterRemovedSub?.cancel();
    await _deviceAddedSub?.cancel();
    await _deviceRemovedSub?.cancel();

    for (final subscription in _devicePropSubs.values) {
      await subscription.cancel();
    }

    _devicePropSubs.clear();

    await _powerController.close();
    await _discoverableController.close();
    await _scanningController.close();
    await _localNameController.close();
    await _devicesController.close();
    await _adaptersController.close();

    if (_connected) {
      await _client.close();
    }

    // BlueZClient does not close a bus it was given, so close our own.
    await _bus?.close();
    _bus = null;

    _connected = false;
    _adapter = null;
  }
}

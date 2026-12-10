import 'dart:async';

import 'package:bluez/bluez.dart';
import 'package:dbus/dbus.dart';
import 'package:mechanix_settings/core/utils/app_logger.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/bluetooth_device.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/bluetooth_exceptions.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/enums.dart';
import 'package:mechanix_settings/features/bluetooth/data/repositories/bluetooth_repository.dart';

class BluetoothRepositoryImpl implements BluetoothRepository {
  static const _batteryInterface = 'org.bluez.Battery1';
  static const _batteryPercentageProperty = 'Percentage';

  /// How long to wait for BlueZ to report a requested power change.
  static const _powerChangeTimeout = Duration(seconds: 5);

  final BlueZClient? _injectedClient;
  final DBusRemoteObjectManager? _injectedBatteryObjectManager;
  late BlueZClient _client;
  BlueZAdapter? _adapter;
  bool _connected = false;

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
  final _devicesController =
      StreamController<List<BluetoothDevice>>.broadcast();

  StreamSubscription<List<String>>? _adapterPropsSub;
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

      if (_client.adapters.isEmpty) {
        AppLogger.i('No Bluetooth adapter found');
        return;
      }

      _adapter = _client.adapters.first;

      _setupAdapterListeners();
      _setupClientListeners();
      await _initBatteryTracking();

      await _emitDevices();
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

  void _setupAdapterListeners() {
    _adapterPropsSub?.cancel();

    final adapter = _adapter;
    if (adapter == null) return;

    _powerController.add(adapter.powered);
    _discoverableController.add(adapter.discoverable);
    _scanningController.add(adapter.discovering);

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
    });
  }

  void _setupClientListeners() {
    _deviceAddedSub?.cancel();
    _deviceAddedSub = _client.deviceAdded.listen((device) {
      _subscribeToDeviceProps(device);
      _emitDevices();
    });

    _deviceRemovedSub?.cancel();
    _deviceRemovedSub = _client.deviceRemoved.listen((device) {
      _devicePropSubs[device.address]?.cancel();
      _devicePropSubs.remove(device.address);
      _emitDevices();
    });

    for (final device in _client.devices) {
      _subscribeToDeviceProps(device);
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
    'Appearance',
    'Class',
    'UUIDs',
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
    final macRegex = RegExp(r'^([0-9A-Fa-f]{2}[:-]){5}([0-9A-Fa-f]{2})$');

    for (final device in _client.devices) {
      final mapped = _mapToBluetoothDevice(device);

      // Ignore anonymous scanned devices that only expose MAC address.
      if (!mapped.isSaved && macRegex.hasMatch(mapped.name)) {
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
      type: _typeFromAppearance(device.appearance) ?? _typeFromClass(device),
      isConnected: device.connected,
      isSaved: device.paired,
      macAddress: device.address,
      batteryPercentage: device.connected && _batteryLevels.isNotEmpty
          ? _batteryLevels[device.path.value]
          : null,
    );
  }

  static BluetoothDeviceType? _typeFromAppearance(int appearance) {
    if (appearance == 0) return null;

    final category = appearance >> 6;
    final subcategory = appearance & 0x3F;

    return switch (category) {
      0x001 => BluetoothDeviceType.mobile,
      0x002 => BluetoothDeviceType.computer,
      0x003 => BluetoothDeviceType.watch,
      // Human Interface Device
      0x00F => switch (subcategory) {
        0x01 => BluetoothDeviceType.keyboard,
        0x02 => BluetoothDeviceType.mouse,
        0x03 || 0x04 => BluetoothDeviceType.gamepad, // joystick, gamepad
        _ => null, // tablet, pen, remote, ... keep generic
      },
      // Audio Sink
      0x021 => BluetoothDeviceType.speaker,
      // Wearable Audio Device
      0x025 => switch (subcategory) {
        0x01 => BluetoothDeviceType.earbuds,
        0x02 || 0x03 || 0x04 => BluetoothDeviceType.headphones,
        _ => null,
      },
      _ => null,
    };
  }

  /// Maps the classic Class of Device, falling back to advertised services.
  BluetoothDeviceType _typeFromClass(BlueZDevice device) {
    final majorClass = (device.deviceClass >> 8) & 0x1F;
    final minorClass = (device.deviceClass >> 2) & 0x3F;

    final uuids = device.uuids
        .map((uuid) => uuid.toString().toLowerCase())
        .toList();

    // Common Bluetooth service UUIDs
    final hasAudioSink = uuids.any((u) => u.contains('110b'));
    final hasAudioSource = uuids.any((u) => u.contains('110a'));
    final hasHeadset = uuids.any((u) => u.contains('1108'));
    final hasHandsFree = uuids.any((u) => u.contains('111e'));
    final hasAvRemote = uuids.any((u) => u.contains('110e'));
    final hasPnP = uuids.any((u) => u.contains('1200'));
    final hasHid = uuids.any((u) => u.contains('1124') || u.contains('1812'));

    BluetoothDeviceType type = BluetoothDeviceType.unknown;

    switch (majorClass) {
      // Computer
      case 0x01:
        type = BluetoothDeviceType.computer;
        break;

      // Phone
      case 0x02:
        type = BluetoothDeviceType.mobile;
        break;

      // Audio / Video
      case 0x04: // Audio / Video
        switch (minorClass) {
          case 0x01: // Wearable headset
          case 0x02: // Hands-free
          case 0x06: // Headphones
            type = BluetoothDeviceType.headphones;
            break;

          case 0x05: // Loudspeaker
          case 0x0A: // HiFi audio
            type = BluetoothDeviceType.speaker;
            break;

          case 0x08:
            type = BluetoothDeviceType.car;
            break;

          case 0x04:
            type = BluetoothDeviceType.tv;
            break;

          default:
            // Unspecified or other minor class: call support means
            // headphones, audio-only means speaker.
            if (hasHeadset || hasHandsFree) {
              type = BluetoothDeviceType.headphones;
            } else if (hasAudioSink || hasAudioSource || hasAvRemote) {
              type = BluetoothDeviceType.speaker;
            }
        }
        break;

      // Peripheral
      case 0x05:
        final subtype = minorClass & 0x0F;
        if (subtype == 0x01 || subtype == 0x02) {
          type = BluetoothDeviceType.gamepad; // joystick, gamepad
        } else if (minorClass & 0x10 != 0) {
          type = BluetoothDeviceType.keyboard; // includes keyboard+mouse combos
        } else if (minorClass & 0x20 != 0) {
          type = BluetoothDeviceType.mouse;
        }
        break;

      // Wearable
      case 0x07:
        if (minorClass == 0x01) {
          type = BluetoothDeviceType.watch; // wristwatch
        }
        break;

      default:
        // Fallback using advertised services.
        if (hasHeadset || hasHandsFree) {
          type = BluetoothDeviceType.headphones;
        } else if (hasAudioSink || hasAudioSource || hasAvRemote) {
          type = BluetoothDeviceType.speaker;
        } else if (hasPnP && !hasHid) {
          // Input devices also advertise PnP; don't show them as computers.
          type = BluetoothDeviceType.computer;
        } else {
          type = BluetoothDeviceType.unknown;
        }
    }

    return type;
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

      if (adapter.discovering) {
        _scanningController.add(true);
        return;
      }

      await adapter.startDiscovery();

      _scanningController.add(true);
    } catch (e, stack) {
      AppLogger.e('Failed to start bluetooth discovery: $e', stack: stack);
    }
  }

  @override
  Future<void> stopDiscovery() async {
    try {
      final adapter = await getBluezAdapter();

      if (adapter == null) {
        return;
      }

      try {
        await adapter.stopDiscovery();
      } catch (e) {
        // Ignore BlueZ race condition.
        if (e.toString().contains('No discovery started')) {
          AppLogger.i('Discovery already stopped');
        } else {
          rethrow;
        }
      }

      _scanningController.add(false);
    } catch (e, stack) {
      AppLogger.e('Failed to stop bluetooth discovery: $e', stack: stack);
    }
  }

  @override
  Future<void> pairDevice(String addressOrName) async {
    try {
      await _ensureConnected();

      final device = _findDevice(addressOrName);

      if (device == null) {
        throw Exception('Device not found: $addressOrName');
      }

      AppLogger.i(
        'Pairing with ${device.alias.isNotEmpty ? device.alias : device.address}',
      );

      await device.pair();

      await _ensureTrusted(device);

      AppLogger.i('Pair request completed for ${device.address}');
    } on DBusMethodResponseException catch (e, stack) {
      if (_pairingCancelledErrors.contains(e.errorName)) {
        AppLogger.i('Pairing cancelled for $addressOrName (${e.errorName})');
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

  @override
  Future<void> connectToDevice(String addressOrName) async {
    try {
      await _ensureConnected();

      final device = _findDevice(addressOrName);

      if (device == null) {
        throw Exception('Device not found: $addressOrName');
      }

      AppLogger.i(
        'Connecting to ${device.alias.isNotEmpty ? device.alias : device.address}',
      );

      await device.connect();

      AppLogger.i('Connect request completed for ${device.address}');
    } catch (e, stack) {
      AppLogger.e('Failed to connect bluetooth device: $e', stack: stack);
      rethrow;
    }
  }

  @override
  Future<void> disconnectFromDevice(String addressOrName) async {
    try {
      await _ensureConnected();

      final device = _findDevice(addressOrName);

      if (device == null) {
        throw Exception('Device not found: $addressOrName');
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
  Future<void> forgetDevice(String addressOrName) async {
    try {
      await _ensureConnected();

      final device = _findDevice(addressOrName);

      if (device == null) {
        throw Exception('Device not found: $addressOrName');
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

    final alias = _adapter?.alias;
    final name = _adapter?.name;
    final displayName = (alias != null && alias.isNotEmpty)
        ? alias
        : (name != null && name.isNotEmpty)
        ? name
        : 'comet';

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

  BlueZDevice? _findDevice(String addressOrName) {
    try {
      return _client.devices.firstWhere(
        (device) =>
            device.address == addressOrName ||
            device.name == addressOrName ||
            device.alias == addressOrName,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> close() async {
    await _batterySub?.cancel();
    _batterySub = null;
    _batteryLevels.clear();
    _batteryObjectManager = null;

    await _adapterPropsSub?.cancel();
    await _deviceAddedSub?.cancel();
    await _deviceRemovedSub?.cancel();

    for (final subscription in _devicePropSubs.values) {
      await subscription.cancel();
    }

    _devicePropSubs.clear();

    await _powerController.close();
    await _discoverableController.close();
    await _scanningController.close();
    await _devicesController.close();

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

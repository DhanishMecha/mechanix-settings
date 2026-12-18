import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:collection/collection.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/features/bluetooth/data/repositories/bluetooth_repository.dart';
import 'package:mechanix_settings/features/bluetooth/blocs/bluetooth_event.dart';
import 'package:mechanix_settings/features/bluetooth/blocs/bluetooth_state.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/bluetooth_adapter.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/bluetooth_device.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/bluetooth_exceptions.dart';

import '../../../core/utils/app_logger.dart';

export 'bluetooth_event.dart';
export 'bluetooth_state.dart';

/// Starts with [BluetoothState.isLoading] set and loads only when its owner
/// adds [LoadBluetooth]: `main.dart` does so when it creates it. Anything else
/// that creates this bloc must add it too, or its switch stays disabled.
class BluetoothBloc extends Bloc<BluetoothEvent, BluetoothState> {
  final BluetoothRepository _repository;

  // Real-time BlueZ streams.
  StreamSubscription? _powerSub;
  StreamSubscription? _scanningSub;
  StreamSubscription? _discoverableSub;
  StreamSubscription<List<BluetoothDevice>>? _devicesSub;
  StreamSubscription<String>? _localNameSub;
  StreamSubscription<List<BluetoothAdapter>>? _adaptersSub;

  /// Whether the Bluetooth page is open and wants discovery running: set by
  /// [ScanBluetoothDevices], cleared by [StopBluetoothDiscovery].
  bool _scanWanted = false;

  /// Whether an adapter switch is under way: the device list still shows
  /// the old adapter's devices, so taps on them are ignored meanwhile.
  bool _switchingAdapter = false;

  BluetoothBloc(this._repository)
    : super(const BluetoothState(isLoading: true)) {
    // User actions.
    on<LoadBluetooth>(_onLoadBluetooth);
    on<ToggleBluetoothPower>(_onToggleBluetoothPower);
    on<ToggleBluetoothDiscoverable>(_onToggleBluetoothDiscoverable);
    on<ScanBluetoothDevices>(_onScanBluetoothDevices);
    on<ConnectToDeviceEvent>(_onConnectToDevice);
    on<DisconnectFromDeviceEvent>(_onDisconnectFromDevice);
    on<ForgetDeviceEvent>(_onForgetDevice);
    on<RenameLocalDeviceEvent>(_onRenameLocalDevice);
    // One switch at a time, so quick picks end on the last one.
    on<SelectBluetoothAdapter>(
      _onSelectBluetoothAdapter,
      transformer: sequential(),
    );

    // Internal events from repository streams.
    on<BluetoothPowerChanged>(_onPowerChanged);
    on<BluetoothScanningChanged>(_onScanningChanged);
    on<BluetoothDiscoverableChanged>(_onDiscoverableChanged);
    on<BluetoothDevicesUpdated>(_onDevicesChanged);
    on<BluetoothLocalNameChanged>(_onLocalNameChanged);
    on<BluetoothAdaptersUpdated>(_onAdaptersUpdated);
    on<StopBluetoothDiscovery>(_onStopBluetoothDiscovery);
  }

  /// Initializes Bluetooth and listens for BlueZ state changes.
  ///
  /// Loads:
  /// - Bluetooth power state
  /// - Local adapter name
  /// - Previously paired devices
  ///
  /// It starts discovery only if the Bluetooth page is already open: the page
  /// may ask for a scan before loading has found Bluetooth on.
  Future<void> _onLoadBluetooth(
    LoadBluetooth event,
    Emitter<BluetoothState> emit,
  ) async {
    try {
      // Cancel old subscriptions first
      await _powerSub?.cancel();
      await _scanningSub?.cancel();
      await _discoverableSub?.cancel();
      await _devicesSub?.cancel();
      await _localNameSub?.cancel();
      await _adaptersSub?.cancel();

      // Listen for adapter power changes.
      _powerSub = _repository.powerStream.listen((isOn) {
        if (!isClosed) {
          add(BluetoothPowerChanged(isOn));
        }
      });

      // Listen for discovery start/stop changes.
      _scanningSub = _repository.scanningStream.listen((isScanning) {
        if (!isClosed) {
          add(BluetoothScanningChanged(isScanning));
        }
      });

      // Listen for adapter discoverable changes.
      _discoverableSub = _repository.discoverableStream.listen((
        isDiscoverable,
      ) {
        if (!isClosed) {
          add(BluetoothDiscoverableChanged(isDiscoverable));
        }
      });

      // Listen for paired and discovered device updates.
      _devicesSub = _repository.devicesStream.listen((devices) {
        if (!isClosed) {
          add(BluetoothDevicesUpdated(devices));
        }
      });

      // Listen for the adapter's name, which can change outside the app
      // and is unknown until an adapter appears.
      _localNameSub = _repository.localNameStream.listen((name) {
        if (!isClosed) {
          add(BluetoothLocalNameChanged(name));
        }
      });

      // Listen for the adapters to choose from.
      _adaptersSub = _repository.adaptersStream.listen((adapters) {
        if (!isClosed) {
          add(BluetoothAdaptersUpdated(adapters));
        }
      });

      // Initialize after subscribing: the repository reports the first
      // state, including devices BlueZ already knows, while it initializes.
      await _repository.init();

      final isPowered = await _repository.isBluetoothEnabled();
      final localDeviceName = await _repository.getLocalDeviceName();
      final isDiscoverable = isPowered
          ? await _repository.isDiscoverable()
          : false;

      final pairedDevices = isPowered
          ? await _repository.getPairedDevices()
          : <BluetoothDevice>[];

      emit(
        state.copyWith(
          isLoading: false,
          isBluetoothOn: isPowered,
          localDeviceName: localDeviceName,
          isDiscoverable: isDiscoverable,
          pairedDevices: pairedDevices,
        ),
      );

      if (isPowered) {
        await _startDiscoveryIfWanted();
      }
    } catch (e, stackTrace) {
      AppLogger.e('Failed to load bluetooth devices: $e', stack: stackTrace);
      // Show the page anyway, rather than a loader that never ends.
      emit(state.copyWith(isLoading: false));
    }
  }

  /// Moves the switch at once, so it does not jump back while BlueZ
  /// applies the change, and moves it back if the change fails.
  ///
  /// Turning Bluetooth on here also makes this device discoverable, until
  /// BlueZ's DiscoverableTimeout (180 s by default) ends it.
  Future<void> _onToggleBluetoothPower(
    ToggleBluetoothPower event,
    Emitter<BluetoothState> emit,
  ) async {
    emit(state.copyWith(isBluetoothOn: event.isEnabled, error: null));

    try {
      if (await _repository.togglePower(event.isEnabled)) {
        if (event.isEnabled) await _makeDiscoverable();
        return;
      }
    } catch (e, stackTrace) {
      AppLogger.e('Failed to toggle bluetooth: $e', stack: stackTrace);
    }

    emit(
      state.copyWith(
        isBluetoothOn: !event.isEnabled,
        error: BluetoothFailure(
          type: BluetoothErrorType.powerToggleFailed,
          data: {'isOn': event.isEnabled},
        ),
      ),
    );
  }

  /// Bluetooth is already on at this point, so a failure is only logged.
  Future<void> _makeDiscoverable() async {
    try {
      await _repository.setDiscoverable(true);
    } catch (e, stackTrace) {
      AppLogger.e(
        'Failed to make bluetooth discoverable: $e',
        stack: stackTrace,
      );
    }
  }

  /// Moves the switch at once, and moves it back if the change fails.
  Future<void> _onToggleBluetoothDiscoverable(
    ToggleBluetoothDiscoverable event,
    Emitter<BluetoothState> emit,
  ) async {
    emit(state.copyWith(isDiscoverable: event.isDiscoverable, error: null));

    try {
      await _repository.setDiscoverable(event.isDiscoverable);
    } catch (e, stackTrace) {
      AppLogger.e('Failed to toggle discoverable: $e', stack: stackTrace);

      emit(
        state.copyWith(
          isDiscoverable: !event.isDiscoverable,
          error: const BluetoothFailure(
            type: BluetoothErrorType.discoverableFailed,
          ),
        ),
      );
    }
  }

  Future<void> _onScanBluetoothDevices(
    ScanBluetoothDevices event,
    Emitter<BluetoothState> emit,
  ) async {
    _scanWanted = true;

    try {
      if (!state.isBluetoothOn) {
        return;
      }

      await _startDiscoveryIfWanted();
    } catch (e, stackTrace) {
      AppLogger.e('Failed to start bluetooth discovery: $e', stack: stackTrace);
    }
  }

  /// Handles device connection request.
  ///
  /// Pairs the device first if it is not saved, then connects it.
  /// BlueZ then reports the connected state through devicesStream.
  ///
  /// The connectingDevices set is used to display the loader in UI.
  Future<void> _onConnectToDevice(
    ConnectToDeviceEvent event,
    Emitter<BluetoothState> emit,
  ) async {
    final macAddress = event.device.macAddress;

    if (_switchingAdapter || state.connectingDevices.contains(macAddress)) {
      return;
    }

    final isAlreadyConnected = state.pairedDevices.any(
      (device) => device.macAddress == macAddress && device.isConnected,
    );

    if (isAlreadyConnected) {
      return;
    }

    final updatedConnecting = {...state.connectingDevices, macAddress};

    emit(state.copyWith(connectingDevices: updatedConnecting, error: null));

    if (!event.device.isSaved) {
      try {
        await _repository.pairDevice(macAddress);
      } on BluetoothPairingCancelledException {
        // The user cancelled or rejected pairing: stop the loader, no error.
        final updatedConnecting = {...state.connectingDevices}
          ..remove(macAddress);

        emit(state.copyWith(connectingDevices: updatedConnecting));
        return;
      } catch (e, stackTrace) {
        AppLogger.e('Failed to pair bluetooth device: $e', stack: stackTrace);

        final updatedConnecting = {...state.connectingDevices}
          ..remove(macAddress);

        emit(
          state.copyWith(
            connectingDevices: updatedConnecting,
            error: BluetoothFailure(
              type: BluetoothErrorType.pairingFailed,
              data: {'deviceName': event.device.name},
            ),
          ),
        );
        return;
      }
    }

    try {
      await _repository.connectToDevice(macAddress);
    } on BluetoothKeyMissingException {
      final updatedConnecting = {...state.connectingDevices}
        ..remove(macAddress);

      emit(
        state.copyWith(
          connectingDevices: updatedConnecting,
          error: BluetoothFailure(
            type: BluetoothErrorType.pairingLost,
            data: {'deviceName': event.device.name, 'macAddress': macAddress},
          ),
        ),
      );
    } catch (e, stackTrace) {
      AppLogger.e(
        'Failed to connect to bluetooth device: $e',
        stack: stackTrace,
      );

      final updatedConnecting = {...state.connectingDevices}
        ..remove(macAddress);

      emit(
        state.copyWith(
          connectingDevices: updatedConnecting,
          error: BluetoothFailure(
            type: BluetoothErrorType.connectionFailed,
            data: {'deviceName': event.device.name},
          ),
        ),
      );
    }
  }

  Future<void> _onDisconnectFromDevice(
    DisconnectFromDeviceEvent event,
    Emitter<BluetoothState> emit,
  ) async {
    _clearError(emit);

    try {
      await _repository.disconnectFromDevice(event.device.macAddress);
    } catch (e, stackTrace) {
      AppLogger.e(
        'Failed to disconnect bluetooth device: $e',
        stack: stackTrace,
      );

      emit(
        state.copyWith(
          error: BluetoothFailure(
            type: BluetoothErrorType.disconnectFailed,
            data: {'deviceName': event.device.name},
          ),
        ),
      );
    }
  }

  Future<void> _onForgetDevice(
    ForgetDeviceEvent event,
    Emitter<BluetoothState> emit,
  ) async {
    _clearError(emit);

    try {
      await _repository.forgetDevice(event.device.macAddress);
    } catch (e, stackTrace) {
      AppLogger.e('Failed to forget bluetooth device: $e', stack: stackTrace);

      emit(
        state.copyWith(
          error: BluetoothFailure(
            type: BluetoothErrorType.forgetFailed,
            data: {'deviceName': event.device.name},
          ),
        ),
      );
    }
  }

  Future<void> _onRenameLocalDevice(
    RenameLocalDeviceEvent event,
    Emitter<BluetoothState> emit,
  ) async {
    _clearError(emit);

    try {
      await _repository.updateLocalDeviceName(event.name);
      emit(state.copyWith(localDeviceName: event.name));
    } catch (e, stackTrace) {
      AppLogger.e('Failed to rename bluetooth device: $e', stack: stackTrace);

      emit(
        state.copyWith(
          error: const BluetoothFailure(type: BluetoothErrorType.renameFailed),
        ),
      );
    }
  }

  /// The repository then reports the new adapter's state through its
  /// streams, as for an adapter that is plugged in, and moves a running scan
  /// to it.
  ///
  /// Not while a device pairs or connects: BlueZ would go on with it on the
  /// adapter left behind, out of the app's sight.
  Future<void> _onSelectBluetoothAdapter(
    SelectBluetoothAdapter event,
    Emitter<BluetoothState> emit,
  ) async {
    if (state.connectingDevices.isNotEmpty) {
      AppLogger.i('Not switching bluetooth adapter while a device connects');
      return;
    }

    _clearError(emit);
    _switchingAdapter = true;

    try {
      await _repository.useAdapter(event.address);
    } catch (e, stackTrace) {
      AppLogger.e('Failed to switch bluetooth adapter: $e', stack: stackTrace);

      emit(
        state.copyWith(
          error: const BluetoothFailure(
            type: BluetoothErrorType.adapterSwitchFailed,
          ),
        ),
      );
    } finally {
      _switchingAdapter = false;
    }
  }

  /// A device that was connecting belongs to the adapter left behind, so
  /// its loader goes when another adapter takes over.
  void _onAdaptersUpdated(
    BluetoothAdaptersUpdated event,
    Emitter<BluetoothState> emit,
  ) {
    String? inUse(List<BluetoothAdapter> adapters) =>
        adapters.firstWhereOrNull((adapter) => adapter.isInUse)?.address;
    final switched = inUse(event.adapters) != inUse(state.adapters);

    emit(
      state.copyWith(
        adapters: event.adapters,
        connectingDevices: switched ? {} : null,
      ),
    );
  }

  void _clearError(Emitter<BluetoothState> emit) {
    if (state.error != null) {
      emit(state.copyWith(error: null));
    }
  }

  // Updates Bluetooth power state.
  //
  // When Bluetooth is disabled:
  // - Stops the scanning state.
  // - Clears discoverable state and device lists.
  //
  // When Bluetooth is enabled again:
  // - Restarts Bluetooth discovery, if the Bluetooth page is open.
  Future<void> _onPowerChanged(
    BluetoothPowerChanged event,
    Emitter emit,
  ) async {
    emit(state.copyWith(isBluetoothOn: event.isOn));

    if (!event.isOn) {
      emit(
        state.copyWith(
          isScanning: false,
          isDiscoverable: false,
          pairedDevices: [],
          discoveredDevices: [],
          connectingDevices: {},
        ),
      );

      return;
    }

    // Bluetooth has been powered on again. The repository sends the
    // device list itself, through devicesStream.
    try {
      await _startDiscoveryIfWanted();
    } catch (e, stackTrace) {
      AppLogger.e(
        'Failed to restart Bluetooth discovery after power on: $e',
        stack: stackTrace,
      );
    }
  }

  void _onDiscoverableChanged(
    BluetoothDiscoverableChanged event,
    Emitter<BluetoothState> emit,
  ) {
    emit(state.copyWith(isDiscoverable: event.isDiscoverable));
  }

  void _onLocalNameChanged(
    BluetoothLocalNameChanged event,
    Emitter<BluetoothState> emit,
  ) {
    emit(state.copyWith(localDeviceName: event.name));
  }

  // Updates scanning indicator shown in the UI.
  void _onScanningChanged(
    BluetoothScanningChanged event,
    Emitter<BluetoothState> emit,
  ) {
    emit(state.copyWith(isScanning: event.isScanning));
  }

  /// Handles device list updates received from BlueZ.
  ///
  /// Separates devices into:
  /// - Paired devices
  /// - Discovered devices
  ///
  /// Removes loading state once BlueZ reports the device as connected.
  void _onDevicesChanged(
    BluetoothDevicesUpdated event,
    Emitter<BluetoothState> emit,
  ) {
    final paired = event.devices.where((device) => device.isSaved).toList();
    final discovered = event.devices
        .where((device) => !device.isSaved)
        .toList();

    final connectedMacs = paired
        .where((device) => device.isConnected)
        .map((device) => device.macAddress)
        .toSet();

    final updatedConnecting = {...state.connectingDevices}
      ..removeWhere(connectedMacs.contains);

    emit(
      state.copyWith(
        pairedDevices: paired,
        discoveredDevices: discovered,
        connectingDevices: updatedConnecting,
      ),
    );
  }

  Future<void> _onStopBluetoothDiscovery(
    StopBluetoothDiscovery event,
    Emitter<BluetoothState> emit,
  ) async {
    _scanWanted = false;

    try {
      await _repository.stopDiscovery();
    } catch (e, stackTrace) {
      AppLogger.e('Failed to stop bluetooth discovery: $e', stack: stackTrace);
    }
  }

  /// Starts discovery if the Bluetooth page is open.
  ///
  /// Events of different types run at the same time, so the page can close
  /// while BlueZ is still starting discovery, and its stop can arrive first.
  /// Checking again afterwards stops the scan that nothing wants any more.
  Future<void> _startDiscoveryIfWanted() async {
    if (!_scanWanted) {
      return;
    }

    await _repository.startDiscovery();

    if (!_scanWanted) {
      await _repository.stopDiscovery();
    }
  }

  /// Releases stream subscriptions and Bluetooth resources.
  @override
  Future<void> close() async {
    await _powerSub?.cancel();
    await _scanningSub?.cancel();
    await _discoverableSub?.cancel();
    await _devicesSub?.cancel();
    await _localNameSub?.cancel();
    await _adaptersSub?.cancel();

    await _repository.close();

    return super.close();
  }
}

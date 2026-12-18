import 'package:equatable/equatable.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/bluetooth_adapter.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/bluetooth_device.dart';

enum BluetoothErrorType {
  connectionFailed,

  /// The other device forgot the pairing; it must be forgotten here and
  /// paired again.
  pairingLost,
  pairingFailed,
  disconnectFailed,
  forgetFailed,
  powerToggleFailed,
  discoverableFailed,
  renameFailed,
  adapterSwitchFailed,
}

class BluetoothFailure extends Equatable {
  final BluetoothErrorType type;
  final Map<String, dynamic>? data;

  const BluetoothFailure({required this.type, this.data});

  @override
  List<Object?> get props => [type, data];
}

class BluetoothState extends Equatable {
  static const _unset = Object();

  /// Whether BlueZ has not answered yet, so the power state is not known.
  final bool isLoading;

  final bool isBluetoothOn;
  final bool isScanning;
  final bool isDiscoverable;
  final List<BluetoothDevice> pairedDevices;
  final List<BluetoothDevice> discoveredDevices;

  /// Devices currently trying to connect
  final Set<String> connectingDevices;

  final String localDeviceName;
  final List<BluetoothAdapter> adapters;
  final BluetoothFailure? error;

  const BluetoothState({
    this.isLoading = false,
    this.isBluetoothOn = false,
    this.isScanning = false,
    this.isDiscoverable = false,
    this.pairedDevices = const [],
    this.discoveredDevices = const [],
    this.connectingDevices = const {},
    this.localDeviceName = '',
    this.adapters = const [],
    this.error,
  });

  /// Whether Bluetooth has loaded and is on: what the page needs before it
  /// shows anything below the switch.
  bool get isKnownOn => isBluetoothOn && !isLoading;

  BluetoothState copyWith({
    bool? isLoading,
    bool? isBluetoothOn,
    bool? isScanning,
    bool? isDiscoverable,
    List<BluetoothDevice>? pairedDevices,
    List<BluetoothDevice>? discoveredDevices,
    Set<String>? connectingDevices,
    String? localDeviceName,
    List<BluetoothAdapter>? adapters,
    Object? error = _unset,
  }) {
    return BluetoothState(
      isLoading: isLoading ?? this.isLoading,
      isBluetoothOn: isBluetoothOn ?? this.isBluetoothOn,
      isScanning: isScanning ?? this.isScanning,
      isDiscoverable: isDiscoverable ?? this.isDiscoverable,
      pairedDevices: pairedDevices ?? this.pairedDevices,
      discoveredDevices: discoveredDevices ?? this.discoveredDevices,
      connectingDevices: connectingDevices ?? this.connectingDevices,
      localDeviceName: localDeviceName ?? this.localDeviceName,
      adapters: adapters ?? this.adapters,
      error: error == _unset ? this.error : error as BluetoothFailure?,
    );
  }

  @override
  List<Object?> get props => [
    isLoading,
    isBluetoothOn,
    isScanning,
    isDiscoverable,
    pairedDevices,
    discoveredDevices,
    connectingDevices,
    localDeviceName,
    adapters,
    error,
  ];
}

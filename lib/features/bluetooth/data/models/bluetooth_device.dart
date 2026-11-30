import 'package:equatable/equatable.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/enums.dart';

class BluetoothDevice extends Equatable {
  final String name;
  final String deviceName;
  final BluetoothDeviceType type;
  final bool isConnected;
  final bool isConnecting;
  final bool isSaved;
  final String macAddress;
  final int? batteryPercentage;

  const BluetoothDevice({
    required this.name,
    required this.deviceName,
    required this.type,
    this.isConnected = false,
    this.isConnecting = false,
    this.isSaved = false,
    this.macAddress = '',
    this.batteryPercentage,
  });

  BluetoothDevice copyWith({
    String? name,
    String? deviceName,
    BluetoothDeviceType? type,
    bool? isConnected,
    bool? isConnecting,
    bool? isSaved,
    String? macAddress,
    int? batteryPercentage,
  }) {
    return BluetoothDevice(
      name: name ?? this.name,
      deviceName: deviceName ?? this.deviceName,
      type: type ?? this.type,
      isConnected: isConnected ?? this.isConnected,
      isConnecting: isConnecting ?? this.isConnecting,
      isSaved: isSaved ?? this.isSaved,
      macAddress: macAddress ?? this.macAddress,
      batteryPercentage: batteryPercentage ?? this.batteryPercentage,
    );
  }

  @override
  List<Object?> get props => [
    name,
    deviceName,
    type,
    isConnected,
    isConnecting,
    isSaved,
    macAddress,
    batteryPercentage,
  ];
}

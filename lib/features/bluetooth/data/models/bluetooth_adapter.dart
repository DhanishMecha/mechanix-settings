import 'package:equatable/equatable.dart';

/// A Bluetooth adapter of this device, as offered for choosing.
class BluetoothAdapter extends Equatable {
  final String address;

  /// BlueZ's alias, which adapters usually share: the system name.
  final String name;

  /// Whether the app works through this adapter.
  final bool isInUse;

  const BluetoothAdapter({
    required this.address,
    required this.name,
    this.isInUse = false,
  });

  @override
  List<Object?> get props => [address, name, isInUse];
}

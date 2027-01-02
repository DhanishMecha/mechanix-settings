import 'package:equatable/equatable.dart';

/// A Wi-Fi adapter of this device, as offered for choosing.
class WifiAdapter extends Equatable {
  /// The network interface, e.g. `wlan0`: tells adapters apart.
  final String interface;

  /// The permanent hardware address; the one in use may be randomised.
  final String address;

  /// Whether the app works through this adapter.
  final bool isInUse;

  const WifiAdapter({
    required this.interface,
    required this.address,
    this.isInUse = false,
  });

  @override
  List<Object?> get props => [interface, address, isInUse];
}

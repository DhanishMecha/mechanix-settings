import 'package:equatable/equatable.dart';
import 'package:mechanix_settings/features/wireless/data/models/enums.dart';
import 'package:mechanix_settings/features/wireless/data/models/wifi_network.dart';
import 'package:nm/nm.dart';

abstract class WirelessEvent extends Equatable {
  const WirelessEvent();

  @override
  List<Object?> get props => [];
}

class InitWifi extends WirelessEvent {}

class LoadWireless extends WirelessEvent {
  final bool requestScan;
  const LoadWireless({this.requestScan = true});

  @override
  List<Object?> get props => [requestScan];
}

class ToggleWirelessPower extends WirelessEvent {
  final bool isEnabled;
  const ToggleWirelessPower(this.isEnabled);

  @override
  List<Object?> get props => [isEnabled];
}

class ScanNetworks extends WirelessEvent {
  const ScanNetworks();
}

class ConnectToNetworkEvent extends WirelessEvent {
  final String name;
  const ConnectToNetworkEvent(this.name);

  @override
  List<Object?> get props => [name];
}

class AddNetworkEvent extends WirelessEvent {
  final String name;
  final WirelessSecurity security;
  final String? password;

  const AddNetworkEvent(this.name, this.security, {this.password});

  @override
  List<Object?> get props => [name, security, password];
}

class UpdateNetworkSettingsEvent extends WirelessEvent {
  final WifiNetwork network;
  const UpdateNetworkSettingsEvent(this.network);

  @override
  List<Object?> get props => [network];
}

class UpdateIPSettingsEvent extends WirelessEvent {
  final WifiNetwork network;
  final IPv4ConfigType ipConfigType;
  final String ipAddress;
  final String subnetMask;
  final String router;

  const UpdateIPSettingsEvent({
    required this.network,
    required this.ipConfigType,
    required this.ipAddress,
    required this.subnetMask,
    required this.router,
  });

  @override
  List<Object?> get props => [
    network,
    ipConfigType,
    ipAddress,
    subnetMask,
    router,
  ];
}

class UpdateIPv6SettingsEvent extends WirelessEvent {
  final WifiNetwork network;
  final IPv6ConfigType ipv6ConfigType;
  final String ipv6Address;
  final int ipv6Prefix;
  final String ipv6Gateway;

  const UpdateIPv6SettingsEvent({
    required this.network,
    required this.ipv6ConfigType,
    required this.ipv6Address,
    required this.ipv6Prefix,
    required this.ipv6Gateway,
  });

  @override
  List<Object?> get props => [
    network,
    ipv6ConfigType,
    ipv6Address,
    ipv6Prefix,
    ipv6Gateway,
  ];
}

class UpdateDNSSettingsEvent extends WirelessEvent {
  final WifiNetwork network;
  final DNSConfigType dnsConfigType;
  final List<String> dnsServers;
  final List<String> dnsSearchDomains;

  const UpdateDNSSettingsEvent({
    required this.network,
    required this.dnsConfigType,
    required this.dnsServers,
    required this.dnsSearchDomains,
  });

  @override
  List<Object?> get props => [
    network,
    dnsConfigType,
    dnsServers,
    dnsSearchDomains,
  ];
}

class ForgetNetworkEvent extends WirelessEvent {
  final WifiNetwork network;

  const ForgetNetworkEvent(this.network);
}

class ConnectivityStateChangedEvent extends WirelessEvent {
  final NetworkManagerConnectivityState connectivityState;

  const ConnectivityStateChangedEvent(this.connectivityState);

  @override
  List<Object?> get props => [connectivityState];
}

/// Adapters were added, removed, renamed, or became managed or unmanaged.
class WifiAdaptersChanged extends WirelessEvent {
  const WifiAdaptersChanged();
}

/// Works through the adapter with [interface] from now on, until the app
/// closes.
class SelectWifiAdapter extends WirelessEvent {
  final String interface;

  const SelectWifiAdapter(this.interface);

  @override
  List<Object?> get props => [interface];
}

/// Starts periodic Wi-Fi scanning on behalf of a visible screen that shows
/// the network list.
class StartPeriodicScan extends WirelessEvent {
  const StartPeriodicScan();
}

/// Balances a previous [StartPeriodicScan].
class StopPeriodicScan extends WirelessEvent {
  const StopPeriodicScan();
}

/// Reads the stored password of [networkName] for its details page.
class LoadSavedPassword extends WirelessEvent {
  final String networkName;

  const LoadSavedPassword(this.networkName);

  @override
  List<Object?> get props => [networkName];
}

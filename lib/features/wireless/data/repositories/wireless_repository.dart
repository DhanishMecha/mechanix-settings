import 'dart:async';

import 'package:mechanix_settings/features/wireless/data/models/enums.dart';
import 'package:mechanix_settings/features/wireless/data/models/wifi_network.dart';
import 'package:nm/nm.dart';

abstract class WirelessRepository {
  Future<void> init();

  bool isWirelessEnabled();

  Future<void> setWifiEnabled(bool enable);

  Future<void> requestScan();

  NetworkManagerDevice? getWifiDevice();

  Future<List<WifiNetwork>> getSavedNetworks();

  Future<List<WifiNetwork>> getAvailableNetworks({
    bool requestScan = true,
    required List<WifiNetwork> savedNetworks,
  });

  Future<NetworkManagerActiveConnection?> connectToNetwork(String name);

  /// Whether the attempt [connectToNetwork] or [addNetwork] started has
  /// connected, failed, or is still going.
  ConnectionAttemptState connectionAttemptState(
    NetworkManagerActiveConnection attempt,
  );

  Future<NetworkManagerActiveConnection> addNetwork(
    String name,
    WirelessSecurity security, {
    String? password,
  });
  Future<void> updateNetwork(WifiNetwork updatedNetwork);

  Future<void> updateIPSettings(
    WifiNetwork network,
    IPv4ConfigType ipConfigType,
    String ipAddress,
    String subnetMask,
    String router,
  );

  Future<void> updateIPv6Settings(
    WifiNetwork network,
    IPv6ConfigType ipv6ConfigType,
    String ipv6Address,
    int ipv6Prefix,
    String ipv6Gateway,
  );

  Future<void> updateDNSSettings(
    WifiNetwork network,
    DNSConfigType dnsConfigType,
    List<String> dnsServers,
    List<String> dnsSearchDomains,
  );

  Future<void> forgetNetwork(WifiNetwork network);

  /// The stored password of the saved network named [name], if any.
  Future<String?> getSavedPassword(String name);

  Stream<List<String>> getWifiEventsStream();

  Stream<List<String>> getWirelessDeviceEventsStream();

  Stream<List<String>> getDeviceEventsStream();

  NetworkManagerDeviceState? getWifiDeviceState();

  /// Why the Wi-Fi device failed, while it is in the failed state.
  NetworkManagerDeviceStateReason? getWifiDeviceFailureReason();

  Future<List<WifiNetwork>> getMyNetworks({
    required List<WifiNetwork> savedNetworks,
  });

  NetworkManagerConnectivityState getConnectivityState();

  Future<bool> isCaptivePortal();

  Future<void> openCaptivePortal();

  Future<void> close();
}

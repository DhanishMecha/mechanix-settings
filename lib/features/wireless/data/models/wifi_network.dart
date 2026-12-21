import 'package:equatable/equatable.dart';
import 'package:mechanix_settings/features/wireless/data/models/enums.dart';
import 'package:mechanix_settings/features/wireless/data/utils/wifi_parser.dart';

class WifiNetwork extends Equatable {
  final String name;
  final String password;

  final int signalLevel;
  final int rawSignalStrength;
  final int speedMbps;
  final int frequency;
  final bool isSecured;
  final WirelessSecurity security;
  final bool isConnected;
  final bool isConnecting;
  final bool hasNoInternet;
  final bool autoJoin;
  final bool lowDataMode;
  final bool limitIpAddressTracking;

  final PrivateAddressType privateAddressType;

  final IPv4ConfigType ipConfigType;
  final String ipAddress;
  final String subnetMask;
  final String router;

  final DNSConfigType dnsConfigType;
  final List<String> dnsServers;
  final List<String> dnsSearchDomains;

  /// DNS servers the connection is using right now .
  /// the ones handed out by DHCP when [dnsConfigType] is automatic.
  final List<String> activeDnsServers;

  /// Addresses the device knows as routers (gateways, route next hops,
  /// DHCP `routers` option). Used by [WirelessBloc] to keep routers out of
  /// [activeDnsServers]. Empty while disconnected.
  final List<String> routerAddresses;

  final String wirelessAddress;

  final IPv6ConfigType ipv6ConfigType;
  final String ipv6Address;
  final int ipv6Prefix;
  final String ipv6Gateway;

  const WifiNetwork({
    required this.name,
    this.password = '',
    this.signalLevel = 3,
    this.rawSignalStrength = 0,
    this.speedMbps = 0,
    this.frequency = 0,
    this.isSecured = true,
    this.security = WirelessSecurity.none,
    this.isConnected = false,
    this.isConnecting = false,
    this.hasNoInternet = false,
    this.autoJoin = true,
    this.lowDataMode = false,
    this.limitIpAddressTracking = true,
    this.privateAddressType = PrivateAddressType.staticAddress,
    this.ipConfigType = IPv4ConfigType.automatic,
    this.ipAddress = "",
    this.subnetMask = "",
    this.router = "",
    this.dnsConfigType = DNSConfigType.automatic,
    this.dnsServers = const [],
    this.dnsSearchDomains = const [],
    this.activeDnsServers = const [],
    this.routerAddresses = const [],
    this.wirelessAddress = "",
    this.ipv6ConfigType = IPv6ConfigType.automatic,
    this.ipv6Address = "",
    this.ipv6Prefix = 64,
    this.ipv6Gateway = "",
  });

  // Computed signal type
  WifiSignalType get signalType =>
      WifiSignalType.from(level: signalLevel, secured: isSecured);

  /// Signal strength in dBm calculated from [rawSignalStrength] percentage.
  /// Formula: dBm = (percentage / 2) - 100
  int get signalDbm => WifiParser.parseSignalDbm(rawSignalStrength);

  WifiNetwork copyWith({
    String? name,
    String? password,
    int? signalLevel,
    int? rawSignalStrength,
    int? speedMbps,
    int? frequency,
    bool? isSecured,
    WirelessSecurity? security,
    bool? isConnected,
    bool? isConnecting,
    bool? hasNoInternet,
    bool? autoJoin,
    bool? lowDataMode,
    bool? limitIpAddressTracking,
    PrivateAddressType? privateAddressType,
    String? wirelessAddressType,
    IPv4ConfigType? ipConfigType,
    String? ipAddress,
    String? subnetMask,
    String? router,
    DNSConfigType? dnsConfigType,
    List<String>? dnsServers,
    List<String>? dnsSearchDomains,
    List<String>? activeDnsServers,
    List<String>? routerAddresses,
    String? wirelessAddress,
    IPv6ConfigType? ipv6ConfigType,
    String? ipv6Address,
    int? ipv6Prefix,
    String? ipv6Gateway,
  }) {
    return WifiNetwork(
      name: name ?? this.name,
      password: password ?? this.password,

      signalLevel: signalLevel ?? this.signalLevel,
      rawSignalStrength: rawSignalStrength ?? this.rawSignalStrength,
      speedMbps: speedMbps ?? this.speedMbps,
      frequency: frequency ?? this.frequency,
      isSecured: isSecured ?? this.isSecured,
      security: security ?? this.security,
      isConnected: isConnected ?? this.isConnected,
      isConnecting: isConnecting ?? this.isConnecting,
      hasNoInternet: hasNoInternet ?? this.hasNoInternet,
      autoJoin: autoJoin ?? this.autoJoin,
      lowDataMode: lowDataMode ?? this.lowDataMode,
      limitIpAddressTracking:
          limitIpAddressTracking ?? this.limitIpAddressTracking,
      privateAddressType: privateAddressType ?? this.privateAddressType,
      ipConfigType: ipConfigType ?? this.ipConfigType,
      ipAddress: ipAddress ?? this.ipAddress,
      subnetMask: subnetMask ?? this.subnetMask,
      router: router ?? this.router,
      dnsConfigType: dnsConfigType ?? this.dnsConfigType,
      dnsServers: dnsServers ?? this.dnsServers,
      dnsSearchDomains: dnsSearchDomains ?? this.dnsSearchDomains,
      activeDnsServers: activeDnsServers ?? this.activeDnsServers,
      routerAddresses: routerAddresses ?? this.routerAddresses,
      wirelessAddress: wirelessAddress ?? this.wirelessAddress,
      ipv6ConfigType: ipv6ConfigType ?? this.ipv6ConfigType,
      ipv6Address: ipv6Address ?? this.ipv6Address,
      ipv6Prefix: ipv6Prefix ?? this.ipv6Prefix,
      ipv6Gateway: ipv6Gateway ?? this.ipv6Gateway,
    );
  }

  @override
  List<Object?> get props => [
    name,
    password,
    signalLevel,
    rawSignalStrength,
    speedMbps,
    frequency,
    isSecured,
    security,
    isConnected,
    isConnecting,
    hasNoInternet,
    autoJoin,
    lowDataMode,
    limitIpAddressTracking,
    privateAddressType,
    ipConfigType,
    ipAddress,
    subnetMask,
    router,
    dnsConfigType,
    dnsServers,
    dnsSearchDomains,
    activeDnsServers,
    routerAddresses,
    wirelessAddress,
    ipv6ConfigType,
    ipv6Address,
    ipv6Prefix,
    ipv6Gateway,
  ];
}

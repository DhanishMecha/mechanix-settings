import 'package:dbus/dbus.dart';
import 'package:flutter/foundation.dart';
import 'package:nm/nm.dart';

import 'package:mechanix_settings/core/utils/app_logger.dart';
import 'package:mechanix_settings/features/wireless/data/models/enums.dart';
import 'package:mechanix_settings/features/wireless/data/utils/network_manager_utils.dart';

class WifiParser {
  static Future<bool> parseSecurity({
    required String name,
    NetworkManagerAccessPoint? ap,
    NetworkManagerSettingsConnection? connection,
    Map<String, Map<String, DBusValue>>? settings,
  }) async {
    if (ap != null) {
      // WEP has no WPA flags, only the privacy flag.
      return ap.wpaFlags.isNotEmpty ||
          ap.rsnFlags.isNotEmpty ||
          ap.flags.contains(NetworkManagerWifiAccessPointFlag.privacy);
    }

    if (settings != null) {
      return settings.containsKey('802-11-wireless-security');
    }

    if (connection != null) {
      try {
        final connectionSettings = await connection.getSettings();
        return connectionSettings.containsKey('802-11-wireless-security');
      } catch (e, stack) {
        AppLogger.e(
          'Failed to read security settings for "$name".',
          error: e,
          stack: stack,
        );
      }
    }

    return false;
  }

  static int parseSignalLevel(NetworkManagerAccessPoint? ap) {
    if (ap == null) return 0;

    if (ap.strength > 75) return 3;
    if (ap.strength > 45) return 2;
    if (ap.strength > 15) return 1;

    return 0;
  }

  static IPv4SettingsResult parseIPv4Settings(
    Map<String, Map<String, DBusValue>>? settings,
  ) {
    var ipConfigType = IPv4ConfigType.automatic;
    var ipAddress = '';
    var subnetMask = '';
    var router = '';

    var dnsConfigType = DNSConfigType.automatic;
    List<String> dnsServers = [];
    List<String> dnsSearchDomains = [];

    try {
      final ipv4 = settings?['ipv4'];

      if (ipv4 == null) {
        return IPv4SettingsResult(
          ipConfigType: ipConfigType,
          ipAddress: ipAddress,
          subnetMask: subnetMask,
          router: router,
          dnsConfigType: dnsConfigType,
          dnsServers: dnsServers,
          dnsSearchDomains: dnsSearchDomains,
        );
      }

      final method = ipv4['method']?.toNative();

      ipConfigType = method == 'manual'
          ? IPv4ConfigType.manual
          : IPv4ConfigType.automatic;

      final addressData = ipv4['address-data'];

      if (addressData is DBusArray && addressData.children.isNotEmpty) {
        final first = addressData.children.first;

        if (first is DBusDict) {
          final address = first.children[const DBusString('address')]
              ?.toNative();

          final prefix = first.children[const DBusString('prefix')]?.toNative();

          if (address is String) {
            ipAddress = address;
          }

          if (prefix is int) {
            subnetMask = NetworkManagerUtils.prefixToSubnetMask(prefix);
          }
        }
      }

      final gateway = ipv4['gateway']?.toNative();

      if (gateway is String) {
        router = gateway;
      }

      final ignoreAutoDns = ipv4['ignore-auto-dns']?.toNative();

      dnsConfigType = ignoreAutoDns == true
          ? DNSConfigType.manual
          : DNSConfigType.automatic;

      if (dnsConfigType == DNSConfigType.manual) {
        final dns = ipv4['dns'];

        if (dns is DBusArray) {
          dnsServers = dns.children.map((child) {
            final value = child.toNative();

            if (value is int) {
              return NetworkManagerUtils.uint32ToIp(value);
            }

            return value.toString();
          }).toList();
        }

        final dnsSearch = ipv4['dns-search'];

        if (dnsSearch is DBusArray) {
          dnsSearchDomains = dnsSearch.children
              .map((child) => child.toNative().toString())
              .toList();
        }

        // IPv6 servers are kept in the IPv6 settings.
        final dns6 = settings?['ipv6']?['dns'];

        if (dns6 is DBusArray) {
          dnsServers = [
            ...dnsServers,
            for (final address in dns6.children.whereType<DBusArray>())
              NetworkManagerUtils.bytesToIpv6(
                address.children
                    .whereType<DBusByte>()
                    .map((b) => b.value)
                    .toList(),
              ),
          ];
        }
      }
    } catch (e, stack) {
      AppLogger.e('Failed to parse IPv4 settings.', error: e, stack: stack);
    }

    return IPv4SettingsResult(
      ipConfigType: ipConfigType,
      ipAddress: ipAddress,
      subnetMask: subnetMask,
      router: router,
      dnsConfigType: dnsConfigType,
      dnsServers: dnsServers,
      dnsSearchDomains: dnsSearchDomains,
    );
  }

  static WirelessSecurity parseSecurityType({
    required String name,
    NetworkManagerAccessPoint? ap,
    NetworkManagerSettingsConnection? connection,
    Map<String, Map<String, DBusValue>>? settings,
  }) {
    // In range: show what the access point offers, so the label matches the
    // router's own settings. Out of range, the saved profile decides.
    final offered = ap == null ? null : _securityOffered(ap);
    if (offered != null) return offered;

    if (settings != null) {
      final sec = settings['802-11-wireless-security'];
      if (sec != null) {
        final keyMgmt = sec['key-mgmt']?.toNative()?.toString();
        if (keyMgmt == 'sae') {
          return WirelessSecurity.wpa3Personal;
        } else if (keyMgmt == 'wpa-psk') {
          return WirelessSecurity.wpa2Personal;
        } else if (keyMgmt == 'owe') {
          return WirelessSecurity.enhancedOpen;
        } else if (keyMgmt == 'wpa-eap') {
          return WirelessSecurity.enterprise;
        } else if (keyMgmt == 'none') {
          return WirelessSecurity.wep;
        }
      }
    }

    if (ap != null) {
      final isSecured = ap.wpaFlags.isNotEmpty || ap.rsnFlags.isNotEmpty;
      if (isSecured) {
        final keyMgmt = NetworkManagerUtils.keyMgmtFromAccessPoint(ap);
        if (keyMgmt == 'sae') {
          return WirelessSecurity.wpa3Personal;
        } else if (keyMgmt == 'wpa-psk') {
          return WirelessSecurity.wpa2Personal;
        } else {
          return WirelessSecurity.wep;
        }
      }
    }

    return WirelessSecurity.none;
  }

  /// The strongest security [ap] offers, which is also the one a connection
  /// uses; `null` when we cannot tell.
  static WirelessSecurity? _securityOffered(NetworkManagerAccessPoint ap) {
    final keyMgmts = NetworkManagerUtils.keyMgmtsOfAccessPoint(ap);
    if (keyMgmts == null) return null;
    if (keyMgmts.isEmpty) return WirelessSecurity.none;

    if (keyMgmts.contains('sae')) return WirelessSecurity.wpa3Personal;
    if (keyMgmts.contains('wpa-psk')) {
      // WPA2 is announced in the RSN flags; the first WPA only in the WPA ones.
      return ap.rsnFlags.isEmpty
          ? WirelessSecurity.wpaPersonal
          : WirelessSecurity.wpa2Personal;
    }
    if (keyMgmts.contains('owe')) return WirelessSecurity.enhancedOpen;
    if (keyMgmts.contains('wpa-eap')) return WirelessSecurity.enterprise;
    if (keyMgmts.contains('none')) return WirelessSecurity.wep;
    return null;
  }

  static bool parseAutoConnect(Map<String, Map<String, DBusValue>>? settings) {
    try {
      final value = settings?['connection']?['autoconnect']?.toNative();

      return value is bool ? value : true;
    } catch (e, stack) {
      AppLogger.e('Failed to parse autoconnect.', error: e, stack: stack);
      return true;
    }
  }

  static bool parseLowDataMode(Map<String, Map<String, DBusValue>>? settings) {
    try {
      final value = settings?['connection']?['metered']?.toNative();

      return value is int && value == 1;
    } catch (e, stack) {
      AppLogger.e('Failed to parse metered state.', error: e, stack: stack);
      return false;
    }
  }

  static IPv6SettingsResult parseIPv6Settings(
    Map<String, Map<String, DBusValue>>? settings,
  ) {
    var ipv6ConfigType = IPv6ConfigType.automatic;
    var ipv6Address = '';
    var ipv6Prefix = 64;
    var ipv6Gateway = '';

    try {
      final ipv6 = settings?['ipv6'];

      if (ipv6 == null) {
        return IPv6SettingsResult(
          ipv6ConfigType: ipv6ConfigType,
          ipv6Address: ipv6Address,
          ipv6Prefix: ipv6Prefix,
          ipv6Gateway: ipv6Gateway,
        );
      }

      final method = ipv6['method']?.toNative();

      if (method == 'manual') {
        ipv6ConfigType = IPv6ConfigType.manual;
      } else {
        ipv6ConfigType = IPv6ConfigType.automatic;
      }

      final addressData = ipv6['address-data'];

      if (addressData is DBusArray && addressData.children.isNotEmpty) {
        final first = addressData.children.first;

        if (first is DBusDict) {
          final address = first.children[const DBusString('address')]
              ?.toNative();

          final prefix = first.children[const DBusString('prefix')]?.toNative();

          if (address is String) {
            ipv6Address = address;
          }

          if (prefix is int) {
            ipv6Prefix = prefix;
          }
        }
      }

      final gateway = ipv6['gateway']?.toNative();

      if (gateway is String) {
        ipv6Gateway = gateway;
      }
    } catch (e, stack) {
      AppLogger.e('Failed to parse IPv6 settings.', error: e, stack: stack);
    }

    return IPv6SettingsResult(
      ipv6ConfigType: ipv6ConfigType,
      ipv6Address: ipv6Address,
      ipv6Prefix: ipv6Prefix,
      ipv6Gateway: ipv6Gateway,
    );
  }

  /// Parses the Wi-Fi link speed from kb/s to Mb/s.
  static int parseSpeedMbps(NetworkManagerDevice? wifiDevice) {
    final kbps = wifiDevice?.wireless?.bitrate ?? 0;

    return kbps > 0 ? (kbps / 1000).round() : 0;
  }
}

@immutable
class IPv4SettingsResult {
  final IPv4ConfigType ipConfigType;
  final String ipAddress;
  final String subnetMask;
  final String router;
  final DNSConfigType dnsConfigType;
  final List<String> dnsServers;
  final List<String> dnsSearchDomains;

  const IPv4SettingsResult({
    required this.ipConfigType,
    required this.ipAddress,
    required this.subnetMask,
    required this.router,
    required this.dnsConfigType,
    required this.dnsServers,
    required this.dnsSearchDomains,
  });
}

@immutable
class IPv6SettingsResult {
  final IPv6ConfigType ipv6ConfigType;
  final String ipv6Address;
  final int ipv6Prefix;
  final String ipv6Gateway;

  const IPv6SettingsResult({
    required this.ipv6ConfigType,
    required this.ipv6Address,
    required this.ipv6Prefix,
    required this.ipv6Gateway,
  });
}

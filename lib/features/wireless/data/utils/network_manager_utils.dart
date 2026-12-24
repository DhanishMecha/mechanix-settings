import 'dart:io';
import 'dart:typed_data';

import 'package:nm/nm.dart';

class NetworkManagerUtils {
  static String prefixToSubnetMask(int prefix) {
    final mask = (0xffffffff << (32 - prefix)) & 0xffffffff;

    return '${(mask >> 24) & 0xff}.'
        '${(mask >> 16) & 0xff}.'
        '${(mask >> 8) & 0xff}.'
        '${mask & 0xff}';
  }

  /// Converts a subnet mask string (e.g. 255.255.255.0) to CIDR prefix length (e.g. 24).
  static int? subnetMaskToPrefix(String mask) {
    // Allow passing a prefix directly (e.g. "24")
    final prefix = int.tryParse(mask);
    if (prefix != null) {
      return (prefix >= 0 && prefix <= 32) ? prefix : null;
    }

    final parts = mask.split('.');
    if (parts.length != 4) {
      return null;
    }

    int value = 0;

    for (final part in parts) {
      final octet = int.tryParse(part);

      if (octet == null || octet < 0 || octet > 255) {
        return null;
      }

      value = (value << 8) | octet;
    }

    int prefixLength = 0;
    bool zeroFound = false;

    for (int i = 31; i >= 0; i--) {
      final bit = (value >> i) & 1;

      if (bit == 1) {
        if (zeroFound) {
          // Invalid non-contiguous subnet mask
          return null;
        }
        prefixLength++;
      } else {
        zeroFound = true;
      }
    }

    return prefixLength;
  }

  /// Converts a uint32 integer representation of an IP address to a dot-decimal string.
  static String uint32ToIp(int val) {
    return '${val & 0xff}.'
        '${(val >> 8) & 0xff}.'
        '${(val >> 16) & 0xff}.'
        '${(val >> 24) & 0xff}';
  }

  /// Converts a dot-decimal IP address string to its uint32 integer representation.
  static int ipv4ToUint32(String ip) {
    final parts = ip.split('.').map(int.parse).toList();

    if (parts.length != 4) {
      throw ArgumentError('Invalid IPv4 address: $ip');
    }

    return parts[0] | (parts[1] << 8) | (parts[2] << 16) | (parts[3] << 24);
  }

  /// An IPv6 address as the 16 bytes NetworkManager stores.
  static List<int> ipv6ToBytes(String ip) =>
      InternetAddress(ip, type: InternetAddressType.IPv6).rawAddress;

  /// The IPv6 address NetworkManager stores as 16 [bytes].
  static String bytesToIpv6(List<int> bytes) => InternetAddress.fromRawAddress(
    Uint8List.fromList(bytes),
    type: InternetAddressType.IPv6,
  ).address;

  /// The captive portal page to open: where [checkUri] redirected to, given
  /// by its [location] header.
  ///
  /// The network chooses the redirect, so only a web address is accepted:
  /// any other could open a file or another app. [checkUri] is used instead.
  static Uri captivePortalUrl(Uri checkUri, String? location) {
    final redirect = location == null ? null : Uri.tryParse(location);
    if (redirect == null) return checkUri;

    // The header may be relative, e.g. "/login".
    final url = checkUri.resolveUri(redirect);
    final isWeb = url.isScheme('http') || url.isScheme('https');
    return isWeb && url.host.isNotEmpty ? url : checkUri;
  }

  /// Every `key-mgmt` a saved profile can use with [ap]: empty for an open
  /// access point, `null` when its security is not one we can tell.
  static Set<String>? keyMgmtsOfAccessPoint(NetworkManagerAccessPoint ap) {
    final flags = {...ap.wpaFlags, ...ap.rsnFlags};

    if (flags.isEmpty) {
      // WEP has no WPA flags, only the privacy flag (static or dynamic WEP).
      return ap.flags.contains(NetworkManagerWifiAccessPointFlag.privacy)
          ? {'none', 'ieee8021x'}
          : {};
    }

    final keyMgmts = {
      if (flags.contains(
        NetworkManagerWifiAccessPointSecurityFlag.keyManagementPsk,
      ))
        'wpa-psk',
      if (flags.contains(
        NetworkManagerWifiAccessPointSecurityFlag.keyManagementSae,
      ))
        'sae',
      if (flags.contains(
        NetworkManagerWifiAccessPointSecurityFlag.keyManagement802_1X,
      ))
        'wpa-eap',
      if (flags.contains(
        NetworkManagerWifiAccessPointSecurityFlag.keyManagementOwe,
      ))
        'owe',
    };
    // OWE transition mode (open and OWE side by side) or a key management
    // this package does not decode (e.g. Suite B): leave the profile alone.
    if (keyMgmts.isEmpty ||
        flags.contains(
          NetworkManagerWifiAccessPointSecurityFlag.keyManagementOweTm,
        )) {
      return null;
    }
    return keyMgmts;
  }

  static String? keyMgmtFromAccessPoint(NetworkManagerAccessPoint? ap) {
    if (ap == null) return null;

    final flags = {...ap.wpaFlags, ...ap.rsnFlags};

    if (flags.contains(
      NetworkManagerWifiAccessPointSecurityFlag.keyManagementSae,
    )) {
      return 'sae';
    }

    if (flags.contains(
      NetworkManagerWifiAccessPointSecurityFlag.keyManagementPsk,
    )) {
      return 'wpa-psk';
    }

    return 'none';
  }
}

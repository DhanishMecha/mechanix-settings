import 'package:dbus/dbus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mechanix_settings/features/wireless/data/models/enums.dart';
import 'package:mechanix_settings/features/wireless/data/utils/wifi_parser.dart';
import 'package:mechanix_settings/l10n/app_localizations_en.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nm/nm.dart';

class MockAccessPoint extends Mock implements NetworkManagerAccessPoint {}

const _psk = NetworkManagerWifiAccessPointSecurityFlag.keyManagementPsk;
const _sae = NetworkManagerWifiAccessPointSecurityFlag.keyManagementSae;
const _owe = NetworkManagerWifiAccessPointSecurityFlag.keyManagementOwe;
const _eap = NetworkManagerWifiAccessPointSecurityFlag.keyManagement802_1X;

/// An access point announcing [wpa] (WPA) and [rsn] (WPA2/WPA3) key
/// managements, or WEP via [privacy].
MockAccessPoint accessPoint({
  List<NetworkManagerWifiAccessPointSecurityFlag> wpa = const [],
  List<NetworkManagerWifiAccessPointSecurityFlag> rsn = const [],
  bool privacy = false,
}) {
  final ap = MockAccessPoint();
  when(() => ap.wpaFlags).thenReturn(wpa);
  when(() => ap.rsnFlags).thenReturn(rsn);
  when(
    () => ap.flags,
  ).thenReturn([if (privacy) NetworkManagerWifiAccessPointFlag.privacy]);
  return ap;
}

/// Saved profile settings with [keyMgmt] (`null` = open).
Map<String, Map<String, DBusValue>> saved(String? keyMgmt) => {
  if (keyMgmt != null)
    '802-11-wireless-security': {'key-mgmt': DBusString(keyMgmt)},
};

WirelessSecurity security({
  NetworkManagerAccessPoint? ap,
  Map<String, Map<String, DBusValue>>? settings,
}) => WifiParser.parseSecurityType(name: 'Net', ap: ap, settings: settings);

void main() {
  // The strongest security the access point offers, which is also the one
  // a connection uses.
  group('parseSecurityType shows the strongest security offered', () {
    test('WPA2/WPA3 access point, saved as WPA2: WPA3', () {
      expect(
        security(
          ap: accessPoint(rsn: [_psk, _sae]),
          settings: saved('wpa-psk'),
        ),
        WirelessSecurity.wpa3Personal,
      );
    });

    test('WPA2/WPA3 access point, not saved: WPA3', () {
      expect(
        security(ap: accessPoint(rsn: [_psk, _sae])),
        WirelessSecurity.wpa3Personal,
      );
    });

    test('WPA3-only access point, saved as WPA2 before it changed: WPA3', () {
      expect(
        security(
          ap: accessPoint(rsn: [_sae]),
          settings: saved('wpa-psk'),
        ),
        WirelessSecurity.wpa3Personal,
      );
    });

    test('WPA2-only access point: WPA2', () {
      expect(
        security(
          ap: accessPoint(rsn: [_psk]),
          settings: saved('wpa-psk'),
        ),
        WirelessSecurity.wpa2Personal,
      );
    });

    test('WPA/WPA2 mixed access point: WPA2', () {
      expect(
        security(
          ap: accessPoint(wpa: [_psk], rsn: [_psk]),
        ),
        WirelessSecurity.wpa2Personal,
      );
    });

    test('WPA-only access point: WPA', () {
      expect(
        security(
          ap: accessPoint(wpa: [_psk]),
          settings: saved('wpa-psk'),
        ),
        WirelessSecurity.wpaPersonal,
      );
    });

    test('WEP access point', () {
      expect(
        security(ap: accessPoint(privacy: true), settings: saved('none')),
        WirelessSecurity.wep,
      );
    });

    test('OWE access point', () {
      expect(
        security(
          ap: accessPoint(rsn: [_owe]),
          settings: saved('owe'),
        ),
        WirelessSecurity.enhancedOpen,
      );
    });

    test('enterprise access point, not saved', () {
      expect(
        security(ap: accessPoint(rsn: [_eap])),
        WirelessSecurity.enterprise,
      );
      expect(
        security(ap: accessPoint(wpa: [_eap])),
        WirelessSecurity.enterprise,
      );
    });

    test('enterprise access point, saved', () {
      expect(
        security(
          ap: accessPoint(rsn: [_eap]),
          settings: saved('wpa-eap'),
        ),
        WirelessSecurity.enterprise,
      );
    });

    test('open access point', () {
      expect(
        security(ap: accessPoint(), settings: saved(null)),
        WirelessSecurity.none,
      );
    });

    test('out of range: the saved profile decides', () {
      expect(
        security(settings: saved('wpa-psk')),
        WirelessSecurity.wpa2Personal,
      );
      expect(security(settings: saved('sae')), WirelessSecurity.wpa3Personal);
      expect(security(settings: saved('wpa-eap')), WirelessSecurity.enterprise);
    });
  });

  // The padlock on the Wi-Fi icon must agree with the security label.
  group('parseSecurity: is the access point locked', () {
    Future<bool> secured(MockAccessPoint ap) =>
        WifiParser.parseSecurity(name: 'Net', ap: ap);

    test('WEP', () async {
      expect(await secured(accessPoint(privacy: true)), isTrue);
    });

    test('WPA2', () async {
      expect(await secured(accessPoint(rsn: [_psk])), isTrue);
    });

    test('WPA', () async {
      expect(await secured(accessPoint(wpa: [_psk])), isTrue);
    });

    test('enterprise', () async {
      expect(await secured(accessPoint(rsn: [_eap])), isTrue);
    });

    test('open', () async {
      expect(await secured(accessPoint()), isFalse);
    });
  });

  test('labels', () {
    final l10n = AppLocalizationsEn();
    expect(WirelessSecurity.wpaPersonal.label(l10n), 'WPA Personal');
    expect(WirelessSecurity.wpa2Personal.label(l10n), 'WPA2 Personal');
    expect(WirelessSecurity.wpa3Personal.label(l10n), 'WPA3 Personal');
    expect(WirelessSecurity.enterprise.label(l10n), 'Enterprise');
  });

  test('manual DNS lists the IPv6 servers after the IPv4 ones', () {
    final result = WifiParser.parseIPv4Settings({
      'ipv4': {
        'method': const DBusString('auto'),
        'ignore-auto-dns': const DBusBoolean(true),
        // 1.1.1.1, in network byte order.
        'dns': DBusArray.uint32([0x01010101]),
      },
      'ipv6': {
        'method': const DBusString('auto'),
        'ignore-auto-dns': const DBusBoolean(true),
        'dns': DBusArray(DBusSignature('ay'), [
          DBusArray.byte([
            0x26,
            0x06,
            0x47,
            0,
            0x47,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0x11,
            0x11,
          ]),
        ]),
      },
    });

    expect(result.dnsConfigType, DNSConfigType.manual);
    expect(result.dnsServers, ['1.1.1.1', '2606:4700:4700::1111']);
  });
}

import 'dart:async';
import 'dart:convert';

import 'package:dbus/dbus.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mechanix_settings/features/wireless/data/models/enums.dart';
import 'package:mechanix_settings/features/wireless/data/models/wifi_adapter.dart';
import 'package:mechanix_settings/features/wireless/data/models/wifi_network.dart';
import 'package:mechanix_settings/features/wireless/data/repositories/wireless_repository_impl.dart';
import 'package:mechanix_settings/features/wireless/data/utils/network_manager_utils.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nm/nm.dart';

class MockNetworkManagerClient extends Mock implements NetworkManagerClient {}

class MockNetworkManagerDevice extends Mock implements NetworkManagerDevice {}

class MockNetworkManagerDeviceWireless extends Mock
    implements NetworkManagerDeviceWireless {}

class MockNetworkManagerSettings extends Mock
    implements NetworkManagerSettings {}

class MockNetworkManagerSettingsConnection extends Mock
    implements NetworkManagerSettingsConnection {}

class MockNetworkManagerAccessPoint extends Mock
    implements NetworkManagerAccessPoint {
  @override
  int get strength {
    try {
      return super.noSuchMethod(Invocation.getter(#strength)) as int;
    } catch (_) {
      return 0;
    }
  }

  @override
  int get frequency {
    try {
      return super.noSuchMethod(Invocation.getter(#frequency)) as int;
    } catch (_) {
      return 0;
    }
  }
}

class MockNetworkManagerActiveConnection extends Mock
    implements NetworkManagerActiveConnection {}

class MockNetworkManagerIP4Config extends Mock
    implements NetworkManagerIP4Config {}

/// `802-11-wireless` settings of a saved profile for [ssid].
Map<String, DBusValue> wirelessFor(String ssid) => {
  'ssid': DBusArray(
    DBusSignature.byte,
    utf8.encode(ssid).map(DBusByte.new).toList(),
  ),
};

void main() {
  late WirelessRepositoryImpl repository;
  late MockNetworkManagerClient mockClient;
  late MockNetworkManagerDevice mockWifiDevice;
  late MockNetworkManagerDeviceWireless mockWireless;
  late MockNetworkManagerSettings mockSettings;
  late StreamController<NetworkManagerActiveConnection> connectionAdded;

  setUp(() {
    connectionAdded = StreamController.broadcast();
    mockClient = MockNetworkManagerClient();
    mockWifiDevice = MockNetworkManagerDevice();
    mockWireless = MockNetworkManagerDeviceWireless();
    mockSettings = MockNetworkManagerSettings();

    // Default setups
    when(() => mockClient.devices).thenReturn([mockWifiDevice]);
    when(() => mockClient.settings).thenReturn(mockSettings);
    when(
      () => mockClient.activeConnectionAdded,
    ).thenAnswer((_) => connectionAdded.stream);
    when(
      () => mockWifiDevice.deviceType,
    ).thenReturn(NetworkManagerDeviceType.wifi);
    when(() => mockWifiDevice.wireless).thenReturn(mockWireless);
    when(
      () => mockWifiDevice.state,
    ).thenReturn(NetworkManagerDeviceState.activated);
    when(() => mockWifiDevice.managed).thenReturn(true);
    when(() => mockWifiDevice.hwAddress).thenReturn('00:11:22:33:44:55');
    when(() => mockWifiDevice.activeConnection).thenReturn(null);
    when(
      () => mockWifiDevice.ip6Connectivity,
    ).thenReturn(NetworkManagerConnectivityState.none);
    when(() => mockWireless.accessPoints).thenReturn([]);
    when(() => mockWireless.activeAccessPoint).thenReturn(null);
    when(() => mockSettings.connections).thenReturn([]);

    repository = WirelessRepositoryImpl(client: mockClient);
  });

  group('WirelessRepositoryImpl initialization & basic checks', () {
    test('isWirelessEnabled returns client value', () async {
      when(() => mockClient.wirelessEnabled).thenReturn(true);
      expect(repository.isWirelessEnabled(), true);

      when(() => mockClient.wirelessEnabled).thenReturn(false);
      expect(repository.isWirelessEnabled(), false);
    });

    test(
      'isWirelessEnabled returns false when not connected/initialized',
      () async {
        final uninitializedRepo = WirelessRepositoryImpl();
        expect(uninitializedRepo.isWirelessEnabled(), false);
      },
    );

    test('setWifiEnabled calls setWirelessEnabled on client', () async {
      when(() => mockClient.setWirelessEnabled(any())).thenAnswer((_) async {});
      await repository.setWifiEnabled(true);
      verify(() => mockClient.setWirelessEnabled(true)).called(1);

      await repository.setWifiEnabled(false);
      verify(() => mockClient.setWirelessEnabled(false)).called(1);
    });

    test('setWifiEnabled reports a failure', () {
      when(
        () => mockClient.setWirelessEnabled(any()),
      ).thenThrow(Exception('NetworkManager refused'));

      expect(repository.setWifiEnabled(true), throwsException);
      expect(WirelessRepositoryImpl().setWifiEnabled(true), throwsStateError);
    });

    test('getWifiDevice returns wifi device', () async {
      final device = repository.getWifiDevice();
      expect(device, mockWifiDevice);
    });

    test('getWifiDevice returns null when no wifi device is present', () async {
      final mockEthernetDevice = MockNetworkManagerDevice();
      when(
        () => mockEthernetDevice.deviceType,
      ).thenReturn(NetworkManagerDeviceType.ethernet);
      when(() => mockClient.devices).thenReturn([mockEthernetDevice]);

      final device = repository.getWifiDevice();
      expect(device, null);
    });

    test('getWifiDeviceState returns state', () async {
      when(
        () => mockWifiDevice.state,
      ).thenReturn(NetworkManagerDeviceState.disconnected);
      final state = repository.getWifiDeviceState();
      expect(state, NetworkManagerDeviceState.disconnected);
    });
  });

  group('getSavedNetworks', () {
    test('returns mapped WifiNetwork objects', () async {
      final mockConnection = MockNetworkManagerSettingsConnection();
      when(() => mockConnection.unsaved).thenReturn(false);

      final dbusSsid = DBusArray(
        DBusSignature.byte,
        utf8.encode('Saved_WiFi').map((b) => DBusByte(b)).toList(),
      );

      final settingsMap = {
        'connection': {'id': const DBusString('Saved_WiFi')},
        '802-11-wireless': {'ssid': dbusSsid},
      };

      when(
        () => mockConnection.getSettings(),
      ).thenAnswer((_) async => settingsMap);
      when(() => mockSettings.connections).thenReturn([mockConnection]);

      final networks = await repository.getSavedNetworks();
      expect(networks.length, 1);
      expect(networks.first.name, 'Saved_WiFi');
      expect(networks.first.isConnected, false);
    });

    test('populates rawSignalStrength and speedMbps when connected', () async {
      final mockConnection = MockNetworkManagerSettingsConnection();
      when(() => mockConnection.unsaved).thenReturn(false);

      final dbusSsid = DBusArray(
        DBusSignature.byte,
        utf8.encode('Saved_WiFi').map((b) => DBusByte(b)).toList(),
      );

      final settingsMap = {
        'connection': {'id': const DBusString('Saved_WiFi')},
        '802-11-wireless': {'ssid': dbusSsid},
      };

      when(
        () => mockConnection.getSettings(),
      ).thenAnswer((_) async => settingsMap);
      when(() => mockSettings.connections).thenReturn([mockConnection]);

      final mockActiveConnection = MockNetworkManagerActiveConnection();
      when(
        () => mockWifiDevice.activeConnection,
      ).thenReturn(mockActiveConnection);
      when(
        () => mockWifiDevice.state,
      ).thenReturn(NetworkManagerDeviceState.activated);

      when(() => mockActiveConnection.devices).thenReturn([mockWifiDevice]);
      when(() => mockWireless.bitrate).thenReturn(130000);

      final mockAp = MockNetworkManagerAccessPoint();
      when(() => mockAp.ssid).thenReturn(utf8.encode('Saved_WiFi'));
      when(() => mockAp.strength).thenReturn(78);
      when(() => mockAp.frequency).thenReturn(2412);
      when(() => mockAp.wpaFlags).thenReturn([]);
      when(() => mockAp.rsnFlags).thenReturn([]);
      when(() => mockAp.flags).thenReturn([]);
      when(() => mockWireless.activeAccessPoint).thenReturn(mockAp);
      when(() => mockWireless.accessPoints).thenReturn([mockAp]);

      final networks = await repository.getSavedNetworks();
      expect(networks.length, 1);
      expect(networks.first.name, 'Saved_WiFi');
      expect(networks.first.isConnected, true);
      expect(networks.first.rawSignalStrength, 78);
      expect(networks.first.speedMbps, 130);
      expect(networks.first.frequency, 2412);
    });
  });

  group('passwords are not read while loading', () {
    MockNetworkManagerSettingsConnection savedConnection(String ssid) {
      final connection = MockNetworkManagerSettingsConnection();
      when(() => connection.unsaved).thenReturn(false);
      when(() => connection.getSettings()).thenAnswer(
        (_) async => {
          'connection': {'id': DBusString(ssid)},
          '802-11-wireless': {
            'ssid': DBusArray(
              DBusSignature.byte,
              utf8.encode(ssid).map((b) => DBusByte(b)).toList(),
            ),
          },
        },
      );
      return connection;
    }

    test(
      'secured access points that are not saved skip the password lookup',
      () async {
        final saved = savedConnection('Saved_WiFi');
        final ap = MockNetworkManagerAccessPoint();
        when(() => ap.ssid).thenReturn(utf8.encode('Cafe_WiFi'));
        when(() => ap.strength).thenReturn(70);
        when(() => ap.frequency).thenReturn(5180);
        when(
          () => ap.wpaFlags,
        ).thenReturn(<NetworkManagerWifiAccessPointSecurityFlag>[]);
        when(() => ap.rsnFlags).thenReturn([
          NetworkManagerWifiAccessPointSecurityFlag.keyManagementPsk,
        ]);
        when(() => mockSettings.connections).thenReturn([saved]);
        when(() => mockWireless.accessPoints).thenReturn([ap]);

        final savedNetworks = await repository.getSavedNetworks();
        clearInteractions(saved);

        final available = await repository.getAvailableNetworks(
          requestScan: false,
          savedNetworks: savedNetworks,
        );

        expect(available.single.name, 'Cafe_WiFi');
        expect(available.single.isSecured, isTrue);
        // No GetSettings/GetSecrets round trips for a network with no profile.
        verifyNever(() => saved.getSettings());
        verifyNever(() => saved.getSecrets(any()));
      },
    );
  });

  test('getSavedNetworks does not read stored passwords', () async {
    final connection = MockNetworkManagerSettingsConnection();
    when(() => connection.unsaved).thenReturn(false);
    when(() => connection.getSettings()).thenAnswer(
      (_) async => {
        'connection': {'id': const DBusString('Home')},
        '802-11-wireless': {
          'ssid': DBusArray(
            DBusSignature.byte,
            utf8.encode('Home').map(DBusByte.new).toList(),
          ),
        },
        '802-11-wireless-security': {'key-mgmt': const DBusString('wpa-psk')},
      },
    );
    when(() => mockSettings.connections).thenReturn([connection]);
    when(() => mockWireless.accessPoints).thenReturn([]);

    final saved = await repository.getSavedNetworks();

    expect(saved.single.name, 'Home');
    verifyNever(() => connection.getSecrets(any()));
  });

  test('getSavedPassword reads the stored password on demand', () async {
    final connection = MockNetworkManagerSettingsConnection();
    when(() => connection.unsaved).thenReturn(false);
    when(() => connection.getSettings()).thenAnswer(
      (_) async => {
        '802-11-wireless': {
          'ssid': DBusArray(
            DBusSignature.byte,
            utf8.encode('Home').map(DBusByte.new).toList(),
          ),
        },
      },
    );
    when(() => connection.getSecrets(any())).thenAnswer(
      (_) async => {
        '802-11-wireless-security': {'psk': const DBusString('password123')},
      },
    );
    when(() => mockSettings.connections).thenReturn([connection]);

    expect(await repository.getSavedPassword('Home'), 'password123');
    expect(await repository.getSavedPassword('Unknown'), isNull);
  });

  group('getAvailableNetworks', () {
    test('returns scan results filtering out saved ones', () async {
      final mockAp = MockNetworkManagerAccessPoint();
      when(() => mockAp.ssid).thenReturn(utf8.encode('Available_WiFi'));
      when(() => mockAp.flags).thenReturn([]);
      when(() => mockAp.strength).thenReturn(80);
      when(
        () => mockAp.wpaFlags,
      ).thenReturn(<NetworkManagerWifiAccessPointSecurityFlag>[]);
      when(
        () => mockAp.rsnFlags,
      ).thenReturn(<NetworkManagerWifiAccessPointSecurityFlag>[]);

      when(() => mockWireless.accessPoints).thenReturn([mockAp]);
      when(() => mockWireless.requestScan()).thenAnswer((_) async {});

      final networks = await repository.getAvailableNetworks(
        requestScan: true,
        savedNetworks: [const WifiNetwork(name: 'Saved_WiFi')],
      );

      expect(networks.length, 1);
      expect(networks.first.name, 'Available_WiFi');
    });
  });

  group('forgetNetwork', () {
    MockNetworkManagerSettingsConnection profile(String id, String ssid) {
      final connection = MockNetworkManagerSettingsConnection();
      when(() => connection.unsaved).thenReturn(false);
      when(() => connection.delete()).thenAnswer((_) async {});
      when(() => connection.getSettings()).thenAnswer(
        (_) async => {
          'connection': {'id': DBusString(id)},
          '802-11-wireless': wirelessFor(ssid),
        },
      );
      return connection;
    }

    test('calls delete on connection with matching SSID', () async {
      final mockConnection = profile('Saved_WiFi', 'Saved_WiFi');
      when(() => mockSettings.connections).thenReturn([mockConnection]);

      await repository.forgetNetwork(const WifiNetwork(name: 'Saved_WiFi'));

      verify(() => mockConnection.delete()).called(1);
    });

    test('deletes every profile of the network, whatever its id, and no '
        'other network', () async {
      final first = profile('Home', 'Home');
      final second = profile('Home 1', 'Home');
      final office = profile('Home 2', 'Office');
      when(() => mockSettings.connections).thenReturn([first, second, office]);

      await repository.forgetNetwork(const WifiNetwork(name: 'Home'));

      verify(() => first.delete()).called(1);
      verify(() => second.delete()).called(1);
      verifyNever(() => office.delete());
    });
  });

  group('getMyNetworks', () {
    test('returns sorted visible saved networks', () async {
      final mockConnection1 = MockNetworkManagerSettingsConnection();
      when(() => mockConnection1.unsaved).thenReturn(false);
      when(() => mockConnection1.getSettings()).thenAnswer(
        (_) async => {
          'connection': {'id': const DBusString('My_WiFi_1')},
          '802-11-wireless': {
            'ssid': DBusArray(
              DBusSignature.byte,
              utf8.encode('My_WiFi_1').map((b) => DBusByte(b)).toList(),
            ),
          },
        },
      );

      final mockConnection2 = MockNetworkManagerSettingsConnection();
      when(() => mockConnection2.unsaved).thenReturn(false);
      when(() => mockConnection2.getSettings()).thenAnswer(
        (_) async => {
          'connection': {'id': const DBusString('My_WiFi_2')},
          '802-11-wireless': {
            'ssid': DBusArray(
              DBusSignature.byte,
              utf8.encode('My_WiFi_2').map((b) => DBusByte(b)).toList(),
            ),
          },
        },
      );

      when(
        () => mockSettings.connections,
      ).thenReturn([mockConnection1, mockConnection2]);

      final mockAp1 = MockNetworkManagerAccessPoint();
      when(() => mockAp1.ssid).thenReturn(utf8.encode('My_WiFi_1'));
      when(() => mockAp1.strength).thenReturn(50);
      when(
        () => mockAp1.wpaFlags,
      ).thenReturn(<NetworkManagerWifiAccessPointSecurityFlag>[]);
      when(
        () => mockAp1.rsnFlags,
      ).thenReturn(<NetworkManagerWifiAccessPointSecurityFlag>[]);
      when(() => mockAp1.flags).thenReturn([]);

      when(() => mockWireless.accessPoints).thenReturn([mockAp1]);

      final myNetworks = await repository.getMyNetworks(
        savedNetworks: await repository.getSavedNetworks(),
      );

      // Only My_WiFi_1 is in range/visible, so getMyNetworks only returns My_WiFi_1
      expect(myNetworks.length, 1);
      expect(myNetworks.first.name, 'My_WiFi_1');
    });
  });

  group('Event Streams', () {
    test(
      'getWifiEventsStream returns client propertiesChanged stream',
      () async {
        final expectedStream = const Stream<List<String>>.empty();
        when(
          () => mockClient.propertiesChanged,
        ).thenAnswer((_) => expectedStream);

        final stream = await repository.getWifiEventsStream();
        expect(stream, expectedStream);
      },
    );

    test(
      'getWirelessDeviceEventsStream returns wireless propertiesChanged stream',
      () async {
        final expectedStream = const Stream<List<String>>.empty();
        when(
          () => mockWireless.propertiesChanged,
        ).thenAnswer((_) => expectedStream);

        final stream = await repository.getWirelessDeviceEventsStream();
        expect(stream, expectedStream);
      },
    );

    test(
      'getDeviceEventsStream returns device propertiesChanged stream',
      () async {
        final expectedStream = const Stream<List<String>>.empty();
        when(
          () => mockWifiDevice.propertiesChanged,
        ).thenAnswer((_) => expectedStream);

        final stream = await repository.getDeviceEventsStream();
        expect(stream, expectedStream);
      },
    );
  });

  test('updateNetwork updates autoJoin and lowDataMode, finding the profile '
      'by SSID when its id differs', () async {
    final connection = MockNetworkManagerSettingsConnection();

    when(() => connection.unsaved).thenReturn(false);

    when(() => connection.getSettings()).thenAnswer(
      (_) async => {
        'connection': {
          'id': const DBusString('Home 1'),
          'autoconnect': const DBusBoolean(false),
        },
        '802-11-wireless': wirelessFor('Home'),
      },
    );

    when(() => connection.update(any())).thenAnswer((_) async {});

    when(() => mockSettings.connections).thenReturn([connection]);

    await repository.updateNetwork(
      const WifiNetwork(name: 'Home', autoJoin: true, lowDataMode: true),
    );

    verify(() => connection.update(any())).called(1);
  });

  group('updateNetwork saves Low Data Mode only when it changed', () {
    /// The `metered` value saved for a network that had [metered].
    Future<DBusValue?> savedMetered(
      int? metered, {
      required bool lowDataMode,
    }) async {
      final connection = MockNetworkManagerSettingsConnection();
      when(() => connection.unsaved).thenReturn(false);
      when(() => connection.getSettings()).thenAnswer(
        (_) async => {
          'connection': {
            'id': const DBusString('Home'),
            if (metered != null) 'metered': DBusInt32(metered),
          },
          '802-11-wireless': wirelessFor('Home'),
        },
      );
      when(() => connection.update(any())).thenAnswer((_) async {});
      when(() => mockSettings.connections).thenReturn([connection]);

      await repository.updateNetwork(
        WifiNetwork(name: 'Home', autoJoin: false, lowDataMode: lowDataMode),
      );

      final updated =
          verify(() => connection.update(captureAny())).captured.single
              as Map<String, Map<String, DBusValue>>;
      expect(updated['connection']!['autoconnect'], const DBusBoolean(false));
      return updated['connection']!['metered'];
    }

    test('changing Auto Join leaves it as it was', () async {
      expect(await savedMetered(null, lowDataMode: false), isNull);
      expect(await savedMetered(0, lowDataMode: false), const DBusInt32(0));
      expect(await savedMetered(1, lowDataMode: true), const DBusInt32(1));
    });

    test('turning it on or off is saved', () async {
      expect(await savedMetered(null, lowDataMode: true), const DBusInt32(1));
      expect(await savedMetered(1, lowDataMode: false), const DBusInt32(2));
    });
  });

  test('addNetwork creates hidden network', () async {
    when(() => mockSettings.connections).thenReturn([]);

    when(
      () => mockClient.addAndActivateConnection(
        device: mockWifiDevice,
        connection: any(named: 'connection'),
      ),
    ).thenAnswer((_) async => MockNetworkManagerActiveConnection());

    await repository.addNetwork('HiddenWifi', WirelessSecurity.wpa2Personal);

    final created =
        verify(
              () => mockClient.addAndActivateConnection(
                device: mockWifiDevice,
                connection: captureAny(named: 'connection'),
              ),
            ).captured.single
            as Map<String, Map<String, DBusValue>>;
    expect(created['802-11-wireless']!['hidden'], const DBusBoolean(true));
    // Automatic, as the details page shows it.
    expect(created['ipv6']!['method'], const DBusString('auto'));
  });

  group('a new network whose connection is announced before the reply', () {
    late MockNetworkManagerActiveConnection attempt;

    setUp(() {
      final vpn = MockNetworkManagerActiveConnection();
      when(() => vpn.type).thenReturn('vpn');
      attempt = MockNetworkManagerActiveConnection();
      when(() => attempt.type).thenReturn('802-11-wireless');
      when(() => attempt.devices).thenReturn([mockWifiDevice]);

      // Like the nm package: it listens only after the reply, so it misses
      // the announcement and never completes.
      when(
        () => mockClient.addAndActivateConnection(
          device: mockWifiDevice,
          accessPoint: any(named: 'accessPoint'),
          connection: any(named: 'connection'),
        ),
      ).thenAnswer((_) async {
        connectionAdded
          ..add(vpn)
          ..add(attempt);
        await Future<void>.delayed(Duration.zero);
        return connectionAdded.stream.first;
      });
    });

    test('connectToNetwork returns the attempt', () async {
      final cafeAp = MockNetworkManagerAccessPoint();
      when(() => cafeAp.ssid).thenReturn(utf8.encode('Cafe'));
      when(() => mockWireless.accessPoints).thenReturn([cafeAp]);

      final result = await repository
          .connectToNetwork('Cafe')
          .timeout(const Duration(seconds: 1));
      expect(result, same(attempt));
    });

    test('addNetwork returns the attempt', () async {
      final result = await repository
          .addNetwork('Hidden', WirelessSecurity.wpa2Personal, password: 'pass')
          .timeout(const Duration(seconds: 1));
      expect(result, same(attempt));
    });

    test('a refused request is reported', () async {
      when(
        () => mockClient.addAndActivateConnection(
          device: mockWifiDevice,
          accessPoint: any(named: 'accessPoint'),
          connection: any(named: 'connection'),
        ),
      ).thenAnswer((_) async => throw Exception('refused'));

      await expectLater(
        repository
            .addNetwork(
              'Hidden',
              WirelessSecurity.wpa2Personal,
              password: 'pass',
            )
            .timeout(const Duration(seconds: 1)),
        throwsA(
          isA<Exception>().having((e) => '$e', 'message', contains('refused')),
        ),
      );
    });
  });

  group('addNetwork for a network that is already saved', () {
    late MockNetworkManagerSettingsConnection connection;

    setUp(() {
      connection = MockNetworkManagerSettingsConnection();
      when(() => connection.unsaved).thenReturn(false);
      when(() => connection.getSettings()).thenAnswer(
        (_) async => {
          '802-11-wireless': wirelessFor('HiddenWifi'),
          'ipv4': {'method': const DBusString('manual')},
          '802-11-wireless-security': {'key-mgmt': const DBusString('wpa-psk')},
        },
      );
      when(() => connection.update(any())).thenAnswer((_) async {});
      when(() => mockSettings.connections).thenReturn([connection]);
      when(
        () => mockClient.activateConnection(
          connection: connection,
          device: mockWifiDevice,
        ),
      ).thenAnswer((_) async => MockNetworkManagerActiveConnection());
    });

    test('saves the entered password and security, then connects', () async {
      await repository.addNetwork(
        'HiddenWifi',
        WirelessSecurity.wpa3Personal,
        password: 'new password',
      );

      final updated =
          verifyInOrder([
                () => connection.update(captureAny()),
                () => mockClient.activateConnection(
                  connection: connection,
                  device: mockWifiDevice,
                ),
              ]).captured.first.single
              as Map<String, Map<String, DBusValue>>;
      expect(updated['802-11-wireless-security'], {
        'key-mgmt': const DBusString('sae'),
        'psk': const DBusString('new password'),
      });
      expect(updated['802-11-wireless']!['hidden'], const DBusBoolean(true));
      // IP configuration is preserved.
      expect(updated['ipv4']!['method'], const DBusString('manual'));
    });

    test('without a password, marks the profile hidden and keeps its saved '
        'security', () async {
      await repository.addNetwork('HiddenWifi', WirelessSecurity.none);

      final updated =
          verifyInOrder([
                () => connection.update(captureAny()),
                () => mockClient.activateConnection(
                  connection: connection,
                  device: mockWifiDevice,
                ),
              ]).captured.first.single
              as Map<String, Map<String, DBusValue>>;
      expect(updated, {
        '802-11-wireless': {
          ...wirelessFor('HiddenWifi'),
          'hidden': const DBusBoolean(true),
        },
        'ipv4': {'method': const DBusString('manual')},
        '802-11-wireless-security': {'key-mgmt': const DBusString('wpa-psk')},
      });
    });

    test('without a password, a profile already marked hidden is not saved '
        'again', () async {
      when(() => connection.getSettings()).thenAnswer(
        (_) async => {
          '802-11-wireless': {
            ...wirelessFor('HiddenWifi'),
            'hidden': const DBusBoolean(true),
          },
        },
      );

      await repository.addNetwork('HiddenWifi', WirelessSecurity.none);

      verifyNever(() => connection.update(any()));
      verify(
        () => mockClient.activateConnection(
          connection: connection,
          device: mockWifiDevice,
        ),
      ).called(1);
    });
  });

  test('connectToNetwork activates existing connection', () async {
    final connection = MockNetworkManagerSettingsConnection();

    final ap = MockNetworkManagerAccessPoint();

    when(() => ap.ssid).thenReturn(utf8.encode('Office'));

    when(
      () => ap.wpaFlags,
    ).thenReturn([NetworkManagerWifiAccessPointSecurityFlag.keyManagementPsk]);

    when(
      () => ap.rsnFlags,
    ).thenReturn(<NetworkManagerWifiAccessPointSecurityFlag>[]);

    when(() => mockWireless.accessPoints).thenReturn([ap]);

    when(() => connection.unsaved).thenReturn(false);

    when(() => connection.getSettings()).thenAnswer(
      (_) async => {
        '802-11-wireless': {
          'ssid': DBusArray(
            DBusSignature.byte,
            utf8.encode('Office').map(DBusByte.new).toList(),
          ),
        },
        '802-11-wireless-security': {'key-mgmt': const DBusString('wpa-psk')},
      },
    );

    when(() => mockSettings.connections).thenReturn([connection]);

    when(
      () => mockClient.activateConnection(
        connection: connection,
        device: mockWifiDevice,
        accessPoint: any(named: 'accessPoint'),
      ),
    ).thenAnswer((_) async => MockNetworkManagerActiveConnection());

    await repository.connectToNetwork('Office');

    verify(
      () => mockClient.activateConnection(
        connection: connection,
        device: mockWifiDevice,
        accessPoint: any(named: 'accessPoint'),
      ),
    ).called(1);
  });

  group('connectToNetwork', () {
    MockNetworkManagerAccessPoint ap(
      String ssid, {
      List<NetworkManagerWifiAccessPointSecurityFlag> rsn = const [],
      bool privacy = false,
    }) {
      final mock = MockNetworkManagerAccessPoint();
      when(() => mock.ssid).thenReturn(utf8.encode(ssid));
      when(
        () => mock.wpaFlags,
      ).thenReturn(<NetworkManagerWifiAccessPointSecurityFlag>[]);
      when(() => mock.rsnFlags).thenReturn(rsn);
      when(
        () => mock.flags,
      ).thenReturn([if (privacy) NetworkManagerWifiAccessPointFlag.privacy]);
      return mock;
    }

    MockNetworkManagerSettingsConnection profile(
      String ssid, {
      Map<String, DBusValue>? security,
    }) {
      final connection = MockNetworkManagerSettingsConnection();
      when(() => connection.unsaved).thenReturn(false);
      when(() => connection.getSettings()).thenAnswer(
        (_) async => {
          'connection': {'id': DBusString(ssid)},
          '802-11-wireless': {
            'ssid': DBusArray(
              DBusSignature.byte,
              utf8.encode(ssid).map(DBusByte.new).toList(),
            ),
            if (security != null)
              'security': const DBusString('802-11-wireless-security'),
          },
          'ipv4': {'method': const DBusString('manual')},
          '802-11-wireless-security': ?security,
        },
      );
      when(() => connection.update(any())).thenAnswer((_) async {});
      when(() => connection.delete()).thenAnswer((_) async {});
      return connection;
    }

    // Concrete device/connection values avoid needing mocktail fallbacks.
    void stubActivate(MockNetworkManagerSettingsConnection connection) {
      when(
        () => mockClient.activateConnection(
          connection: connection,
          device: mockWifiDevice,
          accessPoint: any(named: 'accessPoint'),
        ),
      ).thenAnswer((_) async => MockNetworkManagerActiveConnection());
    }

    void stubAddAndActivate() {
      when(
        () => mockClient.addAndActivateConnection(
          device: mockWifiDevice,
          accessPoint: any(named: 'accessPoint'),
          connection: any(named: 'connection'),
        ),
      ).thenAnswer((_) async => MockNetworkManagerActiveConnection());
    }

    const pskFlag = NetworkManagerWifiAccessPointSecurityFlag.keyManagementPsk;
    const wpaPsk = {'key-mgmt': DBusString('wpa-psk')};

    test('saved open network that now uses WPA is updated in place without a '
        'password, so NetworkManager asks the secret agent', () async {
      final cafeAp = ap('Cafe', rsn: [pskFlag]);
      final connection = profile('Cafe');
      when(() => mockWireless.accessPoints).thenReturn([cafeAp]);
      when(() => mockSettings.connections).thenReturn([connection]);
      stubActivate(connection);

      await repository.connectToNetwork('Cafe');

      final updated =
          verify(() => connection.update(captureAny())).captured.single
              as Map<String, Map<String, DBusValue>>;
      expect(updated['802-11-wireless-security'], {
        'key-mgmt': const DBusString('wpa-psk'),
        'psk-flags': const DBusUint32(0),
      });
      // IP configuration is preserved.
      expect(updated['ipv4']!['method'], const DBusString('manual'));

      verifyNever(() => connection.delete());
      verify(
        () => mockClient.activateConnection(
          connection: connection,
          device: mockWifiDevice,
          accessPoint: any(named: 'accessPoint'),
        ),
      ).called(1);
    });

    test('saved WPA network that is now open drops its security', () async {
      final openAp = ap('Cafe');
      final connection = profile('Cafe', security: wpaPsk);
      when(() => mockWireless.accessPoints).thenReturn([openAp]);
      when(() => mockSettings.connections).thenReturn([connection]);
      stubActivate(connection);

      await repository.connectToNetwork('Cafe');

      final updated =
          verify(() => connection.update(captureAny())).captured.single
              as Map<String, Map<String, DBusValue>>;
      expect(updated.containsKey('802-11-wireless-security'), isFalse);
      expect(updated['802-11-wireless']!.containsKey('security'), isFalse);
      verify(
        () => mockClient.activateConnection(
          connection: connection,
          device: mockWifiDevice,
          accessPoint: any(named: 'accessPoint'),
        ),
      ).called(1);
    });

    test('saved WPA network activates directly, without checking for a stored '
        'password', () async {
      final homeAp = ap('Home', rsn: [pskFlag]);
      final connection = profile('Home', security: wpaPsk);
      when(() => mockWireless.accessPoints).thenReturn([homeAp]);
      when(() => mockSettings.connections).thenReturn([connection]);
      stubActivate(connection);

      await repository.connectToNetwork('Home');

      verifyNever(() => connection.update(any()));
      verifyNever(() => connection.getSecrets(any()));
      verify(
        () => mockClient.activateConnection(
          connection: connection,
          device: mockWifiDevice,
          accessPoint: any(named: 'accessPoint'),
        ),
      ).called(1);
    });

    // A saved profile that still suits the access point must be activated
    // as it is: rewriting it would break enterprise, OWE and WEP networks,
    // and needlessly switch a WPA2 network that also offers WPA3 to WPA3.
    for (final (kind, saved, accessPoint) in [
      (
        'WEP',
        {'key-mgmt': const DBusString('none')},
        () => ap('Net', privacy: true),
      ),
      (
        'enterprise',
        {'key-mgmt': const DBusString('wpa-eap')},
        () => ap(
          'Net',
          rsn: [NetworkManagerWifiAccessPointSecurityFlag.keyManagement802_1X],
        ),
      ),
      (
        'OWE',
        {'key-mgmt': const DBusString('owe')},
        () => ap(
          'Net',
          rsn: [NetworkManagerWifiAccessPointSecurityFlag.keyManagementOwe],
        ),
      ),
      (
        'WPA2 on a WPA2/WPA3 access point',
        wpaPsk,
        () => ap(
          'Net',
          rsn: [
            pskFlag,
            NetworkManagerWifiAccessPointSecurityFlag.keyManagementSae,
          ],
        ),
      ),
    ]) {
      test('saved $kind network is activated without rewriting its '
          'security', () async {
        final connection = profile('Net', security: saved);
        final netAp = accessPoint();
        when(() => mockWireless.accessPoints).thenReturn([netAp]);
        when(() => mockSettings.connections).thenReturn([connection]);
        stubActivate(connection);

        await repository.connectToNetwork('Net');

        verifyNever(() => connection.update(any()));
        verify(
          () => mockClient.activateConnection(
            connection: connection,
            device: mockWifiDevice,
            accessPoint: any(named: 'accessPoint'),
          ),
        ).called(1);
      });
    }

    test('saved open network that now uses WEP gets WEP security', () async {
      final connection = profile('Net');
      final wepAp = ap('Net', privacy: true);
      when(() => mockWireless.accessPoints).thenReturn([wepAp]);
      when(() => mockSettings.connections).thenReturn([connection]);
      stubActivate(connection);

      await repository.connectToNetwork('Net');

      final updated =
          verify(() => connection.update(captureAny())).captured.single
              as Map<String, Map<String, DBusValue>>;
      expect(
        updated['802-11-wireless-security']!['key-mgmt'],
        const DBusString('none'),
      );
    });

    test('a profile that cannot be read does not hide the saved one, so no '
        'duplicate is created', () async {
      final unreadable = MockNetworkManagerSettingsConnection();
      when(() => unreadable.unsaved).thenReturn(false);
      when(() => unreadable.getSettings()).thenThrow(Exception('gone'));
      final homeAp = ap('Home', rsn: [pskFlag]);
      final connection = profile('Home', security: wpaPsk);
      when(() => mockWireless.accessPoints).thenReturn([homeAp]);
      when(() => mockSettings.connections).thenReturn([unreadable, connection]);
      stubActivate(connection);
      stubAddAndActivate();

      await repository.connectToNetwork('Home');

      verify(
        () => mockClient.activateConnection(
          connection: connection,
          device: mockWifiDevice,
          accessPoint: any(named: 'accessPoint'),
        ),
      ).called(1);
      verifyNever(
        () => mockClient.addAndActivateConnection(
          device: mockWifiDevice,
          accessPoint: any(named: 'accessPoint'),
          connection: any(named: 'connection'),
        ),
      );
    });

    test(
      'new secured network is added from the access point without a password',
      () async {
        final cafeAp = ap('Cafe', rsn: [pskFlag]);
        when(() => mockWireless.accessPoints).thenReturn([cafeAp]);
        stubAddAndActivate();

        await repository.connectToNetwork('Cafe');

        final connection =
            verify(
                  () => mockClient.addAndActivateConnection(
                    device: mockWifiDevice,
                    accessPoint: cafeAp,
                    connection: captureAny(named: 'connection'),
                  ),
                ).captured.single
                as Map<String, Map<String, DBusValue>>;
        // NetworkManager completes the security from the access point.
        expect(connection, isEmpty);
      },
    );
  });

  test('updateIPSettings updates manual configuration', () async {
    final connection = MockNetworkManagerSettingsConnection();
    final active = MockNetworkManagerActiveConnection();

    when(() => mockWifiDevice.activeConnection).thenReturn(active);
    when(() => active.connection).thenReturn(connection);

    when(() => connection.unsaved).thenReturn(false);

    when(() => connection.getSettings()).thenAnswer(
      (_) async => {
        'connection': {'id': const DBusString('Home')},
        '802-11-wireless': wirelessFor('Home'),
        'ipv4': {},
      },
    );

    when(() => connection.update(any())).thenAnswer((_) async {});

    when(() => mockSettings.connections).thenReturn([connection]);

    when(
      () => mockClient.deactivateConnection(active),
    ).thenAnswer((_) async {});

    when(
      () => mockClient.activateConnection(
        connection: connection,
        device: mockWifiDevice,
      ),
    ).thenAnswer((_) async => active);

    await repository.updateIPSettings(
      const WifiNetwork(name: 'Home'),
      IPv4ConfigType.manual,
      '192.168.1.20',
      '255.255.255.0',
      '192.168.1.1',
    );

    verify(() => connection.update(any())).called(1);
    // One connect restarts the connection: no disconnect first.
    verifyNever(() => mockClient.deactivateConnection(active));
    verify(
      () => mockClient.activateConnection(
        connection: connection,
        device: mockWifiDevice,
      ),
    ).called(1);
  });

  test('updateIPv6Settings updates manual configuration', () async {
    final connection = MockNetworkManagerSettingsConnection();
    final active = MockNetworkManagerActiveConnection();

    when(() => mockWifiDevice.activeConnection).thenReturn(active);
    when(() => active.connection).thenReturn(connection);

    when(() => connection.unsaved).thenReturn(false);

    when(() => connection.getSettings()).thenAnswer(
      (_) async => {
        'connection': {'id': const DBusString('Home')},
        '802-11-wireless': wirelessFor('Home'),
        'ipv6': {},
      },
    );

    when(() => connection.update(any())).thenAnswer((_) async {});

    when(() => mockSettings.connections).thenReturn([connection]);

    when(
      () => mockClient.deactivateConnection(active),
    ).thenAnswer((_) async {});

    when(
      () => mockClient.activateConnection(
        connection: connection,
        device: mockWifiDevice,
      ),
    ).thenAnswer((_) async => active);

    await repository.updateIPv6Settings(
      const WifiNetwork(name: 'Home'),
      IPv6ConfigType.manual,
      '2001:db8::1',
      64,
      '2001:db8::fe',
    );

    verify(() => connection.update(any())).called(1);
    // One connect restarts the connection: no disconnect first.
    verifyNever(() => mockClient.deactivateConnection(active));
    verify(
      () => mockClient.activateConnection(
        connection: connection,
        device: mockWifiDevice,
      ),
    ).called(1);
  });

  group('saving IP settings when nothing changed', () {
    late MockNetworkManagerSettingsConnection connection;
    late MockNetworkManagerActiveConnection active;

    /// The connected profile "Home", with [ip] saved under [key], and [ipv6]
    /// when given.
    void savedIp(
      String key,
      Map<String, DBusValue> ip, {
      Map<String, DBusValue>? ipv6,
    }) {
      connection = MockNetworkManagerSettingsConnection();
      active = MockNetworkManagerActiveConnection();
      when(() => mockWifiDevice.activeConnection).thenReturn(active);
      when(() => active.connection).thenReturn(connection);
      when(() => connection.unsaved).thenReturn(false);
      when(() => connection.getSettings()).thenAnswer(
        (_) async => {
          'connection': {'id': const DBusString('Home')},
          '802-11-wireless': wirelessFor('Home'),
          key: ip,
          'ipv6': ?ipv6,
        },
      );
      when(() => connection.update(any())).thenAnswer((_) async {});
      when(() => mockSettings.connections).thenReturn([connection]);
      when(
        () => mockClient.deactivateConnection(active),
      ).thenAnswer((_) async {});
      when(
        () => mockClient.activateConnection(
          connection: connection,
          device: mockWifiDevice,
        ),
      ).thenAnswer((_) async => active);
    }

    Map<String, DBusValue> manual({int prefix = 64}) => {
      'method': const DBusString('manual'),
      'address-data': DBusArray(DBusSignature('a{sv}'), [
        DBusDict.stringVariant({
          'address': const DBusString('2001:db8::1'),
          'prefix': DBusUint32(prefix),
        }),
      ]),
      'gateway': const DBusString('2001:db8::fe'),
      // NetworkManager also returns the address in the older 'addresses'.
      'addresses': DBusArray(DBusSignature('(ayuay)'), [
        DBusStruct([
          DBusArray.byte([0x20, 0x01, 0x0d, 0xb8, ...List.filled(11, 0), 1]),
          DBusUint32(prefix),
          DBusArray.byte([0x20, 0x01, 0x0d, 0xb8, ...List.filled(11, 0), 0xfe]),
        ]),
      ]),
    };

    /// An automatic profile as NetworkManager returns it, with empty lists.
    Map<String, DBusValue> automatic(String addressesSignature) => {
      'method': const DBusString('auto'),
      'address-data': DBusArray(DBusSignature('a{sv}'), []),
      'addresses': DBusArray(DBusSignature(addressesSignature), []),
    };

    Future<void> saveManual() => repository.updateIPv6Settings(
      const WifiNetwork(name: 'Home'),
      IPv6ConfigType.manual,
      '2001:db8::1',
      64,
      '2001:db8::fe',
    );

    test('the same manual address is not saved again and the network is '
        'not reconnected', () async {
      savedIp('ipv6', manual());

      await saveManual();

      verifyNever(() => connection.update(any()));
      verifyNever(() => mockClient.deactivateConnection(active));
      verifyNever(
        () => mockClient.activateConnection(
          connection: connection,
          device: mockWifiDevice,
          accessPoint: any(named: 'accessPoint'),
        ),
      );
    });

    test('automatic again is not saved again and the network is not '
        'reconnected', () async {
      savedIp('ipv6', automatic('(ayuay)'));

      await repository.updateIPv6Settings(
        const WifiNetwork(name: 'Home'),
        IPv6ConfigType.automatic,
        '',
        0,
        '',
      );

      verifyNever(() => connection.update(any()));
      verifyNever(() => mockClient.deactivateConnection(active));
      verifyNever(
        () => mockClient.activateConnection(
          connection: connection,
          device: mockWifiDevice,
          accessPoint: any(named: 'accessPoint'),
        ),
      );
    });

    test('the same manual IPv4 address is not saved again and the network '
        'is not reconnected', () async {
      savedIp('ipv4', {
        'method': const DBusString('manual'),
        'address-data': DBusArray(DBusSignature('a{sv}'), [
          DBusDict.stringVariant({
            'address': const DBusString('192.168.1.20'),
            'prefix': DBusUint32(24),
          }),
        ]),
        'gateway': const DBusString('192.168.1.1'),
        'addresses': DBusArray(DBusSignature('au'), [
          // 192.168.1.20/24 via 192.168.1.1, in network byte order.
          DBusArray.uint32([0x1401A8C0, 24, 0x0101A8C0]),
        ]),
      });

      await repository.updateIPSettings(
        const WifiNetwork(name: 'Home'),
        IPv4ConfigType.manual,
        '192.168.1.20',
        '255.255.255.0',
        '192.168.1.1',
      );

      verifyNever(() => connection.update(any()));
      verifyNever(() => mockClient.deactivateConnection(active));
      verifyNever(
        () => mockClient.activateConnection(
          connection: connection,
          device: mockWifiDevice,
          accessPoint: any(named: 'accessPoint'),
        ),
      );
    });

    test('automatic IPv4 again is not saved again and the network is not '
        'reconnected', () async {
      savedIp('ipv4', automatic('au'));

      await repository.updateIPSettings(
        const WifiNetwork(name: 'Home'),
        IPv4ConfigType.automatic,
        '',
        '',
        '',
      );

      verifyNever(() => connection.update(any()));
      verifyNever(() => mockClient.deactivateConnection(active));
      verifyNever(
        () => mockClient.activateConnection(
          connection: connection,
          device: mockWifiDevice,
          accessPoint: any(named: 'accessPoint'),
        ),
      );
    });

    /// Manual DNS as NetworkManager returns it: empty values are left out.
    Map<String, DBusValue> manualDns(
      List<String> servers, {
      List<String> domains = const [],
    }) => {
      ...automatic('au'),
      'ignore-auto-dns': const DBusBoolean(true),
      'dns': DBusArray.uint32(servers.map(NetworkManagerUtils.ipv4ToUint32)),
      if (domains.isNotEmpty) 'dns-search': DBusArray.string(domains),
    };

    test('automatic DNS again is not saved again and the network is not '
        'reconnected', () async {
      savedIp('ipv4', automatic('au'));

      await repository.updateDNSSettings(
        const WifiNetwork(name: 'Home'),
        DNSConfigType.automatic,
        [],
        [],
      );

      verifyNever(() => connection.update(any()));
      verifyNever(() => mockClient.deactivateConnection(active));
      verifyNever(
        () => mockClient.activateConnection(
          connection: connection,
          device: mockWifiDevice,
          accessPoint: any(named: 'accessPoint'),
        ),
      );
    });

    test('the same manual DNS servers are not saved again and the network '
        'is not reconnected', () async {
      savedIp('ipv4', manualDns(['1.1.1.1', '8.8.8.8']));

      await repository.updateDNSSettings(
        const WifiNetwork(name: 'Home'),
        DNSConfigType.manual,
        ['1.1.1.1', '8.8.8.8'],
        [],
      );

      verifyNever(() => connection.update(any()));
      verifyNever(() => mockClient.deactivateConnection(active));
      verifyNever(
        () => mockClient.activateConnection(
          connection: connection,
          device: mockWifiDevice,
          accessPoint: any(named: 'accessPoint'),
        ),
      );
    });

    test('the same manual DNS servers and search domains are not saved '
        'again', () async {
      savedIp('ipv4', manualDns(['1.1.1.1'], domains: ['home.lan']));

      await repository.updateDNSSettings(
        const WifiNetwork(name: 'Home'),
        DNSConfigType.manual,
        ['1.1.1.1'],
        ['home.lan'],
      );

      verifyNever(() => connection.update(any()));
      verifyNever(() => mockClient.deactivateConnection(active));
      verifyNever(
        () => mockClient.activateConnection(
          connection: connection,
          device: mockWifiDevice,
          accessPoint: any(named: 'accessPoint'),
        ),
      );
    });

    test('a changed DNS server is saved and applied', () async {
      savedIp('ipv4', manualDns(['1.1.1.1']));
      when(
        () => mockClient.activateConnection(
          connection: connection,
          device: mockWifiDevice,
          accessPoint: any(named: 'accessPoint'),
        ),
      ).thenAnswer((_) async => active);

      await repository.updateDNSSettings(
        const WifiNetwork(name: 'Home'),
        DNSConfigType.manual,
        ['9.9.9.9'],
        [],
      );

      verify(() => connection.update(any())).called(1);
      // One connect restarts the connection: no disconnect first.
      verifyNever(() => mockClient.deactivateConnection(active));
      verify(
        () => mockClient.activateConnection(
          connection: connection,
          device: mockWifiDevice,
        ),
      ).called(1);
    });

    // 2606:4700:4700::1111
    final cloudflareV6 = DBusArray.byte([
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
    ]);

    void stubDnsReconnect() => when(
      () => mockClient.activateConnection(
        connection: connection,
        device: mockWifiDevice,
        accessPoint: any(named: 'accessPoint'),
      ),
    ).thenAnswer((_) async => active);

    Future<void> saveDns(DNSConfigType type, List<String> servers) => repository
        .updateDNSSettings(const WifiNetwork(name: 'Home'), type, servers, []);

    Map<String, Map<String, DBusValue>> savedSettings() =>
        verify(() => connection.update(captureAny())).captured.single
            as Map<String, Map<String, DBusValue>>;

    test('IPv6 DNS servers are saved in the IPv6 settings', () async {
      savedIp('ipv4', automatic('au'), ipv6: automatic('(ayuay)'));
      stubDnsReconnect();

      await saveDns(DNSConfigType.manual, ['1.1.1.1', '2606:4700:4700::1111']);

      final settings = savedSettings();
      expect(
        settings['ipv4']!['dns'],
        DBusArray.uint32([NetworkManagerUtils.ipv4ToUint32('1.1.1.1')]),
      );
      expect(
        settings['ipv6']!['dns'],
        DBusArray(DBusSignature('ay'), [cloudflareV6]),
      );
      expect(settings['ipv6']!['ignore-auto-dns'], const DBusBoolean(true));
    });

    test('the same IPv6 DNS servers are not saved again', () async {
      savedIp(
        'ipv4',
        manualDns(['1.1.1.1']),
        ipv6: {
          ...automatic('(ayuay)'),
          'ignore-auto-dns': const DBusBoolean(true),
          'dns': DBusArray(DBusSignature('ay'), [cloudflareV6]),
        },
      );

      await saveDns(DNSConfigType.manual, ['1.1.1.1', '2606:4700:4700::1111']);

      verifyNever(() => connection.update(any()));
      verifyNever(() => mockClient.deactivateConnection(active));
      verifyNever(
        () => mockClient.activateConnection(
          connection: connection,
          device: mockWifiDevice,
          accessPoint: any(named: 'accessPoint'),
        ),
      );
    });

    test('manual DNS with only IPv4 servers turns off automatic IPv6 DNS '
        'too', () async {
      savedIp('ipv4', automatic('au'), ipv6: automatic('(ayuay)'));
      stubDnsReconnect();

      await saveDns(DNSConfigType.manual, ['1.1.1.1']);

      final ipv6 = savedSettings()['ipv6']!;
      expect(ipv6['ignore-auto-dns'], const DBusBoolean(true));
      expect(ipv6.containsKey('dns'), isFalse);
    });

    test('saving the same IPv4 servers again turns off automatic IPv6 DNS '
        'left on before', () async {
      savedIp('ipv4', manualDns(['1.1.1.1']), ipv6: automatic('(ayuay)'));
      stubDnsReconnect();

      await saveDns(DNSConfigType.manual, ['1.1.1.1']);

      expect(
        savedSettings()['ipv6']!['ignore-auto-dns'],
        const DBusBoolean(true),
      );
    });

    test('automatic DNS clears the IPv6 DNS servers', () async {
      savedIp(
        'ipv4',
        manualDns(['1.1.1.1']),
        ipv6: {
          ...automatic('(ayuay)'),
          'ignore-auto-dns': const DBusBoolean(true),
          'dns': DBusArray(DBusSignature('ay'), [cloudflareV6]),
        },
      );
      stubDnsReconnect();

      await saveDns(DNSConfigType.automatic, []);

      final ipv6 = savedSettings()['ipv6']!;
      expect(ipv6.containsKey('dns'), isFalse);
      expect(ipv6['ignore-auto-dns'], const DBusBoolean(false));
    });

    group('NetworkManager 1.42+ also returns the servers as dns-data', () {
      setUp(() {
        savedIp(
          'ipv4',
          {
            ...manualDns(['1.1.1.1']),
            'dns-data': DBusArray.string(['1.1.1.1']),
          },
          ipv6: {
            ...automatic('(ayuay)'),
            'ignore-auto-dns': const DBusBoolean(true),
            'dns': DBusArray(DBusSignature('ay'), [cloudflareV6]),
            'dns-data': DBusArray.string(['2606:4700:4700::1111']),
          },
        );
        stubDnsReconnect();
      });

      test('automatic DNS clears both', () async {
        await saveDns(DNSConfigType.automatic, []);

        final settings = savedSettings();
        for (final ip in ['ipv4', 'ipv6']) {
          expect(settings[ip]!.containsKey('dns'), isFalse);
          expect(settings[ip]!.containsKey('dns-data'), isFalse);
        }
      });

      test('removing only the IPv6 servers clears both for IPv6', () async {
        await saveDns(DNSConfigType.manual, ['1.1.1.1']);

        final settings = savedSettings();
        expect(settings['ipv6']!.containsKey('dns'), isFalse);
        expect(settings['ipv6']!.containsKey('dns-data'), isFalse);
        expect(
          settings['ipv4']!['dns'],
          DBusArray.uint32([NetworkManagerUtils.ipv4ToUint32('1.1.1.1')]),
        );
      });
    });

    test('a DNS change on the current network reconnects straight '
        'away', () {
      fakeAsync((async) {
        savedIp('ipv4', manualDns(['1.1.1.1']));
        stubDnsReconnect();

        saveDns(DNSConfigType.manual, ['9.9.9.9']);
        // No time passes: only the pending D-Bus calls finish.
        async.flushMicrotasks();

        // One connect restarts the connection: no disconnect first.
        verifyNever(() => mockClient.deactivateConnection(active));
        verify(
          () => mockClient.activateConnection(
            connection: connection,
            device: mockWifiDevice,
            accessPoint: any(named: 'accessPoint'),
          ),
        ).called(1);
      });
    });

    test('a DNS change lets NetworkManager choose the access point, as IP '
        'changes do', () async {
      savedIp('ipv4', manualDns(['1.1.1.1']));
      stubDnsReconnect();
      // Read right after disconnecting, this may already be gone.
      final currentAp = MockNetworkManagerAccessPoint();
      when(() => mockWireless.activeAccessPoint).thenReturn(currentAp);

      await saveDns(DNSConfigType.manual, ['9.9.9.9']);

      verify(
        () => mockClient.activateConnection(
          connection: connection,
          device: mockWifiDevice,
          accessPoint: null,
        ),
      ).called(1);
    });

    test('a changed prefix is saved and applied', () async {
      savedIp('ipv6', manual(prefix: 48));

      await saveManual();

      verify(() => connection.update(any())).called(1);
      // One connect restarts the connection: no disconnect first.
      verifyNever(() => mockClient.deactivateConnection(active));
      verify(
        () => mockClient.activateConnection(
          connection: connection,
          device: mockWifiDevice,
        ),
      ).called(1);
    });
  });

  test('updateDNSSettings updates DNS', () async {
    final connection = MockNetworkManagerSettingsConnection();
    final active = MockNetworkManagerActiveConnection();

    when(() => mockWifiDevice.activeConnection).thenReturn(active);
    when(() => active.connection).thenReturn(connection);

    when(() => connection.unsaved).thenReturn(false);

    when(() => connection.getSettings()).thenAnswer(
      (_) async => {
        'connection': {'id': const DBusString('Home')},
        '802-11-wireless': wirelessFor('Home'),
        'ipv4': {},
      },
    );

    when(() => connection.update(any())).thenAnswer((_) async {});

    when(() => mockSettings.connections).thenReturn([connection]);

    when(
      () => mockClient.deactivateConnection(active),
    ).thenAnswer((_) async {});

    when(
      () => mockClient.activateConnection(
        connection: connection,
        device: mockWifiDevice,
        accessPoint: any(named: 'accessPoint'),
      ),
    ).thenAnswer((_) async => active);

    await repository.updateDNSSettings(
      const WifiNetwork(name: 'Home'),
      DNSConfigType.manual,
      ['8.8.8.8'],
      ['local'],
    );

    verify(() => connection.update(any())).called(1);
    // One connect restarts the connection: no disconnect first.
    verifyNever(() => mockClient.deactivateConnection(active));
    verify(
      () => mockClient.activateConnection(
        connection: connection,
        device: mockWifiDevice,
      ),
    ).called(1);
  });

  group('editing a saved network that is not the current one', () {
    late MockNetworkManagerSettingsConnection connection;

    setUpAll(() {
      registerFallbackValue(MockNetworkManagerActiveConnection());
      registerFallbackValue(MockNetworkManagerSettingsConnection());
      registerFallbackValue(MockNetworkManagerDevice());
      registerFallbackValue(MockNetworkManagerAccessPoint());
    });

    setUp(() {
      connection = MockNetworkManagerSettingsConnection();
      final current = MockNetworkManagerActiveConnection();

      // The device is on another network.
      when(() => mockWifiDevice.activeConnection).thenReturn(current);
      when(
        () => current.connection,
      ).thenReturn(MockNetworkManagerSettingsConnection());

      when(() => connection.unsaved).thenReturn(false);
      when(() => connection.getSettings()).thenAnswer(
        (_) async => {
          'connection': {'id': const DBusString('Office')},
          '802-11-wireless': wirelessFor('Office'),
          'ipv4': {},
          'ipv6': {},
        },
      );
      when(() => connection.update(any())).thenAnswer((_) async {});
      when(() => mockSettings.connections).thenReturn([connection]);
    });

    void verifyNoSwitch() {
      verify(() => connection.update(any())).called(1);
      verifyNever(() => mockClient.deactivateConnection(any()));
      verifyNever(
        () => mockClient.activateConnection(
          connection: any(named: 'connection'),
          device: any(named: 'device'),
          accessPoint: any(named: 'accessPoint'),
        ),
      );
    }

    test('updateIPSettings saves without switching networks', () async {
      await repository.updateIPSettings(
        const WifiNetwork(name: 'Office'),
        IPv4ConfigType.manual,
        '192.168.1.20',
        '255.255.255.0',
        '192.168.1.1',
      );

      verifyNoSwitch();
    });

    test('updateIPv6Settings saves without switching networks', () async {
      await repository.updateIPv6Settings(
        const WifiNetwork(name: 'Office'),
        IPv6ConfigType.manual,
        '2001:db8::1',
        64,
        '2001:db8::fe',
      );

      verifyNoSwitch();
    });

    test('updateDNSSettings saves without switching networks', () async {
      await repository.updateDNSSettings(
        const WifiNetwork(name: 'Office'),
        DNSConfigType.manual,
        ['8.8.8.8'],
        ['local'],
      );

      verifyNoSwitch();
    });

    test('updateIPSettings saves without connecting when nothing is '
        'connected', () async {
      when(() => mockWifiDevice.activeConnection).thenReturn(null);

      await repository.updateIPSettings(
        const WifiNetwork(name: 'Office'),
        IPv4ConfigType.manual,
        '192.168.1.20',
        '255.255.255.0',
        '192.168.1.1',
      );

      verifyNoSwitch();
    });
  });

  group('signal of a network with several access points', () {
    MockNetworkManagerAccessPoint meshAp(int strength) {
      final ap = MockNetworkManagerAccessPoint();
      when(() => ap.ssid).thenReturn(utf8.encode('Mesh'));
      when(() => ap.strength).thenReturn(strength);
      when(() => ap.wpaFlags).thenReturn([]);
      when(() => ap.rsnFlags).thenReturn([]);
      when(() => ap.flags).thenReturn([]);
      return ap;
    }

    void saveMesh() {
      final connection = MockNetworkManagerSettingsConnection();
      when(() => connection.unsaved).thenReturn(false);
      when(
        () => connection.getSettings(),
      ).thenAnswer((_) async => {'802-11-wireless': wirelessFor('Mesh')});
      when(() => mockSettings.connections).thenReturn([connection]);
      when(() => mockWireless.bitrate).thenReturn(0);
    }

    test('an available network shows the strongest', () async {
      final aps = [meshAp(20), meshAp(95), meshAp(50)];
      when(() => mockWireless.accessPoints).thenReturn(aps);

      final available = await repository.getAvailableNetworks(
        requestScan: false,
        savedNetworks: const [],
      );
      expect(available.single.rawSignalStrength, 95);
      expect(available.single.signalLevel, 3);
    });

    test('a saved network shows the strongest', () async {
      saveMesh();
      final aps = [meshAp(20), meshAp(95)];
      when(() => mockWireless.accessPoints).thenReturn(aps);

      final saved = await repository.getSavedNetworks();
      expect(saved.single.rawSignalStrength, 95);
    });

    test('the connected network shows the one in use', () async {
      saveMesh();
      final inUse = meshAp(50);
      final aps = [meshAp(20), meshAp(95), inUse];
      when(() => mockWireless.accessPoints).thenReturn(aps);
      when(() => mockWireless.activeAccessPoint).thenReturn(inUse);

      final saved = await repository.getSavedNetworks();
      expect(saved.single.isConnected, isTrue);
      expect(saved.single.rawSignalStrength, 50);
    });
  });

  group('the connected network, when it is not in the scan list', () {
    late MockNetworkManagerActiveConnection active;

    /// Saves "Home" under the label [id], and connects the device to it.
    void connectedToHome({required String id}) {
      final connection = MockNetworkManagerSettingsConnection();
      when(() => connection.unsaved).thenReturn(false);
      when(() => connection.getSettings()).thenAnswer(
        (_) async => {
          'connection': {'id': DBusString(id)},
          '802-11-wireless': wirelessFor('Home'),
        },
      );
      when(() => mockSettings.connections).thenReturn([connection]);

      active = MockNetworkManagerActiveConnection();
      when(() => active.id).thenReturn(id);
      when(() => active.connection).thenReturn(connection);
      when(() => mockWifiDevice.activeConnection).thenReturn(active);
      when(() => mockWireless.bitrate).thenReturn(0);
    }

    void activeAccessPoint(String ssid) {
      final activeAp = MockNetworkManagerAccessPoint();
      when(() => activeAp.ssid).thenReturn(utf8.encode(ssid));
      when(() => activeAp.strength).thenReturn(80);
      when(() => activeAp.wpaFlags).thenReturn([]);
      when(() => activeAp.rsnFlags).thenReturn([]);
      when(() => activeAp.flags).thenReturn([]);
      when(() => mockWireless.activeAccessPoint).thenReturn(activeAp);
    }

    Future<void> expectHomeConnected({required int strength}) async {
      final saved = await repository.getSavedNetworks();
      expect(saved.single.isConnected, isTrue);
      expect(saved.single.rawSignalStrength, strength);

      final mine = await repository.getMyNetworks(savedNetworks: saved);
      expect(mine.single.name, 'Home');
    }

    test('is found by the name of the active access point', () async {
      connectedToHome(id: 'Home 1');
      activeAccessPoint('Home');

      await expectHomeConnected(strength: 80);
    });

    test('is found by its profile when the active access point is not '
        'known', () async {
      connectedToHome(id: 'Home 1');

      await expectHomeConnected(strength: 0);
    });

    test('is found by its profile when the active access point hides its '
        'name', () async {
      connectedToHome(id: 'Home 1');
      activeAccessPoint('');

      await expectHomeConnected(strength: 80);
    });

    test('is not another network whose label has the same name', () async {
      connectedToHome(id: 'Home');
      activeAccessPoint('Office');

      final saved = await repository.getSavedNetworks();
      expect(saved.single.isConnected, isFalse);
    });
  });

  group('editing a network saved twice', () {
    late MockNetworkManagerSettingsConnection other;
    late MockNetworkManagerSettingsConnection current;

    /// A profile of "Home" named [id], with manual [dns] when given.
    MockNetworkManagerSettingsConnection profile(String id, {String? dns}) {
      final connection = MockNetworkManagerSettingsConnection();
      when(() => connection.unsaved).thenReturn(false);
      when(() => connection.getSettings()).thenAnswer(
        (_) async => {
          'connection': {'id': DBusString(id)},
          '802-11-wireless': wirelessFor('Home'),
          'ipv4': {
            if (dns != null) ...{
              'ignore-auto-dns': const DBusBoolean(true),
              'dns': DBusArray.uint32([NetworkManagerUtils.ipv4ToUint32(dns)]),
            },
          },
          'ipv6': {},
        },
      );
      when(() => connection.update(any())).thenAnswer((_) async {});
      return connection;
    }

    setUp(() {
      // Two profiles for "Home"; the device is on the second one, which is
      // the one the list shows.
      other = profile('Home');
      current = profile('Home 1');
      when(() => mockSettings.connections).thenReturn([other, current]);

      final active = MockNetworkManagerActiveConnection();
      when(() => mockWifiDevice.activeConnection).thenReturn(active);
      when(() => active.connection).thenReturn(current);
      when(
        () => mockClient.deactivateConnection(active),
      ).thenAnswer((_) async {});
      when(
        () => mockClient.activateConnection(
          connection: current,
          device: mockWifiDevice,
          accessPoint: any(named: 'accessPoint'),
        ),
      ).thenAnswer((_) async => active);
    });

    test('the list shows the connected profile, wherever it is '
        'listed', () async {
      // As NetworkManager lists them: the connected profile first.
      current = profile('Home', dns: '1.1.1.1');
      other = profile('Home 2', dns: '10.10.10.10');
      when(() => mockSettings.connections).thenReturn([current, other]);
      when(
        () => mockWifiDevice.activeConnection!.connection,
      ).thenReturn(current);

      // Both profiles are for the access point the device is on.
      final homeAp = MockNetworkManagerAccessPoint();
      when(() => homeAp.ssid).thenReturn(utf8.encode('Home'));
      when(() => homeAp.wpaFlags).thenReturn([]);
      when(() => homeAp.rsnFlags).thenReturn([]);
      when(() => homeAp.flags).thenReturn([]);
      when(() => homeAp.strength).thenReturn(80);
      when(() => homeAp.frequency).thenReturn(2412);
      when(() => mockWireless.accessPoints).thenReturn([homeAp]);
      when(() => mockWireless.activeAccessPoint).thenReturn(homeAp);
      when(() => mockWireless.bitrate).thenReturn(0);

      final saved = await repository.getSavedNetworks();

      expect(saved.single.dnsServers, ['1.1.1.1']);
    });

    void verifyEditedCurrent() {
      verify(() => current.update(any())).called(1);
      verifyNever(() => other.update(any()));
    }

    test('getSavedPassword reads the connected profile', () async {
      for (final (connection, password) in [
        (other, 'old-password'),
        (current, 'new-password'),
      ]) {
        when(() => connection.getSecrets(any())).thenAnswer(
          (_) async => {
            '802-11-wireless-security': {'psk': DBusString(password)},
          },
        );
      }

      expect(await repository.getSavedPassword('Home'), 'new-password');
    });

    test('updateNetwork changes every profile, so none is left to join '
        'by itself', () async {
      await repository.updateNetwork(
        const WifiNetwork(name: 'Home', autoJoin: false, lowDataMode: true),
      );

      for (final connection in [current, other]) {
        final updated =
            verify(() => connection.update(captureAny())).captured.single
                as Map<String, Map<String, DBusValue>>;
        expect(updated['connection']!['autoconnect'], const DBusBoolean(false));
        expect(updated['connection']!['metered'], const DBusInt32(1));
      }
    });

    test('updateNetwork leaves other networks alone', () async {
      final office = MockNetworkManagerSettingsConnection();
      when(() => office.unsaved).thenReturn(false);
      when(
        () => office.getSettings(),
      ).thenAnswer((_) async => {'802-11-wireless': wirelessFor('Office')});
      when(() => mockSettings.connections).thenReturn([other, office, current]);

      await repository.updateNetwork(
        const WifiNetwork(name: 'Home', autoJoin: false),
      );

      verifyNever(() => office.update(any()));
    });

    test('updateIPSettings edits the connected profile', () async {
      await repository.updateIPSettings(
        const WifiNetwork(name: 'Home'),
        IPv4ConfigType.manual,
        '192.168.1.20',
        '255.255.255.0',
        '192.168.1.1',
      );

      verifyEditedCurrent();
    });

    test('updateIPv6Settings edits the connected profile', () async {
      await repository.updateIPv6Settings(
        const WifiNetwork(name: 'Home'),
        IPv6ConfigType.manual,
        '2001:db8::1',
        64,
        '2001:db8::fe',
      );

      verifyEditedCurrent();
    });

    test('updateDNSSettings edits the connected profile', () async {
      await repository.updateDNSSettings(
        const WifiNetwork(name: 'Home'),
        DNSConfigType.manual,
        ['8.8.8.8'],
        ['local'],
      );

      verifyEditedCurrent();
    });
  });

  // A change that does not happen must fail, so the screen can say so.
  group('failed changes are reported', () {
    late MockNetworkManagerSettingsConnection home;

    setUp(() {
      home = MockNetworkManagerSettingsConnection();
      when(() => home.unsaved).thenReturn(false);
      when(() => home.getSettings()).thenAnswer(
        (_) async => {
          'connection': {'id': const DBusString('Home')},
          '802-11-wireless': wirelessFor('Home'),
          'ipv4': {},
          'ipv6': {},
        },
      );
      when(
        () => home.update(any()),
      ).thenThrow(Exception('NetworkManager refused'));
      when(() => home.delete()).thenThrow(Exception('NetworkManager refused'));
      when(() => mockSettings.connections).thenReturn([home]);
    });

    const homeNetwork = WifiNetwork(name: 'Home');

    test('updateNetwork', () {
      expect(repository.updateNetwork(homeNetwork), throwsException);
    });

    test('updateIPSettings', () {
      expect(
        repository.updateIPSettings(
          homeNetwork,
          IPv4ConfigType.manual,
          '192.168.1.20',
          '255.255.255.0',
          '192.168.1.1',
        ),
        throwsException,
      );
    });

    test('updateIPSettings with an invalid subnet mask', () {
      expect(
        repository.updateIPSettings(
          homeNetwork,
          IPv4ConfigType.manual,
          '192.168.1.20',
          '255.0.255.0',
          '192.168.1.1',
        ),
        throwsArgumentError,
      );
    });

    test('updateIPv6Settings', () {
      expect(
        repository.updateIPv6Settings(
          homeNetwork,
          IPv6ConfigType.manual,
          '2001:db8::1',
          64,
          '2001:db8::fe',
        ),
        throwsException,
      );
    });

    test('updateDNSSettings', () {
      expect(
        repository.updateDNSSettings(
          homeNetwork,
          DNSConfigType.manual,
          ['8.8.8.8'],
          ['local'],
        ),
        throwsException,
      );
    });

    test('forgetNetwork', () {
      expect(repository.forgetNetwork(homeNetwork), throwsException);
    });

    test('a change to a network with no saved profile', () {
      const gone = WifiNetwork(name: 'Gone');
      expect(repository.updateNetwork(gone), throwsStateError);
      expect(
        repository.updateIPSettings(gone, IPv4ConfigType.automatic, '', '', ''),
        throwsStateError,
      );
      expect(
        repository.updateIPv6Settings(
          gone,
          IPv6ConfigType.automatic,
          '',
          0,
          '',
        ),
        throwsStateError,
      );
      expect(
        repository.updateDNSSettings(gone, DNSConfigType.automatic, [], []),
        throwsStateError,
      );
    });
  });

  group('several adapters', () {
    late MockNetworkManagerDevice usb;
    late MockNetworkManagerDeviceWireless usbWireless;

    setUp(() {
      usb = MockNetworkManagerDevice();
      usbWireless = MockNetworkManagerDeviceWireless();
      when(() => usb.deviceType).thenReturn(NetworkManagerDeviceType.wifi);
      when(() => usb.managed).thenReturn(true);
      when(() => usb.state).thenReturn(NetworkManagerDeviceState.disconnected);
      when(() => usb.interface).thenReturn('wlan1');
      when(() => usb.wireless).thenReturn(usbWireless);
      when(() => usb.activeConnection).thenReturn(null);
      when(() => usbWireless.permHwAddress).thenReturn('AA:BB:CC:00:00:01');
      when(() => usbWireless.accessPoints).thenReturn([]);
      when(() => mockWifiDevice.interface).thenReturn('wlan0');
      when(() => mockWireless.permHwAddress).thenReturn('00:11:22:33:44:55');
    });

    void builtInIs(NetworkManagerDeviceState state) =>
        when(() => mockWifiDevice.state).thenReturn(state);

    void present(List<NetworkManagerDevice> devices) =>
        when(() => mockClient.devices).thenReturn(devices);

    test('starts on the connected one, otherwise on the first', () {
      present([usb, mockWifiDevice]);
      expect(repository.getWifiDevice(), mockWifiDevice);

      builtInIs(NetworkManagerDeviceState.disconnected);
      expect(WirelessRepositoryImpl(client: mockClient).getWifiDevice(), usb);
    });

    test('leaves out an unmanaged one until it is managed', () {
      when(() => usb.managed).thenReturn(false);
      builtInIs(NetworkManagerDeviceState.disconnected);
      present([usb, mockWifiDevice]);
      expect(repository.getWifiDevice(), mockWifiDevice);
      expect(repository.getAdapters().map((a) => a.interface), ['wlan0']);
      expect(() => repository.useAdapter('wlan1'), throwsException);

      // Now like one that was just added.
      when(() => usb.managed).thenReturn(true);
      expect(repository.getWifiDevice(), usb);
      expect(repository.getAdapters().map((a) => a.interface), [
        'wlan1',
        'wlan0',
      ]);
    });

    test('changes are reported for unmanaged ones too', () async {
      final builtInEvents = StreamController<List<String>>.broadcast();
      final usbEvents = StreamController<List<String>>.broadcast();
      when(
        () => mockWifiDevice.propertiesChanged,
      ).thenAnswer((_) => builtInEvents.stream);
      when(() => usb.propertiesChanged).thenAnswer((_) => usbEvents.stream);
      when(() => usb.managed).thenReturn(false);
      present([mockWifiDevice, usb]);

      final events = <List<String>>[];
      final subscription = repository.getAdapterEventsStream().listen(
        events.add,
      );
      builtInEvents.add(['State']);
      usbEvents.add(['Managed']);
      await pumpEventQueue();
      expect(
        events,
        unorderedEquals([
          ['State'],
          ['Managed'],
        ]),
      );

      await subscription.cancel();
      expect(builtInEvents.hasListener, isFalse);
      expect(usbEvents.hasListener, isFalse);
    });

    test('stays in use when it disconnects and another connects', () {
      present([mockWifiDevice, usb]);
      expect(repository.getWifiDevice(), mockWifiDevice);

      builtInIs(NetworkManagerDeviceState.disconnected);
      when(() => usb.state).thenReturn(NetworkManagerDeviceState.activated);
      expect(repository.getWifiDevice(), mockWifiDevice);
    });

    test('an added one takes over only from an idle one', () {
      for (final (state, expected) in [
        (NetworkManagerDeviceState.activated, mockWifiDevice),
        (NetworkManagerDeviceState.needAuth, mockWifiDevice),
        (NetworkManagerDeviceState.disconnected, usb),
      ]) {
        builtInIs(state);
        present([mockWifiDevice]);
        final repository = WirelessRepositoryImpl(client: mockClient)
          ..getWifiDevice();
        present([mockWifiDevice, usb]);
        expect(repository.getWifiDevice(), expected, reason: '$state');
      }
    });

    test('an added one does not replace the chosen one', () {
      builtInIs(NetworkManagerDeviceState.disconnected);
      present([mockWifiDevice]);
      repository.useAdapter('wlan0');
      repository.getWifiDevice();

      present([mockWifiDevice, usb]);
      expect(repository.getWifiDevice(), mockWifiDevice);
    });

    test('a removed one is replaced by one that is left', () {
      present([mockWifiDevice, usb]);
      repository.useAdapter('wlan1');
      expect(repository.getWifiDevice(), usb);

      present([mockWifiDevice]);
      expect(repository.getWifiDevice(), mockWifiDevice);

      present([]);
      expect(repository.getWifiDevice(), isNull);
      expect(repository.getAdapters(), isEmpty);
    });

    test('choosing one changes the one in use', () {
      present([mockWifiDevice, usb]);
      repository.useAdapter('wlan1');

      expect(repository.getAdapters(), const [
        WifiAdapter(interface: 'wlan0', address: '00:11:22:33:44:55'),
        WifiAdapter(
          interface: 'wlan1',
          address: 'AA:BB:CC:00:00:01',
          isInUse: true,
        ),
      ]);
      expect(() => repository.useAdapter('wlan9'), throwsException);
    });

    test('a connection another adapter starts is not our attempt', () async {
      present([mockWifiDevice, usb]);
      final other = MockNetworkManagerActiveConnection();
      when(() => other.type).thenReturn('802-11-wireless');
      when(() => other.devices).thenReturn([mockWifiDevice]);
      final attempt = MockNetworkManagerActiveConnection();
      when(() => attempt.type).thenReturn('802-11-wireless');
      when(() => attempt.devices).thenReturn([usb]);
      when(
        () => mockClient.addAndActivateConnection(
          device: usb,
          accessPoint: any(named: 'accessPoint'),
          connection: any(named: 'connection'),
        ),
      ).thenAnswer((_) {
        connectionAdded
          ..add(other)
          ..add(attempt);
        return Completer<NetworkManagerActiveConnection>().future;
      });
      repository.useAdapter('wlan1');

      final result = await repository
          .addNetwork('Hidden', WirelessSecurity.wpa2Personal, password: 'pass')
          .timeout(const Duration(seconds: 1));
      expect(result, same(attempt));
    });

    test('connects with a profile the adapter can use', () async {
      MockNetworkManagerSettingsConnection profile({
        String? interface,
        List<int>? mac,
      }) {
        final connection = MockNetworkManagerSettingsConnection();
        when(() => connection.unsaved).thenReturn(false);
        when(() => connection.getSettings()).thenAnswer(
          (_) async => {
            'connection': {
              if (interface != null) 'interface-name': DBusString(interface),
            },
            '802-11-wireless': {
              ...wirelessFor('Home'),
              if (mac != null) 'mac-address': DBusArray.byte(mac),
            },
          },
        );
        return connection;
      }

      final otherInterface = profile(interface: 'wlan0');
      final otherAddress = profile(mac: [0x00, 0x11, 0x22, 0x33, 0x44, 0x55]);
      final fitting = profile(
        interface: 'wlan1',
        mac: [0xAA, 0xBB, 0xCC, 0x00, 0x00, 0x01],
      );
      when(
        () => mockSettings.connections,
      ).thenAnswer((_) => [otherInterface, otherAddress, fitting]);
      final attempt = MockNetworkManagerActiveConnection();
      when(
        () => mockClient.activateConnection(connection: fitting, device: usb),
      ).thenAnswer((_) async => attempt);
      present([mockWifiDevice, usb]);
      repository.useAdapter('wlan1');

      expect(await repository.connectToNetwork('Home'), same(attempt));
    });

    test('connectivity is that of the adapter in use', () {
      present([mockWifiDevice, usb]);
      when(
        () => mockWifiDevice.ip4Connectivity,
      ).thenReturn(NetworkManagerConnectivityState.full);
      when(
        () => usb.ip4Connectivity,
      ).thenReturn(NetworkManagerConnectivityState.limited);
      when(
        () => usb.ip6Connectivity,
      ).thenReturn(NetworkManagerConnectivityState.none);

      expect(
        repository.getConnectivityState(),
        NetworkManagerConnectivityState.full,
      );
      repository.useAdapter('wlan1');
      expect(
        repository.getConnectivityState(),
        NetworkManagerConnectivityState.limited,
      );
    });
  });

  group('Lifecycle & Close', () {
    test('close calls client close when connected', () async {
      when(() => mockClient.close()).thenAnswer((_) async {});
      await repository.close();
      verify(() => mockClient.close()).called(1);
    });

    test('close does nothing when uninitialized', () async {
      final uninitializedRepo = WirelessRepositoryImpl();
      await expectLater(uninitializedRepo.close(), completes);
    });
  });
}

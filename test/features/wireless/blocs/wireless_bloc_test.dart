import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mechanix_settings/features/wireless/blocs/wireless_bloc.dart';
import 'package:mechanix_settings/features/wireless/data/models/enums.dart';
import 'package:mechanix_settings/features/wireless/data/models/wifi_adapter.dart';
import 'package:mechanix_settings/features/wireless/data/models/wifi_network.dart';
import 'package:mechanix_settings/features/wireless/data/repositories/wireless_repository.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nm/nm.dart';

class MockWirelessRepository extends Mock implements WirelessRepository {}

class MockActiveConnection extends Mock
    implements NetworkManagerActiveConnection {}

void main() {
  late MockWirelessRepository mockWirelessRepository;

  final testWifiNetwork = const WifiNetwork(
    name: 'Test_WiFi',
    isConnected: false,
    security: WirelessSecurity.wpa2Personal,
  );

  final testConnectedWifiNetwork = const WifiNetwork(
    name: 'Test_WiFi_Connected',
    isConnected: true,
    security: WirelessSecurity.wpa2Personal,
  );

  setUpAll(() {
    registerFallbackValue(testWifiNetwork);
    registerFallbackValue(WirelessSecurity.none);
    registerFallbackValue(IPv4ConfigType.manual);
    registerFallbackValue(IPv6ConfigType.manual);
    registerFallbackValue(DNSConfigType.manual);
    registerFallbackValue(MockActiveConnection());
  });

  void setupDefaultMocks(MockWirelessRepository repository) {
    when(() => repository.init()).thenAnswer((_) async {});
    when(() => repository.getAdapters()).thenReturn([]);
    when(
      () => repository.getAdapterEventsStream(),
    ).thenAnswer((_) => const Stream<List<String>>.empty());
    when(() => repository.isWirelessEnabled()).thenReturn(false);
    when(() => repository.requestScan()).thenAnswer((_) async {});
    when(
      () => repository.getConnectivityState(),
    ).thenReturn(NetworkManagerConnectivityState.unknown);
    when(
      () => repository.getWifiEventsStream(),
    ).thenAnswer((_) => const Stream<List<String>>.empty());
    when(
      () => repository.getDeviceEventsStream(),
    ).thenAnswer((_) => const Stream<List<String>>.empty());
    when(
      () => repository.getWirelessDeviceEventsStream(),
    ).thenAnswer((_) => const Stream<List<String>>.empty());
    when(
      () => repository.addNetwork(any(), any()),
    ).thenAnswer((_) async => MockActiveConnection());
    when(
      () => repository.connectionAttemptState(any()),
    ).thenReturn(ConnectionAttemptState.inProgress);
    when(() => repository.getWifiDeviceFailureReason()).thenReturn(null);
    when(() => repository.forgetNetwork(any())).thenAnswer((_) async {});
    when(() => repository.updateNetwork(any())).thenAnswer((_) async {});
    when(
      () => repository.updateIPSettings(
        any(),
        any(),
        any(that: anything),
        any(that: anything),
        any(that: anything),
      ),
    ).thenAnswer((_) async {});
    when(
      () => repository.updateIPv6Settings(
        any(),
        any(),
        any(that: anything),
        any(that: anything),
        any(that: anything),
      ),
    ).thenAnswer((_) async {});
    when(
      () => repository.updateDNSSettings(
        any(),
        any(),
        any(that: anything),
        any(that: anything),
      ),
    ).thenAnswer((_) async {});
    when(() => repository.close()).thenAnswer((_) async {});
  }

  void stubWirelessActiveDefaults(
    MockWirelessRepository repository, {
    List<WifiNetwork>? savedNetworks,
  }) {
    when(() => repository.isWirelessEnabled()).thenReturn(true);
    when(
      () => repository.getSavedNetworks(),
    ).thenAnswer((_) async => savedNetworks ?? []);
    when(
      () =>
          repository.getMyNetworks(savedNetworks: any(named: 'savedNetworks')),
    ).thenAnswer((_) async => []);
    when(
      () => repository.getAvailableNetworks(
        requestScan: any(named: 'requestScan'),
        savedNetworks: any(named: 'savedNetworks'),
      ),
    ).thenAnswer((_) async => []);
    when(
      () => repository.getWifiDeviceState(),
    ).thenReturn(NetworkManagerDeviceState.activated);
  }

  setUp(() {
    mockWirelessRepository = MockWirelessRepository();
  });

  tearDown(() async {
    await Future.delayed(Duration.zero);
  });

  group('WirelessBloc Initial State', () {
    test('initial state defaults to uninitialized repository state', () {
      setupDefaultMocks(mockWirelessRepository);
      final bloc = WirelessBloc(wirelessRepository: mockWirelessRepository);
      expect(bloc.state.isWirelessOn, false);
      expect(
        bloc.state.connectivityState,
        NetworkManagerConnectivityState.unknown,
      );
    });

    test(
      'initial state immediately reflects initialized repository state when wireless is enabled',
      () {
        setupDefaultMocks(mockWirelessRepository);
        when(() => mockWirelessRepository.isWirelessEnabled()).thenReturn(true);
        when(
          () => mockWirelessRepository.getConnectivityState(),
        ).thenReturn(NetworkManagerConnectivityState.full);

        final bloc = WirelessBloc(wirelessRepository: mockWirelessRepository);
        expect(bloc.state.isWirelessOn, true);
        expect(
          bloc.state.connectivityState,
          NetworkManagerConnectivityState.full,
        );
      },
    );
  });

  group('InitWifi', () {
    blocTest<WirelessBloc, WirelessState>(
      'initializes repository, subscribes to streams and adds LoadWireless',
      build: () {
        mockWirelessRepository = MockWirelessRepository();
        setupDefaultMocks(mockWirelessRepository);
        stubWirelessActiveDefaults(mockWirelessRepository);
        when(() => mockWirelessRepository.isWirelessEnabled()).thenReturn(true);
        when(
          () => mockWirelessRepository.getSavedNetworks(),
        ).thenAnswer((_) async => [testWifiNetwork]);
        when(
          () => mockWirelessRepository.getMyNetworks(
            savedNetworks: any(named: 'savedNetworks'),
          ),
        ).thenAnswer((_) async => []);
        when(
          () => mockWirelessRepository.getWifiDeviceState(),
        ).thenReturn(NetworkManagerDeviceState.activated);
        when(
          () => mockWirelessRepository.getAvailableNetworks(
            requestScan: any(named: 'requestScan'),
            savedNetworks: any(named: 'savedNetworks'),
          ),
        ).thenAnswer((_) async => []);
        return WirelessBloc(wirelessRepository: mockWirelessRepository);
      },
      seed: () => const WirelessState(),
      act: (bloc) => bloc.add(InitWifi()),
      expect: () => [
        isA<WirelessState>()
            .having((s) => s.isWirelessOn, 'isWirelessOn', true)
            .having((s) => s.savedNetworks, 'savedNetworks', []),
        isA<WirelessState>()
            .having((s) => s.isWirelessOn, 'isWirelessOn', true)
            .having((s) => s.savedNetworks, 'savedNetworks', [testWifiNetwork]),
      ],
      verify: (_) {
        verify(() => mockWirelessRepository.init()).called(1);
        verify(() => mockWirelessRepository.getWifiEventsStream()).called(1);
        verify(() => mockWirelessRepository.getDeviceEventsStream()).called(1);
        verify(
          () => mockWirelessRepository.getWirelessDeviceEventsStream(),
        ).called(1);
      },
    );
  });

  group('adapters', () {
    const wlan0 = WifiAdapter(interface: 'wlan0', address: 'A', isInUse: true);
    const wlan1 = WifiAdapter(interface: 'wlan1', address: 'B');
    const switched = [
      WifiAdapter(interface: 'wlan0', address: 'A'),
      WifiAdapter(interface: 'wlan1', address: 'B', isInUse: true),
    ];
    late StreamController<List<String>> clientEvents;
    late StreamController<List<String>> oldDevice;
    late StreamController<List<String>> newDevice;
    late WirelessBloc bloc;

    Future<void> settle() => Future.delayed(const Duration(milliseconds: 20));

    setUp(() async {
      clientEvents = StreamController.broadcast();
      oldDevice = StreamController.broadcast();
      newDevice = StreamController.broadcast();
      setupDefaultMocks(mockWirelessRepository);
      stubWirelessActiveDefaults(mockWirelessRepository);
      when(
        () => mockWirelessRepository.getWifiEventsStream(),
      ).thenAnswer((_) => clientEvents.stream);
      when(
        () => mockWirelessRepository.getDeviceEventsStream(),
      ).thenAnswer((_) => oldDevice.stream);
      when(
        () => mockWirelessRepository.getAdapters(),
      ).thenReturn([wlan0, wlan1]);
      bloc = WirelessBloc(wirelessRepository: mockWirelessRepository);
      addTearDown(bloc.close);
      bloc.add(InitWifi());
      await settle();
    });

    void adapterInUseBecomesWlan1() {
      when(() => mockWirelessRepository.getAdapters()).thenReturn(switched);
      when(
        () => mockWirelessRepository.getDeviceEventsStream(),
      ).thenAnswer((_) => newDevice.stream);
    }

    test('are known after start-up', () {
      expect(bloc.state.adapters, [wlan0, wlan1]);
    });

    test('follows the adapter that takes over on a change', () async {
      adapterInUseBecomesWlan1();
      clientEvents.add(['Devices']);
      await settle();

      expect(bloc.state.adapters, switched);
      expect(oldDevice.hasListener, isFalse);
      expect(newDevice.hasListener, isTrue);
    });

    test('shows an adapter once it is managed and has its name', () async {
      final adapterEvents = StreamController<List<String>>.broadcast();
      when(
        () => mockWirelessRepository.getAdapterEventsStream(),
      ).thenAnswer((_) => adapterEvents.stream);
      when(() => mockWirelessRepository.getAdapters()).thenReturn([wlan0]);
      clientEvents.add(['Devices']);
      await settle();
      expect(bloc.state.adapters, [wlan0]);

      for (final (event, adapters) in [
        ('Managed', [wlan0, wlan1]),
        ('Interface', switched),
      ]) {
        when(() => mockWirelessRepository.getAdapters()).thenReturn(adapters);
        adapterEvents.add(['State']);
        await settle();
        expect(bloc.state.adapters, isNot(adapters));

        adapterEvents.add([event]);
        await settle();
        expect(bloc.state.adapters, adapters, reason: event);
      }
    });

    test('follows and loads the chosen adapter', () async {
      when(
        () => mockWirelessRepository.useAdapter('wlan1'),
      ).thenAnswer((_) => adapterInUseBecomesWlan1());
      when(
        () => mockWirelessRepository.getSavedNetworks(),
      ).thenAnswer((_) async => [testWifiNetwork]);

      bloc.add(const SelectWifiAdapter('wlan1'));
      await settle();

      expect(bloc.state.adapters, switched);
      expect(bloc.state.savedNetworks, [testWifiNetwork]);
      expect(oldDevice.hasListener, isFalse);
      expect(newDevice.hasListener, isTrue);
    });

    test('keeps the adapter while connecting', () async {
      when(
        () => mockWirelessRepository.connectToNetwork(any()),
      ).thenAnswer((_) async => MockActiveConnection());
      bloc.add(const ConnectToNetworkEvent('Home'));
      await settle();

      bloc.add(const SelectWifiAdapter('wlan1'));
      await settle();

      verifyNever(() => mockWirelessRepository.useAdapter(any()));
    });

    test('reports a failed switch', () async {
      when(
        () => mockWirelessRepository.useAdapter('wlan1'),
      ).thenThrow(Exception('gone'));

      bloc.add(const SelectWifiAdapter('wlan1'));
      await settle();

      expect(bloc.state.error?.type, WirelessErrorType.adapterSwitchFailed);
      expect(bloc.state.adapters, [wlan0, wlan1]);
    });

    test('shows a change in the connectivity of the adapter', () async {
      when(
        () => mockWirelessRepository.getConnectivityState(),
      ).thenReturn(NetworkManagerConnectivityState.limited);
      oldDevice.add(['Ip4Connectivity']);
      await settle();

      expect(
        bloc.state.connectivityState,
        NetworkManagerConnectivityState.limited,
      );
    });
  });

  group('LoadWireless', () {
    blocTest<WirelessBloc, WirelessState>(
      'emits correct state when wireless is disabled',
      build: () {
        mockWirelessRepository = MockWirelessRepository();
        setupDefaultMocks(mockWirelessRepository);
        stubWirelessActiveDefaults(mockWirelessRepository);
        when(
          () => mockWirelessRepository.isWirelessEnabled(),
        ).thenReturn(false);
        return WirelessBloc(wirelessRepository: mockWirelessRepository);
      },
      act: (bloc) => bloc.add(const LoadWireless()),
      expect: () => [
        const WirelessState(
          isWirelessOn: false,
          isScanning: false,
          savedNetworks: [],
          availableNetworks: [],
          connectedNetworkName: null,
          connectingNetworkName: null,
        ),
      ],
    );

    blocTest<WirelessBloc, WirelessState>(
      'emits loaded networks when wireless is enabled',
      build: () {
        mockWirelessRepository = MockWirelessRepository();
        setupDefaultMocks(mockWirelessRepository);
        stubWirelessActiveDefaults(mockWirelessRepository);
        when(() => mockWirelessRepository.isWirelessEnabled()).thenReturn(true);
        when(
          () => mockWirelessRepository.getSavedNetworks(),
        ).thenAnswer((_) async => [testWifiNetwork]);
        when(
          () => mockWirelessRepository.getMyNetworks(
            savedNetworks: any(named: 'savedNetworks'),
          ),
        ).thenAnswer((_) async => [testConnectedWifiNetwork]);
        when(
          () => mockWirelessRepository.getWifiDeviceState(),
        ).thenReturn(NetworkManagerDeviceState.activated);
        when(
          () => mockWirelessRepository.getAvailableNetworks(
            requestScan: any(named: 'requestScan'),
            savedNetworks: any(named: 'savedNetworks'),
          ),
        ).thenAnswer((_) async => [testWifiNetwork]);
        return WirelessBloc(wirelessRepository: mockWirelessRepository);
      },
      act: (bloc) => bloc.add(const LoadWireless(requestScan: false)),
      expect: () => [
        WirelessState(
          isWirelessOn: true,
          savedNetworks: [testWifiNetwork],
          myNetworks: [testConnectedWifiNetwork],
          availableNetworks: [testWifiNetwork],
          connectedNetworkName: 'Test_WiFi_Connected',
        ),
      ],
    );
  });

  group('ToggleWirelessPower', () {
    test('notices Wi-Fi being turned on elsewhere after it was turned off '
        'here', () async {
      setupDefaultMocks(mockWirelessRepository);
      stubWirelessActiveDefaults(
        mockWirelessRepository,
        savedNetworks: [testWifiNetwork],
      );
      final clientEvents = StreamController<List<String>>.broadcast();
      addTearDown(clientEvents.close);
      when(
        () => mockWirelessRepository.getWifiEventsStream(),
      ).thenAnswer((_) => clientEvents.stream);
      when(() => mockWirelessRepository.setWifiEnabled(false)).thenAnswer((
        _,
      ) async {
        when(
          () => mockWirelessRepository.isWirelessEnabled(),
        ).thenReturn(false);
      });

      final bloc = WirelessBloc(wirelessRepository: mockWirelessRepository);
      addTearDown(bloc.close);
      bloc.add(InitWifi());
      await Future.delayed(const Duration(milliseconds: 50));

      bloc.add(const ToggleWirelessPower(false));
      await Future.delayed(const Duration(milliseconds: 50));
      expect(bloc.state.isWirelessOn, isFalse);

      // Quick settings turns it on.
      when(() => mockWirelessRepository.isWirelessEnabled()).thenReturn(true);
      clientEvents.add(['WirelessEnabled']);
      await Future.delayed(const Duration(milliseconds: 350));

      expect(bloc.state.isWirelessOn, isTrue);
      expect(bloc.state.savedNetworks, [testWifiNetwork]);
    });

    blocTest<WirelessBloc, WirelessState>(
      'disables wireless and clears networks when toggled off',
      build: () {
        mockWirelessRepository = MockWirelessRepository();
        setupDefaultMocks(mockWirelessRepository);
        stubWirelessActiveDefaults(mockWirelessRepository);
        when(
          () => mockWirelessRepository.setWifiEnabled(false),
        ).thenAnswer((_) async {});
        when(
          () => mockWirelessRepository.isWirelessEnabled(),
        ).thenReturn(false);
        return WirelessBloc(wirelessRepository: mockWirelessRepository);
      },
      act: (bloc) => bloc.add(const ToggleWirelessPower(false)),
      expect: () => [
        const WirelessState(
          isWirelessOn: false,
          isScanning: false,
          connectingNetworkName: null,
          connectedNetworkName: null,
          savedNetworks: [],
          availableNetworks: [],
        ),
      ],
      verify: (_) {
        verify(() => mockWirelessRepository.setWifiEnabled(false)).called(1);
      },
    );

    blocTest<WirelessBloc, WirelessState>(
      'enables wireless, starts scanning and loads networks when toggled on',
      build: () {
        mockWirelessRepository = MockWirelessRepository();
        setupDefaultMocks(mockWirelessRepository);
        stubWirelessActiveDefaults(mockWirelessRepository);
        when(
          () => mockWirelessRepository.setWifiEnabled(true),
        ).thenAnswer((_) async {});
        when(() => mockWirelessRepository.isWirelessEnabled()).thenReturn(true);
        when(
          () => mockWirelessRepository.getSavedNetworks(),
        ).thenAnswer((_) async => []);
        when(
          () => mockWirelessRepository.getMyNetworks(
            savedNetworks: any(named: 'savedNetworks'),
          ),
        ).thenAnswer((_) async => []);
        when(
          () => mockWirelessRepository.getWifiDeviceState(),
        ).thenReturn(NetworkManagerDeviceState.disconnected);
        when(
          () => mockWirelessRepository.getAvailableNetworks(
            requestScan: any(named: 'requestScan'),
            savedNetworks: any(named: 'savedNetworks'),
          ),
        ).thenAnswer((_) async => []);
        return WirelessBloc(wirelessRepository: mockWirelessRepository);
      },
      act: (bloc) => bloc.add(const ToggleWirelessPower(true)),
      expect: () => [
        const WirelessState(
          isWirelessOn: true,
          isScanning: true,
          connectingNetworkName: null,
          savedNetworks: [],
          myNetworks: [],
          availableNetworks: [],
        ),
      ],
      verify: (_) {
        verify(() => mockWirelessRepository.setWifiEnabled(true)).called(1);
      },
    );

    WirelessBloc buildFailing({required bool isEnabled}) {
      mockWirelessRepository = MockWirelessRepository();
      setupDefaultMocks(mockWirelessRepository);
      stubWirelessActiveDefaults(mockWirelessRepository);
      when(
        () => mockWirelessRepository.isWirelessEnabled(),
      ).thenReturn(isEnabled);
      when(
        () => mockWirelessRepository.setWifiEnabled(any()),
      ).thenAnswer((_) async => throw Exception('NetworkManager refused'));
      return WirelessBloc(wirelessRepository: mockWirelessRepository);
    }

    TypeMatcher<WirelessState> failedWhile({required bool isOn}) =>
        isA<WirelessState>()
            .having((s) => s.isWirelessOn, 'isWirelessOn', isOn)
            .having((s) => s.isScanning, 'isScanning', false)
            .having((s) => s.connectingNetworkName, 'connecting', isNull)
            .having(
              (s) => s.error?.type,
              'error type',
              WirelessErrorType.saveSettingsFailed,
            );

    blocTest<WirelessBloc, WirelessState>(
      'goes back to off and reports it when turning on fails',
      build: () => buildFailing(isEnabled: false),
      act: (bloc) => bloc.add(const ToggleWirelessPower(true)),
      expect: () => [
        const WirelessState(isWirelessOn: true, isScanning: true),
        failedWhile(isOn: false),
      ],
    );

    blocTest<WirelessBloc, WirelessState>(
      'stays on with its networks and reports it when turning off fails',
      build: () => buildFailing(isEnabled: true),
      seed: () => WirelessState(
        isWirelessOn: true,
        savedNetworks: [testWifiNetwork],
        connectingNetworkName: 'Test_WiFi',
      ),
      act: (bloc) => bloc.add(const ToggleWirelessPower(false)),
      expect: () => [
        failedWhile(
          isOn: true,
        ).having((s) => s.savedNetworks, 'savedNetworks', [testWifiNetwork]),
      ],
    );
  });

  group('ScanNetworks', () {
    blocTest<WirelessBloc, WirelessState>(
      'emits isScanning: false after delay if wireless is on',
      build: () {
        mockWirelessRepository = MockWirelessRepository();
        setupDefaultMocks(mockWirelessRepository);
        stubWirelessActiveDefaults(mockWirelessRepository);
        return WirelessBloc(wirelessRepository: mockWirelessRepository);
      },
      seed: () => const WirelessState(isWirelessOn: true, isScanning: true),
      act: (bloc) => bloc.add(const ScanNetworks()),
      wait: const Duration(milliseconds: 2100),
      expect: () => [
        const WirelessState(isWirelessOn: true, isScanning: false),
      ],
    );

    blocTest<WirelessBloc, WirelessState>(
      'clears isScanning without scanning while the device is connecting',
      build: () {
        setupDefaultMocks(mockWirelessRepository);
        stubWirelessActiveDefaults(mockWirelessRepository);
        when(
          () => mockWirelessRepository.getWifiDeviceState(),
        ).thenReturn(NetworkManagerDeviceState.config);
        return WirelessBloc(wirelessRepository: mockWirelessRepository);
      },
      seed: () => const WirelessState(isWirelessOn: true, isScanning: true),
      act: (bloc) => bloc.add(const ScanNetworks()),
      wait: const Duration(milliseconds: 50),
      expect: () => const [WirelessState(isWirelessOn: true)],
      verify: (_) {
        verifyNever(() => mockWirelessRepository.requestScan());
      },
    );
  });

  group('ConnectToNetworkEvent', () {
    blocTest<WirelessBloc, WirelessState>(
      'emits connecting state and calls repository connect',
      build: () {
        mockWirelessRepository = MockWirelessRepository();
        setupDefaultMocks(mockWirelessRepository);
        stubWirelessActiveDefaults(mockWirelessRepository);
        when(
          () => mockWirelessRepository.connectToNetwork(any()),
        ).thenAnswer((_) async => MockActiveConnection());
        return WirelessBloc(wirelessRepository: mockWirelessRepository);
      },
      act: (bloc) => bloc.add(const ConnectToNetworkEvent('Test_WiFi')),
      expect: () => [
        isA<WirelessState>().having(
          (s) => s.connectingNetworkName,
          'connectingNetworkName',
          'Test_WiFi',
        ),
      ],
      verify: (_) {
        verify(
          () => mockWirelessRepository.connectToNetwork('Test_WiFi'),
        ).called(1);
      },
    );

    blocTest<WirelessBloc, WirelessState>(
      'emits error when repository connect throws',
      build: () {
        mockWirelessRepository = MockWirelessRepository();
        setupDefaultMocks(mockWirelessRepository);
        stubWirelessActiveDefaults(mockWirelessRepository);
        when(
          () => mockWirelessRepository.connectToNetwork(any()),
        ).thenThrow(Exception('Failed connection'));
        return WirelessBloc(wirelessRepository: mockWirelessRepository);
      },
      seed: () => const WirelessState(isWirelessOn: true, savedNetworks: []),
      act: (bloc) => bloc.add(const ConnectToNetworkEvent('Test_WiFi')),
      expect: () => [
        const WirelessState(
          isWirelessOn: true,
          savedNetworks: [],
          connectingNetworkName: 'Test_WiFi',
        ),
        const WirelessState(
          isWirelessOn: true,
          savedNetworks: [],
          connectingNetworkName: null,
          error: WirelessFailure(
            type: WirelessErrorType.connectionFailed,
            message: 'Exception: Failed connection',
            data: {'networkName': 'Test_WiFi'},
          ),
        ),
      ],
    );

    blocTest<WirelessBloc, WirelessState>(
      'does not emit error and keeps connectingNetworkName when LoadWireless runs during intermediate connecting state',
      build: () {
        mockWirelessRepository = MockWirelessRepository();
        setupDefaultMocks(mockWirelessRepository);
        stubWirelessActiveDefaults(mockWirelessRepository);
        when(
          () => mockWirelessRepository.connectToNetwork(any()),
        ).thenAnswer((_) async => MockActiveConnection());
        when(
          () => mockWirelessRepository.getWifiDeviceState(),
        ).thenReturn(NetworkManagerDeviceState.config);
        return WirelessBloc(wirelessRepository: mockWirelessRepository);
      },
      act: (bloc) async {
        bloc.add(const ConnectToNetworkEvent('Test_WiFi'));
        await Future.delayed(Duration.zero);
        bloc.add(const LoadWireless(requestScan: false));
      },
      expect: () => [
        isA<WirelessState>().having(
          (s) => s.connectingNetworkName,
          'connectingNetworkName',
          'Test_WiFi',
        ),
      ],
    );
  });

  group('Connection attempt outcome', () {
    late StreamController<List<String>> deviceEvents;
    late ConnectionAttemptState attemptState;

    WirelessBloc buildBloc() {
      mockWirelessRepository = MockWirelessRepository();
      setupDefaultMocks(mockWirelessRepository);
      stubWirelessActiveDefaults(mockWirelessRepository);
      deviceEvents = StreamController<List<String>>.broadcast();
      attemptState = ConnectionAttemptState.inProgress;
      when(
        () => mockWirelessRepository.getDeviceEventsStream(),
      ).thenAnswer((_) => deviceEvents.stream);
      when(
        () => mockWirelessRepository.connectToNetwork(any()),
      ).thenAnswer((_) async => MockActiveConnection());
      when(
        () => mockWirelessRepository.connectionAttemptState(any()),
      ).thenAnswer((_) => attemptState);
      return WirelessBloc(wirelessRepository: mockWirelessRepository);
    }

    /// A device event, then the refresh it schedules.
    Future<void> deviceEvent() async {
      deviceEvents.add(['State']);
      await Future.delayed(const Duration(milliseconds: 400));
    }

    blocTest<WirelessBloc, WirelessState>(
      'no failure while the previous network is still connected',
      build: () {
        final bloc = buildBloc();
        const previous = WifiNetwork(name: 'Wi-Fi A', isConnected: true);
        when(
          () => mockWirelessRepository.getMyNetworks(
            savedNetworks: any(named: 'savedNetworks'),
          ),
        ).thenAnswer((_) async => [previous]);
        return bloc;
      },
      act: (bloc) async {
        bloc.add(const ConnectToNetworkEvent('Wi-Fi B'));
        await Future.delayed(Duration.zero);
        // The device still reports Wi-Fi A as activated.
        await deviceEvent();
      },
      tearDown: () => deviceEvents.close(),
      verify: (bloc) {
        expect(bloc.state.error, isNull);
        expect(bloc.state.connectingNetworkName, 'Wi-Fi B');
        expect(bloc.state.connectedNetworkName, 'Wi-Fi A');
      },
    );

    blocTest<WirelessBloc, WirelessState>(
      'clears connecting without an error when the attempt connects',
      build: buildBloc,
      act: (bloc) async {
        bloc.add(const ConnectToNetworkEvent('Wi-Fi B'));
        await Future.delayed(Duration.zero);
        attemptState = ConnectionAttemptState.connected;
        await deviceEvent();
      },
      tearDown: () => deviceEvents.close(),
      verify: (bloc) {
        expect(bloc.state.error, isNull);
        expect(bloc.state.connectingNetworkName, isNull);
      },
    );

    blocTest<WirelessBloc, WirelessState>(
      'reports a failure when the attempt fails',
      build: buildBloc,
      act: (bloc) async {
        bloc.add(const ConnectToNetworkEvent('Wi-Fi B'));
        await Future.delayed(Duration.zero);
        attemptState = ConnectionAttemptState.failed;
        await deviceEvent();
      },
      tearDown: () => deviceEvents.close(),
      verify: (bloc) {
        expect(bloc.state.connectingNetworkName, isNull);
        expect(bloc.state.error?.type, WirelessErrorType.connectionFailed);
        expect(bloc.state.error?.data, {'networkName': 'Wi-Fi B'});
      },
    );

    blocTest<WirelessBloc, WirelessState>(
      'no failure when the password dialog was cancelled',
      build: buildBloc,
      act: (bloc) async {
        bloc.add(const ConnectToNetworkEvent('Wi-Fi B'));
        await Future.delayed(Duration.zero);
        // The device fails for missing secrets, then moves on.
        when(
          () => mockWirelessRepository.getWifiDeviceFailureReason(),
        ).thenReturn(NetworkManagerDeviceStateReason.noSecrets);
        deviceEvents.add(['State']);
        await Future.delayed(Duration.zero);
        when(
          () => mockWirelessRepository.getWifiDeviceFailureReason(),
        ).thenReturn(null);
        attemptState = ConnectionAttemptState.failed;
        await deviceEvent();
      },
      tearDown: () => deviceEvents.close(),
      verify: (bloc) {
        expect(bloc.state.connectingNetworkName, isNull);
        expect(bloc.state.error, isNull);
      },
    );

    blocTest<WirelessBloc, WirelessState>(
      'reports a failure when nothing could be started',
      build: () {
        final bloc = buildBloc();
        when(
          () => mockWirelessRepository.connectToNetwork(any()),
        ).thenAnswer((_) async => null);
        return bloc;
      },
      act: (bloc) => bloc.add(const ConnectToNetworkEvent('Gone')),
      tearDown: () => deviceEvents.close(),
      verify: (bloc) {
        expect(bloc.state.connectingNetworkName, isNull);
        expect(bloc.state.error?.type, WirelessErrorType.connectionFailed);
      },
    );
  });

  group('AddNetworkEvent', () {
    blocTest<WirelessBloc, WirelessState>(
      'emits connecting state, calls addNetwork, and loads networks',
      build: () {
        mockWirelessRepository = MockWirelessRepository();
        setupDefaultMocks(mockWirelessRepository);
        stubWirelessActiveDefaults(
          mockWirelessRepository,
          savedNetworks: [testWifiNetwork],
        );
        return WirelessBloc(wirelessRepository: mockWirelessRepository);
      },
      act: (bloc) => bloc.add(
        const AddNetworkEvent('New_WiFi', WirelessSecurity.wpa2Personal),
      ),
      expect: () => [
        isA<WirelessState>().having(
          (s) => s.connectingNetworkName,
          'connectingNetworkName',
          'New_WiFi',
        ),
        isA<WirelessState>().having((s) => s.savedNetworks, 'savedNetworks', [
          testWifiNetwork,
        ]),
      ],
      verify: (_) {
        verify(
          () => mockWirelessRepository.addNetwork(
            'New_WiFi',
            WirelessSecurity.wpa2Personal,
          ),
        ).called(1);
      },
    );

    blocTest<WirelessBloc, WirelessState>(
      'emits error when repository addNetwork throws',
      build: () {
        mockWirelessRepository = MockWirelessRepository();
        setupDefaultMocks(mockWirelessRepository);
        stubWirelessActiveDefaults(mockWirelessRepository);
        when(
          () => mockWirelessRepository.addNetwork(any(), any()),
        ).thenThrow(Exception('Add failed'));
        return WirelessBloc(wirelessRepository: mockWirelessRepository);
      },
      seed: () => const WirelessState(isWirelessOn: true, savedNetworks: []),
      act: (bloc) => bloc.add(
        const AddNetworkEvent('New_WiFi', WirelessSecurity.wpa2Personal),
      ),
      expect: () => [
        const WirelessState(
          isWirelessOn: true,
          savedNetworks: [],
          connectingNetworkName: 'New_WiFi',
        ),
        const WirelessState(
          isWirelessOn: true,
          savedNetworks: [],
          connectingNetworkName: null,
          error: WirelessFailure(
            type: WirelessErrorType.addNetworkFailed,
            message: 'Exception: Add failed',
            data: {'networkName': 'New_WiFi'},
          ),
        ),
      ],
    );
  });

  group('LoadSavedPassword', () {
    blocTest<WirelessBloc, WirelessState>(
      'stores the password read for that network',
      build: () {
        mockWirelessRepository = MockWirelessRepository();
        setupDefaultMocks(mockWirelessRepository);
        when(
          () => mockWirelessRepository.getSavedPassword('Home'),
        ).thenAnswer((_) async => 'secret');
        return WirelessBloc(wirelessRepository: mockWirelessRepository);
      },
      act: (bloc) => bloc.add(const LoadSavedPassword('Home')),
      expect: () => [
        const WirelessState(
          savedPassword: (networkName: 'Home', password: 'secret'),
        ),
      ],
    );

    blocTest<WirelessBloc, WirelessState>(
      'stores null when nothing is stored',
      build: () {
        mockWirelessRepository = MockWirelessRepository();
        setupDefaultMocks(mockWirelessRepository);
        when(
          () => mockWirelessRepository.getSavedPassword('Open'),
        ).thenAnswer((_) async => null);
        return WirelessBloc(wirelessRepository: mockWirelessRepository);
      },
      act: (bloc) => bloc.add(const LoadSavedPassword('Open')),
      expect: () => [
        const WirelessState(
          savedPassword: (networkName: 'Open', password: null),
        ),
      ],
    );
  });

  group('ForgetNetworkEvent', () {
    blocTest<WirelessBloc, WirelessState>(
      'calls forgetNetwork and reloads networks',
      build: () {
        mockWirelessRepository = MockWirelessRepository();
        setupDefaultMocks(mockWirelessRepository);
        stubWirelessActiveDefaults(mockWirelessRepository);
        return WirelessBloc(wirelessRepository: mockWirelessRepository);
      },
      act: (bloc) => bloc.add(ForgetNetworkEvent(testWifiNetwork)),
      expect: () => [
        const WirelessState(
          isWirelessOn: true,
          savedNetworks: [],
          myNetworks: [],
          availableNetworks: [],
        ),
      ],
      verify: (_) {
        verify(
          () => mockWirelessRepository.forgetNetwork(testWifiNetwork),
        ).called(1);
      },
    );
  });

  group('UpdateNetworkSettingsEvent', () {
    blocTest<WirelessBloc, WirelessState>(
      'calls updateNetwork and reloads networks',
      build: () {
        mockWirelessRepository = MockWirelessRepository();
        setupDefaultMocks(mockWirelessRepository);
        stubWirelessActiveDefaults(
          mockWirelessRepository,
          savedNetworks: [testWifiNetwork],
        );
        return WirelessBloc(wirelessRepository: mockWirelessRepository);
      },
      seed: () => const WirelessState(isWirelessOn: true, savedNetworks: []),
      act: (bloc) => bloc.add(UpdateNetworkSettingsEvent(testWifiNetwork)),
      expect: () => [
        WirelessState(
          isWirelessOn: true,
          savedNetworks: [testWifiNetwork],
          myNetworks: [],
          availableNetworks: [],
        ),
      ],
      verify: (_) {
        verify(
          () => mockWirelessRepository.updateNetwork(testWifiNetwork),
        ).called(1);
        // Reading the lists again must not start a scan: the network may be
        // reconnecting.
        verify(
          () => mockWirelessRepository.getAvailableNetworks(
            requestScan: false,
            savedNetworks: any(named: 'savedNetworks'),
          ),
        ).called(1);
      },
    );
  });

  group('UpdateIPSettingsEvent', () {
    blocTest<WirelessBloc, WirelessState>(
      'calls updateIPSettings and reloads networks',
      build: () {
        mockWirelessRepository = MockWirelessRepository();
        setupDefaultMocks(mockWirelessRepository);
        stubWirelessActiveDefaults(
          mockWirelessRepository,
          savedNetworks: [testWifiNetwork],
        );
        return WirelessBloc(wirelessRepository: mockWirelessRepository);
      },
      seed: () => const WirelessState(isWirelessOn: true, savedNetworks: []),
      act: (bloc) => bloc.add(
        UpdateIPSettingsEvent(
          network: testWifiNetwork,
          ipConfigType: IPv4ConfigType.manual,
          ipAddress: '192.168.1.100',
          subnetMask: '255.255.255.0',
          router: '192.168.1.1',
        ),
      ),
      expect: () => [
        WirelessState(
          isWirelessOn: true,
          savedNetworks: [testWifiNetwork],
          myNetworks: [],
          availableNetworks: [],
        ),
      ],
      verify: (_) {
        verify(
          () => mockWirelessRepository.updateIPSettings(
            testWifiNetwork,
            IPv4ConfigType.manual,
            '192.168.1.100',
            '255.255.255.0',
            '192.168.1.1',
          ),
        ).called(1);
      },
    );
  });

  group('UpdateIPv6SettingsEvent', () {
    blocTest<WirelessBloc, WirelessState>(
      'calls updateIPv6Settings and reloads networks',
      build: () {
        mockWirelessRepository = MockWirelessRepository();
        setupDefaultMocks(mockWirelessRepository);
        stubWirelessActiveDefaults(
          mockWirelessRepository,
          savedNetworks: [testWifiNetwork],
        );
        return WirelessBloc(wirelessRepository: mockWirelessRepository);
      },
      seed: () => const WirelessState(isWirelessOn: true, savedNetworks: []),
      act: (bloc) => bloc.add(
        UpdateIPv6SettingsEvent(
          network: testWifiNetwork,
          ipv6ConfigType: IPv6ConfigType.manual,
          ipv6Address: '2001:db8::100',
          ipv6Prefix: 64,
          ipv6Gateway: '2001:db8::1',
        ),
      ),
      expect: () => [
        WirelessState(
          isWirelessOn: true,
          savedNetworks: [testWifiNetwork],
          myNetworks: [],
          availableNetworks: [],
        ),
      ],
      verify: (_) {
        verify(
          () => mockWirelessRepository.updateIPv6Settings(
            testWifiNetwork,
            IPv6ConfigType.manual,
            '2001:db8::100',
            64,
            '2001:db8::1',
          ),
        ).called(1);
      },
    );
  });

  group('UpdateDNSSettingsEvent', () {
    blocTest<WirelessBloc, WirelessState>(
      'calls updateDNSSettings and reloads networks',
      build: () {
        mockWirelessRepository = MockWirelessRepository();
        setupDefaultMocks(mockWirelessRepository);
        stubWirelessActiveDefaults(
          mockWirelessRepository,
          savedNetworks: [testWifiNetwork],
        );
        return WirelessBloc(wirelessRepository: mockWirelessRepository);
      },
      seed: () => const WirelessState(isWirelessOn: true, savedNetworks: []),
      act: (bloc) => bloc.add(
        UpdateDNSSettingsEvent(
          network: testWifiNetwork,
          dnsConfigType: DNSConfigType.manual,
          dnsServers: const ['8.8.8.8'],
          dnsSearchDomains: const ['local'],
        ),
      ),
      expect: () => [
        WirelessState(
          isWirelessOn: true,
          savedNetworks: [testWifiNetwork],
          myNetworks: [],
          availableNetworks: [],
        ),
      ],
      verify: (_) {
        verify(
          () => mockWirelessRepository.updateDNSSettings(
            testWifiNetwork,
            DNSConfigType.manual,
            const ['8.8.8.8'],
            const ['local'],
          ),
        ).called(1);
      },
    );
  });

  // A change that fails is reported with the network's name, so the screen
  // can tell the user; nothing is reported when it succeeds.
  group('failed changes are reported', () {
    final boom = Exception('NetworkManager refused');

    WirelessBloc buildBloc() {
      mockWirelessRepository = MockWirelessRepository();
      setupDefaultMocks(mockWirelessRepository);
      stubWirelessActiveDefaults(mockWirelessRepository);
      final repo = mockWirelessRepository;
      when(() => repo.updateNetwork(any())).thenThrow(boom);
      when(
        () => repo.updateIPSettings(
          any(),
          any(),
          any(that: anything),
          any(that: anything),
          any(that: anything),
        ),
      ).thenThrow(boom);
      when(
        () => repo.updateIPv6Settings(
          any(),
          any(),
          any(that: anything),
          any(that: anything),
          any(that: anything),
        ),
      ).thenThrow(boom);
      when(
        () => repo.updateDNSSettings(
          any(),
          any(),
          any(that: anything),
          any(that: anything),
        ),
      ).thenThrow(boom);
      when(() => repo.forgetNetwork(any())).thenThrow(boom);
      return WirelessBloc(wirelessRepository: repo);
    }

    Matcher failedWith(WirelessErrorType type) => isA<WirelessState>()
        .having((s) => s.error?.type, 'error type', type)
        .having((s) => s.error?.data, 'error data', {
          'networkName': 'Test_WiFi',
        });

    const seed = WirelessState(isWirelessOn: true);

    blocTest<WirelessBloc, WirelessState>(
      'UpdateNetworkSettingsEvent',
      build: buildBloc,
      seed: () => seed,
      act: (bloc) => bloc.add(UpdateNetworkSettingsEvent(testWifiNetwork)),
      expect: () => [failedWith(WirelessErrorType.saveSettingsFailed)],
    );

    blocTest<WirelessBloc, WirelessState>(
      'UpdateIPSettingsEvent',
      build: buildBloc,
      seed: () => seed,
      act: (bloc) => bloc.add(
        UpdateIPSettingsEvent(
          network: testWifiNetwork,
          ipConfigType: IPv4ConfigType.manual,
          ipAddress: '192.168.1.100',
          subnetMask: '255.255.255.0',
          router: '192.168.1.1',
        ),
      ),
      expect: () => [failedWith(WirelessErrorType.saveSettingsFailed)],
    );

    blocTest<WirelessBloc, WirelessState>(
      'UpdateIPv6SettingsEvent',
      build: buildBloc,
      seed: () => seed,
      act: (bloc) => bloc.add(
        UpdateIPv6SettingsEvent(
          network: testWifiNetwork,
          ipv6ConfigType: IPv6ConfigType.manual,
          ipv6Address: '2001:db8::100',
          ipv6Prefix: 64,
          ipv6Gateway: '2001:db8::1',
        ),
      ),
      expect: () => [failedWith(WirelessErrorType.saveSettingsFailed)],
    );

    blocTest<WirelessBloc, WirelessState>(
      'UpdateDNSSettingsEvent',
      build: buildBloc,
      seed: () => seed,
      act: (bloc) => bloc.add(
        UpdateDNSSettingsEvent(
          network: testWifiNetwork,
          dnsConfigType: DNSConfigType.manual,
          dnsServers: const ['8.8.8.8'],
          dnsSearchDomains: const ['local'],
        ),
      ),
      expect: () => [failedWith(WirelessErrorType.saveSettingsFailed)],
    );

    blocTest<WirelessBloc, WirelessState>(
      'ForgetNetworkEvent',
      build: buildBloc,
      seed: () => seed,
      act: (bloc) => bloc.add(ForgetNetworkEvent(testWifiNetwork)),
      expect: () => [failedWith(WirelessErrorType.forgetNetworkFailed)],
    );

    blocTest<WirelessBloc, WirelessState>(
      'the same failure twice is reported twice',
      build: buildBloc,
      seed: () => seed,
      act: (bloc) async {
        bloc.add(UpdateNetworkSettingsEvent(testWifiNetwork));
        await Future<void>.delayed(Duration.zero);
        bloc.add(UpdateNetworkSettingsEvent(testWifiNetwork));
      },
      expect: () => [
        failedWith(WirelessErrorType.saveSettingsFailed),
        isA<WirelessState>().having((s) => s.error, 'error', isNull),
        failedWith(WirelessErrorType.saveSettingsFailed),
      ],
    );
  });

  group('Network Change Logging', () {
    blocTest<WirelessBloc, WirelessState>(
      'logs when network appears and when network goes away',
      build: () {
        mockWirelessRepository = MockWirelessRepository();
        setupDefaultMocks(mockWirelessRepository);
        when(() => mockWirelessRepository.isWirelessEnabled()).thenReturn(true);
        when(
          () => mockWirelessRepository.getSavedNetworks(),
        ).thenAnswer((_) async => []);
        when(
          () => mockWirelessRepository.getMyNetworks(
            savedNetworks: any(named: 'savedNetworks'),
          ),
        ).thenAnswer((_) async => []);
        when(
          () => mockWirelessRepository.getWifiDeviceState(),
        ).thenReturn(NetworkManagerDeviceState.activated);
        when(
          () => mockWirelessRepository.getAvailableNetworks(
            requestScan: any(named: 'requestScan'),
            savedNetworks: any(named: 'savedNetworks'),
          ),
        ).thenAnswer(
          (_) async => [
            const WifiNetwork(name: 'New_Network_1', isConnected: false),
          ],
        );
        return WirelessBloc(wirelessRepository: mockWirelessRepository);
      },
      seed: () => const WirelessState(
        isWirelessOn: true,
        availableNetworks: [
          WifiNetwork(name: 'Old_Network_Gone', isConnected: false),
        ],
      ),
      act: (bloc) => bloc.add(const LoadWireless(requestScan: false)),
      expect: () => [
        const WirelessState(
          isWirelessOn: true,
          savedNetworks: [],
          myNetworks: [],
          availableNetworks: [
            WifiNetwork(name: 'New_Network_1', isConnected: false),
          ],
        ),
      ],
    );
  });

  group('Saved Network Switching Flow', () {
    test('hasNoInternet is false when connectingNetworkName is set', () {
      const state = WirelessState(
        connectedNetworkName: 'Wi-Fi A',
        connectingNetworkName: 'Wi-Fi B',
        connectivityState: NetworkManagerConnectivityState.none,
      );
      expect(state.hasNoInternet, isFalse);
    });

    blocTest<WirelessBloc, WirelessState>(
      'suppresses offline message and stays in transition state during network switch until connected',
      build: () {
        mockWirelessRepository = MockWirelessRepository();
        setupDefaultMocks(mockWirelessRepository);
        stubWirelessActiveDefaults(mockWirelessRepository);
        when(
          () => mockWirelessRepository.connectToNetwork(any()),
        ).thenAnswer((_) async => MockActiveConnection());
        return WirelessBloc(wirelessRepository: mockWirelessRepository);
      },
      seed: () => const WirelessState(
        isWirelessOn: true,
        connectedNetworkName: 'Wi-Fi A',
        connectivityState: NetworkManagerConnectivityState.full,
      ),
      act: (bloc) {
        bloc.add(const ConnectToNetworkEvent('Wi-Fi B'));
      },
      expect: () => [
        // Connecting, then the reload that follows the request.
        for (var i = 0; i < 2; i++)
          isA<WirelessState>()
              .having(
                (s) => s.connectingNetworkName,
                'connectingNetworkName',
                'Wi-Fi B',
              )
              .having((s) => s.hasNoInternet, 'hasNoInternet', false),
      ],
    );

    blocTest<WirelessBloc, WirelessState>(
      'ignores intermediate disconnected device state while connection is in progress',
      build: () {
        mockWirelessRepository = MockWirelessRepository();
        setupDefaultMocks(mockWirelessRepository);
        stubWirelessActiveDefaults(mockWirelessRepository);
        when(
          () => mockWirelessRepository.connectToNetwork(any()),
        ).thenAnswer((_) async => MockActiveConnection());
        when(
          () => mockWirelessRepository.getWifiDeviceState(),
        ).thenReturn(NetworkManagerDeviceState.disconnected);
        return WirelessBloc(wirelessRepository: mockWirelessRepository);
      },
      seed: () => const WirelessState(
        isWirelessOn: true,
        connectedNetworkName: 'Wi-Fi A',
        connectingNetworkName: 'Wi-Fi B',
      ),
      act: (bloc) {
        bloc.add(
          const ConnectivityStateChangedEvent(
            NetworkManagerConnectivityState.none,
          ),
        );
      },
      expect: () => [
        isA<WirelessState>()
            .having(
              (s) => s.connectivityState,
              'connectivityState',
              NetworkManagerConnectivityState.none,
            )
            .having(
              (s) => s.connectingNetworkName,
              'connectingNetworkName',
              'Wi-Fi B',
            )
            .having((s) => s.hasNoInternet, 'hasNoInternet', false),
      ],
    );
  });

  group('WirelessState.findNetwork', () {
    test('prefers the saved profile', () {
      final saved = testWifiNetwork.copyWith(autoJoin: false);
      final state = WirelessState(
        savedNetworks: [saved],
        availableNetworks: [testWifiNetwork],
      );
      expect(state.findNetwork(testWifiNetwork.name), saved);
    });

    test('falls back to a scanned access point', () {
      final state = WirelessState(availableNetworks: [testWifiNetwork]);
      expect(state.findNetwork(testWifiNetwork.name), testWifiNetwork);
    });

    test('returns a placeholder for unknown networks', () {
      const state = WirelessState();
      expect(state.findNetwork('Ghost'), const WifiNetwork(name: 'Ghost'));
    });
  });

  group('Periodic scanning', () {
    blocTest<WirelessBloc, WirelessState>(
      'InitWifi does not request a scan when no screen asked for scanning',
      build: () {
        setupDefaultMocks(mockWirelessRepository);
        stubWirelessActiveDefaults(mockWirelessRepository);
        when(() => mockWirelessRepository.isWirelessEnabled()).thenReturn(true);
        return WirelessBloc(wirelessRepository: mockWirelessRepository);
      },
      act: (bloc) => bloc.add(InitWifi()),
      wait: const Duration(milliseconds: 50),
      verify: (_) {
        verifyNever(() => mockWirelessRepository.requestScan());
        verifyNever(
          () => mockWirelessRepository.getAvailableNetworks(
            requestScan: true,
            savedNetworks: any(named: 'savedNetworks'),
          ),
        );
      },
    );

    blocTest<WirelessBloc, WirelessState>(
      'StartPeriodicScan scans immediately, once per first subscriber',
      build: () {
        setupDefaultMocks(mockWirelessRepository);
        stubWirelessActiveDefaults(mockWirelessRepository);
        when(() => mockWirelessRepository.isWirelessEnabled()).thenReturn(true);
        return WirelessBloc(wirelessRepository: mockWirelessRepository);
      },
      seed: () => const WirelessState(isWirelessOn: true),
      act: (bloc) => bloc
        ..add(const StartPeriodicScan())
        // A second visible screen must not trigger another immediate scan.
        ..add(const StartPeriodicScan()),
      wait: const Duration(milliseconds: 2100),
      expect: () => const [
        WirelessState(isWirelessOn: true, isScanning: true),
        WirelessState(isWirelessOn: true, isScanning: false),
      ],
      verify: (_) {
        verify(() => mockWirelessRepository.requestScan()).called(1);
      },
    );

    blocTest<WirelessBloc, WirelessState>(
      'StartPeriodicScan does not scan while the device is connecting',
      build: () {
        setupDefaultMocks(mockWirelessRepository);
        stubWirelessActiveDefaults(mockWirelessRepository);
        // E.g. NetworkManager is joining a saved network by itself.
        when(
          () => mockWirelessRepository.getWifiDeviceState(),
        ).thenReturn(NetworkManagerDeviceState.config);
        return WirelessBloc(wirelessRepository: mockWirelessRepository);
      },
      seed: () => const WirelessState(isWirelessOn: true),
      act: (bloc) => bloc.add(const StartPeriodicScan()),
      wait: const Duration(milliseconds: 50),
      expect: () => const <WirelessState>[],
      verify: (_) {
        verifyNever(() => mockWirelessRepository.requestScan());
      },
    );

    blocTest<WirelessBloc, WirelessState>(
      'unbalanced StopPeriodicScan is ignored',
      build: () {
        setupDefaultMocks(mockWirelessRepository);
        return WirelessBloc(wirelessRepository: mockWirelessRepository);
      },
      act: (bloc) => bloc.add(const StopPeriodicScan()),
      expect: () => const <WirelessState>[],
      verify: (_) {
        verifyNever(() => mockWirelessRepository.requestScan());
      },
    );
  });

  group('Lifecycle & Stream Subscription Safety', () {
    test('close() cancels timers and stream subscriptions safely', () async {
      setupDefaultMocks(mockWirelessRepository);
      final bloc = WirelessBloc(wirelessRepository: mockWirelessRepository);
      bloc.add(InitWifi());
      await Future.delayed(const Duration(milliseconds: 50));
      await expectLater(bloc.close(), completes);
    });

    test(
      'multiple InitWifi calls safely re-subscribe without throwing',
      () async {
        setupDefaultMocks(mockWirelessRepository);
        final bloc = WirelessBloc(wirelessRepository: mockWirelessRepository);
        bloc.add(InitWifi());
        await Future.delayed(const Duration(milliseconds: 50));
        bloc.add(InitWifi());
        await Future.delayed(const Duration(milliseconds: 50));
        await bloc.close();
        verify(() => mockWirelessRepository.init()).called(2);
      },
    );
  });
}

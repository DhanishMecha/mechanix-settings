import 'dart:async';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:fake_async/fake_async.dart';
import 'package:mechanix_settings/features/bluetooth/blocs/bluetooth_bloc.dart';
import 'package:mechanix_settings/features/bluetooth/data/repositories/bluetooth_repository.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/bluetooth_device.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/bluetooth_exceptions.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/enums.dart';

class MockBluetoothRepository extends Mock implements BluetoothRepository {}

void main() {
  late BluetoothBloc bluetoothBloc;
  late MockBluetoothRepository mockRepository;

  final testDevice = const BluetoothDevice(
    name: 'Test Device',
    type: BluetoothDeviceType.mobile,
    macAddress: '11:22:33:44:55:66',
    isSaved: false,
    isConnected: false,
  );

  final testSavedDevice = const BluetoothDevice(
    name: 'Saved Device',
    type: BluetoothDeviceType.headphones,
    macAddress: 'AA:BB:CC:DD:EE:FF',
    isSaved: true,
    isConnected: false,
  );

  setUpAll(() {
    registerFallbackValue(testDevice);
  });

  setUp(() {
    mockRepository = MockBluetoothRepository();

    // Default mocks to prevent crashes on init
    when(() => mockRepository.init()).thenAnswer((_) async {});
    when(
      () => mockRepository.powerStream,
    ).thenAnswer((_) => const Stream<bool>.empty());
    when(
      () => mockRepository.scanningStream,
    ).thenAnswer((_) => const Stream<bool>.empty());
    when(
      () => mockRepository.discoverableStream,
    ).thenAnswer((_) => const Stream<bool>.empty());
    when(
      () => mockRepository.devicesStream,
    ).thenAnswer((_) => const Stream<List<BluetoothDevice>>.empty());
    when(
      () => mockRepository.localNameStream,
    ).thenAnswer((_) => const Stream<String>.empty());
    when(() => mockRepository.close()).thenAnswer((_) async {});

    bluetoothBloc = BluetoothBloc(mockRepository);
  });

  tearDown(() {
    bluetoothBloc.close();
  });

  group('BluetoothBloc Initial State', () {
    test('initial state is correct', () {
      expect(bluetoothBloc.state, const BluetoothState(isLoading: true));
    });
  });

  group('LoadBluetooth', () {
    blocTest<BluetoothBloc, BluetoothState>(
      'initializes repository, listens to streams, and sets state (bluetooth off)',
      build: () {
        when(
          () => mockRepository.isBluetoothEnabled(),
        ).thenAnswer((_) async => false);
        when(
          () => mockRepository.getLocalDeviceName(),
        ).thenAnswer((_) async => 'comet');
        return bluetoothBloc;
      },
      act: (bloc) => bloc.add(const LoadBluetooth()),
      expect: () => [
        const BluetoothState(
          isBluetoothOn: false,
          localDeviceName: 'comet',
          isDiscoverable: false,
        ),
      ],
      verify: (_) {
        verify(() => mockRepository.init()).called(1);
        verify(() => mockRepository.powerStream).called(1);
        verify(() => mockRepository.scanningStream).called(1);
        verify(() => mockRepository.discoverableStream).called(1);
        verify(() => mockRepository.devicesStream).called(1);
        verify(() => mockRepository.localNameStream).called(1);
      },
    );

    blocTest<BluetoothBloc, BluetoothState>(
      'shows the devices the repository reports while it initializes',
      build: () {
        // Broadcast, like the repository: events with no listener are lost.
        final devices = StreamController<List<BluetoothDevice>>.broadcast();
        when(
          () => mockRepository.devicesStream,
        ).thenAnswer((_) => devices.stream);
        when(() => mockRepository.init()).thenAnswer((_) async {
          devices.add([testDevice, testSavedDevice]);
        });
        when(
          () => mockRepository.isBluetoothEnabled(),
        ).thenAnswer((_) async => false);
        when(
          () => mockRepository.getLocalDeviceName(),
        ).thenAnswer((_) async => 'comet');
        return bluetoothBloc;
      },
      act: (bloc) => bloc.add(const LoadBluetooth()),
      wait: Duration.zero,
      expect: () => contains(
        isA<BluetoothState>().having(
          (state) => state.discoveredDevices,
          'discoveredDevices',
          [testDevice],
        ),
      ),
    );

    blocTest<BluetoothBloc, BluetoothState>(
      'shows the local name the repository reports later',
      build: () {
        final names = StreamController<String>();
        when(
          () => mockRepository.localNameStream,
        ).thenAnswer((_) => names.stream);
        when(
          () => mockRepository.isBluetoothEnabled(),
        ).thenAnswer((_) async => false);
        // No adapter yet when the app starts.
        when(
          () => mockRepository.getLocalDeviceName(),
        ).thenAnswer((_) async => '');
        when(() => mockRepository.init()).thenAnswer((_) async {
          scheduleMicrotask(() => names.add('cometd'));
        });
        return bluetoothBloc;
      },
      act: (bloc) => bloc.add(const LoadBluetooth()),
      wait: Duration.zero,
      // The name arrives while the page is still loading.
      expect: () => contains(
        const BluetoothState(isLoading: true, localDeviceName: 'cometd'),
      ),
    );

    test('starts discovery once loaded if the page opened first', () {
      fakeAsync((async) {
        when(
          () => mockRepository.isBluetoothEnabled(),
        ).thenAnswer((_) async => true);
        when(
          () => mockRepository.isDiscoverable(),
        ).thenAnswer((_) async => false);
        when(
          () => mockRepository.getLocalDeviceName(),
        ).thenAnswer((_) async => 'comet');
        when(
          () => mockRepository.getPairedDevices(),
        ).thenAnswer((_) async => []);
        when(() => mockRepository.startDiscovery()).thenAnswer((_) async {});

        final localBloc = BluetoothBloc(mockRepository);

        // The page asks before loading has found Bluetooth on.
        localBloc
          ..add(const ScanBluetoothDevices())
          ..add(const LoadBluetooth());
        async.elapse(const Duration(seconds: 20));

        localBloc.close();

        verify(() => mockRepository.startDiscovery()).called(1);
      });
    });

    test('initializes without starting discovery if bluetooth is on', () {
      fakeAsync((async) {
        when(
          () => mockRepository.isBluetoothEnabled(),
        ).thenAnswer((_) async => true);
        when(
          () => mockRepository.isDiscoverable(),
        ).thenAnswer((_) async => true);
        when(
          () => mockRepository.getLocalDeviceName(),
        ).thenAnswer((_) async => 'comet');
        when(
          () => mockRepository.getPairedDevices(),
        ).thenAnswer((_) async => [testSavedDevice]);

        final localBloc = BluetoothBloc(mockRepository);
        final states = <BluetoothState>[];
        final sub = localBloc.stream.listen(states.add);

        localBloc.add(const LoadBluetooth());
        async.elapse(const Duration(seconds: 20));

        sub.cancel();
        localBloc.close();

        // Verifying that initial state update is emitted first
        expect(
          states,
          contains(
            isA<BluetoothState>()
                .having((s) => s.isBluetoothOn, 'isBluetoothOn', true)
                .having((s) => s.localDeviceName, 'localDeviceName', 'comet')
                .having((s) => s.isDiscoverable, 'isDiscoverable', true),
          ),
        );

        // Discovery is left to the Bluetooth page.
        verifyNever(() => mockRepository.startDiscovery());
      });
    });
  });

  group('ToggleBluetoothPower', () {
    blocTest<BluetoothBloc, BluetoothState>(
      'calls togglePower on repository',
      seed: () => const BluetoothState(),
      build: () {
        when(
          () => mockRepository.togglePower(true),
        ).thenAnswer((_) async => true);
        when(() => mockRepository.startDiscovery()).thenAnswer((_) async => {});
        when(
          () => mockRepository.getPairedDevices(),
        ).thenAnswer((_) async => []);
        return bluetoothBloc;
      },
      act: (bloc) => bloc.add(const ToggleBluetoothPower(true)),
      verify: (_) {
        verify(() => mockRepository.togglePower(true)).called(1);
      },
    );

    blocTest<BluetoothBloc, BluetoothState>(
      'moves the switch at once, before BlueZ confirms',
      seed: () => const BluetoothState(),
      build: () {
        when(
          () => mockRepository.togglePower(true),
        ).thenAnswer((_) async => true);
        return bluetoothBloc;
      },
      act: (bloc) => bloc.add(const ToggleBluetoothPower(true)),
      expect: () => [const BluetoothState(isBluetoothOn: true)],
    );

    blocTest<BluetoothBloc, BluetoothState>(
      'makes the device discoverable once Bluetooth turns on',
      seed: () => const BluetoothState(),
      build: () {
        when(
          () => mockRepository.togglePower(true),
        ).thenAnswer((_) async => true);
        when(
          () => mockRepository.setDiscoverable(true),
        ).thenAnswer((_) async {});
        return bluetoothBloc;
      },
      act: (bloc) => bloc.add(const ToggleBluetoothPower(true)),
      verify: (_) {
        verify(() => mockRepository.setDiscoverable(true)).called(1);
      },
    );

    blocTest<BluetoothBloc, BluetoothState>(
      'leaves discoverable alone when turning Bluetooth off',
      build: () {
        when(
          () => mockRepository.togglePower(false),
        ).thenAnswer((_) async => true);
        return bluetoothBloc;
      },
      seed: () => const BluetoothState(isBluetoothOn: true),
      act: (bloc) => bloc.add(const ToggleBluetoothPower(false)),
      verify: (_) {
        verifyNever(() => mockRepository.setDiscoverable(any()));
      },
    );

    blocTest<BluetoothBloc, BluetoothState>(
      'leaves discoverable alone when Bluetooth fails to turn on',
      seed: () => const BluetoothState(),
      build: () {
        when(
          () => mockRepository.togglePower(true),
        ).thenAnswer((_) async => false);
        return bluetoothBloc;
      },
      act: (bloc) => bloc.add(const ToggleBluetoothPower(true)),
      verify: (_) {
        verifyNever(() => mockRepository.setDiscoverable(any()));
      },
    );

    blocTest<BluetoothBloc, BluetoothState>(
      'keeps Bluetooth on when making it discoverable fails',
      seed: () => const BluetoothState(),
      build: () {
        when(
          () => mockRepository.togglePower(true),
        ).thenAnswer((_) async => true);
        when(
          () => mockRepository.setDiscoverable(true),
        ).thenThrow(Exception('D-Bus error'));
        return bluetoothBloc;
      },
      act: (bloc) => bloc.add(const ToggleBluetoothPower(true)),
      expect: () => [const BluetoothState(isBluetoothOn: true)],
    );

    blocTest<BluetoothBloc, BluetoothState>(
      'moves the switch back when BlueZ does not confirm in time',
      seed: () => const BluetoothState(),
      build: () {
        when(
          () => mockRepository.togglePower(true),
        ).thenAnswer((_) async => false);
        return bluetoothBloc;
      },
      act: (bloc) => bloc.add(const ToggleBluetoothPower(true)),
      expect: () => [
        const BluetoothState(isBluetoothOn: true),
        isA<BluetoothState>()
            .having((s) => s.isBluetoothOn, 'isBluetoothOn', false)
            .having(
              (s) => s.error?.type,
              'error.type',
              BluetoothErrorType.powerToggleFailed,
            ),
      ],
    );
  });

  group('ToggleBluetoothDiscoverable', () {
    blocTest<BluetoothBloc, BluetoothState>(
      'calls setDiscoverable on repository',
      seed: () => const BluetoothState(),
      build: () {
        when(
          () => mockRepository.setDiscoverable(true),
        ).thenAnswer((_) async => {});
        return bluetoothBloc;
      },
      act: (bloc) => bloc.add(const ToggleBluetoothDiscoverable(true)),
      verify: (_) {
        verify(() => mockRepository.setDiscoverable(true)).called(1);
      },
    );

    blocTest<BluetoothBloc, BluetoothState>(
      'moves the switch at once, before BlueZ confirms',
      seed: () => const BluetoothState(),
      build: () {
        when(
          () => mockRepository.setDiscoverable(true),
        ).thenAnswer((_) async {});
        return bluetoothBloc;
      },
      act: (bloc) => bloc.add(const ToggleBluetoothDiscoverable(true)),
      expect: () => [const BluetoothState(isDiscoverable: true)],
    );
  });

  group('ScanBluetoothDevices', () {
    blocTest<BluetoothBloc, BluetoothState>(
      'starts discovery if Bluetooth is on',
      seed: () => const BluetoothState(isBluetoothOn: true),
      build: () {
        when(() => mockRepository.startDiscovery()).thenAnswer((_) async => {});
        when(
          () => mockRepository.getPairedDevices(),
        ).thenAnswer((_) async => []);
        return bluetoothBloc;
      },
      act: (bloc) => bloc.add(const ScanBluetoothDevices()),
      verify: (_) {
        verify(() => mockRepository.startDiscovery()).called(1);
      },
    );

    blocTest<BluetoothBloc, BluetoothState>(
      'does nothing if Bluetooth is off',
      seed: () => const BluetoothState(isBluetoothOn: false),
      build: () => bluetoothBloc,
      act: (bloc) => bloc.add(const ScanBluetoothDevices()),
      verify: (_) {
        verifyNever(() => mockRepository.startDiscovery());
      },
    );

    final started = Completer<void>();

    blocTest<BluetoothBloc, BluetoothState>(
      'stops the scan if the page closed while it was starting',
      seed: () => const BluetoothState(isBluetoothOn: true),
      build: () {
        when(
          () => mockRepository.startDiscovery(),
        ).thenAnswer((_) => started.future);
        when(() => mockRepository.stopDiscovery()).thenAnswer((_) async {});
        return bluetoothBloc;
      },
      act: (bloc) async {
        // The page opens and closes before BlueZ has started discovery.
        bloc.add(const ScanBluetoothDevices());
        await Future<void>.delayed(Duration.zero);
        bloc.add(const StopBluetoothDiscovery());
        await Future<void>.delayed(Duration.zero);

        started.complete();
      },
      verify: (_) {
        // Once by the page, once more after the late start.
        verify(() => mockRepository.stopDiscovery()).called(2);
      },
    );
  });

  group('ConnectToDeviceEvent', () {
    blocTest<BluetoothBloc, BluetoothState>(
      'emits connecting state and pairs when device is not saved',
      seed: () => const BluetoothState(),
      build: () {
        when(() => mockRepository.pairDevice(any())).thenAnswer((_) async {});
        when(
          () => mockRepository.connectToDevice(any()),
        ).thenAnswer((_) async {});
        return bluetoothBloc;
      },
      act: (bloc) => bloc.add(ConnectToDeviceEvent(testDevice)),
      wait: const Duration(milliseconds: 50),
      expect: () => [
        BluetoothState(connectingDevices: {testDevice.macAddress}),
      ],
      verify: (_) {
        verify(
          () => mockRepository.pairDevice(testDevice.macAddress),
        ).called(1);
        verify(
          () => mockRepository.connectToDevice(testDevice.macAddress),
        ).called(1);
      },
    );

    blocTest<BluetoothBloc, BluetoothState>(
      'emits connecting state and connects directly when device is saved',
      seed: () => const BluetoothState(),
      build: () {
        when(
          () => mockRepository.connectToDevice(any()),
        ).thenAnswer((_) async {});
        return bluetoothBloc;
      },
      act: (bloc) => bloc.add(ConnectToDeviceEvent(testSavedDevice)),
      wait: const Duration(milliseconds: 50),
      expect: () => [
        BluetoothState(connectingDevices: {testSavedDevice.macAddress}),
      ],
      verify: (_) {
        verifyNever(() => mockRepository.pairDevice(any()));
        verify(
          () => mockRepository.connectToDevice(testSavedDevice.macAddress),
        ).called(1);
      },
    );

    blocTest<BluetoothBloc, BluetoothState>(
      'emits error failure when pairing fails',
      seed: () => const BluetoothState(),
      build: () {
        when(
          () => mockRepository.pairDevice(any()),
        ).thenThrow(Exception('Pair fail'));
        return bluetoothBloc;
      },
      act: (bloc) => bloc.add(ConnectToDeviceEvent(testDevice)),
      expect: () => [
        BluetoothState(connectingDevices: {testDevice.macAddress}),
        isA<BluetoothState>()
            .having((s) => s.connectingDevices, 'connectingDevices', isEmpty)
            .having(
              (s) => s.error?.type,
              'error.type',
              BluetoothErrorType.pairingFailed,
            ),
      ],
    );

    blocTest<BluetoothBloc, BluetoothState>(
      'emits connectionFailed when connecting fails',
      seed: () => const BluetoothState(),
      build: () {
        when(
          () => mockRepository.connectToDevice(any()),
        ).thenThrow(Exception('Connect failed'));
        return bluetoothBloc;
      },
      act: (bloc) => bloc.add(ConnectToDeviceEvent(testSavedDevice)),
      expect: () => [
        BluetoothState(connectingDevices: {testSavedDevice.macAddress}),
        isA<BluetoothState>()
            .having((s) => s.connectingDevices, 'connectingDevices', isEmpty)
            .having(
              (s) => s.error?.type,
              'error.type',
              BluetoothErrorType.connectionFailed,
            ),
      ],
    );

    blocTest<BluetoothBloc, BluetoothState>(
      'emits pairingLost when the other device forgot the pairing',
      seed: () => const BluetoothState(),
      build: () {
        when(
          () => mockRepository.connectToDevice(any()),
        ).thenThrow(const BluetoothKeyMissingException());
        return bluetoothBloc;
      },
      act: (bloc) => bloc.add(ConnectToDeviceEvent(testSavedDevice)),
      expect: () => [
        BluetoothState(connectingDevices: {testSavedDevice.macAddress}),
        BluetoothState(
          error: BluetoothFailure(
            type: BluetoothErrorType.pairingLost,
            data: {
              'deviceName': testSavedDevice.name,
              'macAddress': testSavedDevice.macAddress,
            },
          ),
        ),
      ],
    );
  });

  group('DisconnectFromDeviceEvent', () {
    blocTest<BluetoothBloc, BluetoothState>(
      'calls disconnectFromDevice on repository',
      seed: () => const BluetoothState(),
      build: () {
        when(
          () => mockRepository.disconnectFromDevice(any()),
        ).thenAnswer((_) async {});
        return bluetoothBloc;
      },
      act: (bloc) => bloc.add(DisconnectFromDeviceEvent(testSavedDevice)),
      verify: (_) {
        verify(
          () => mockRepository.disconnectFromDevice(testSavedDevice.macAddress),
        ).called(1);
      },
    );
  });

  group('ForgetDeviceEvent', () {
    blocTest<BluetoothBloc, BluetoothState>(
      'calls forgetDevice on repository',
      seed: () => const BluetoothState(),
      build: () {
        when(() => mockRepository.forgetDevice(any())).thenAnswer((_) async {});
        return bluetoothBloc;
      },
      act: (bloc) => bloc.add(ForgetDeviceEvent(testSavedDevice)),
      verify: (_) {
        verify(
          () => mockRepository.forgetDevice(testSavedDevice.macAddress),
        ).called(1);
      },
    );
  });

  group('RenameLocalDeviceEvent', () {
    blocTest<BluetoothBloc, BluetoothState>(
      'updates name on repository and emits new state name',
      seed: () => const BluetoothState(),
      build: () {
        when(
          () => mockRepository.updateLocalDeviceName(any()),
        ).thenAnswer((_) async {});
        return bluetoothBloc;
      },
      act: (bloc) => bloc.add(const RenameLocalDeviceEvent('NewName')),
      expect: () => [const BluetoothState(localDeviceName: 'NewName')],
      verify: (_) {
        verify(() => mockRepository.updateLocalDeviceName('NewName')).called(1);
      },
    );
  });

  group('Internal changed events', () {
    blocTest<BluetoothBloc, BluetoothState>(
      'BluetoothPowerChanged emits power state and clears lists if turned off',
      seed: () => BluetoothState(
        isBluetoothOn: true,
        pairedDevices: [testSavedDevice],
        discoveredDevices: [testDevice],
      ),
      build: () => bluetoothBloc,
      act: (bloc) => bloc.add(const BluetoothPowerChanged(false)),
      expect: () => [
        BluetoothState(
          isBluetoothOn: false,
          pairedDevices: [testSavedDevice],
          discoveredDevices: [testDevice],
        ),
        const BluetoothState(
          isBluetoothOn: false,
          pairedDevices: [],
          discoveredDevices: [],
        ),
      ],
    );

    blocTest<BluetoothBloc, BluetoothState>(
      'BluetoothPowerChanged on power-on with the page open starts discovery '
      'and leaves the device list to the repository stream',
      seed: () => const BluetoothState(),
      build: () {
        when(
          () => mockRepository.getPairedDevices(),
        ).thenAnswer((_) async => [testSavedDevice]);
        when(() => mockRepository.startDiscovery()).thenAnswer((_) async {});
        return bluetoothBloc;
      },
      // Bluetooth is off, so opening the page only records that it is open.
      act: (bloc) => bloc
        ..add(const ScanBluetoothDevices())
        ..add(const BluetoothPowerChanged(true)),
      expect: () => [const BluetoothState(isBluetoothOn: true)],
      verify: (_) {
        verify(() => mockRepository.startDiscovery()).called(1);
        verifyNever(() => mockRepository.getPairedDevices());
      },
    );

    blocTest<BluetoothBloc, BluetoothState>(
      'BluetoothPowerChanged on power-on does not scan with the page closed',
      seed: () => const BluetoothState(),
      build: () => bluetoothBloc,
      act: (bloc) => bloc.add(const BluetoothPowerChanged(true)),
      expect: () => [const BluetoothState(isBluetoothOn: true)],
      verify: (_) {
        verifyNever(() => mockRepository.startDiscovery());
      },
    );

    blocTest<BluetoothBloc, BluetoothState>(
      'BluetoothPowerChanged on power-on does not scan after the page closed',
      seed: () => const BluetoothState(),
      build: () {
        when(() => mockRepository.stopDiscovery()).thenAnswer((_) async {});
        return bluetoothBloc;
      },
      act: (bloc) => bloc
        ..add(const ScanBluetoothDevices())
        ..add(const StopBluetoothDiscovery())
        ..add(const BluetoothPowerChanged(true)),
      expect: () => [const BluetoothState(isBluetoothOn: true)],
      verify: (_) {
        verifyNever(() => mockRepository.startDiscovery());
      },
    );

    blocTest<BluetoothBloc, BluetoothState>(
      'BluetoothDiscoverableChanged updates isDiscoverable',
      seed: () => const BluetoothState(),
      build: () => bluetoothBloc,
      act: (bloc) => bloc.add(const BluetoothDiscoverableChanged(true)),
      expect: () => [const BluetoothState(isDiscoverable: true)],
    );

    blocTest<BluetoothBloc, BluetoothState>(
      'BluetoothScanningChanged updates isScanning',
      seed: () => const BluetoothState(),
      build: () => bluetoothBloc,
      act: (bloc) => bloc.add(const BluetoothScanningChanged(true)),
      expect: () => [const BluetoothState(isScanning: true)],
    );

    blocTest<BluetoothBloc, BluetoothState>(
      'BluetoothDevicesUpdated filters devices into paired and discovered lists',
      seed: () => const BluetoothState(),
      build: () => bluetoothBloc,
      act: (bloc) =>
          bloc.add(BluetoothDevicesUpdated([testDevice, testSavedDevice])),
      expect: () => [
        BluetoothState(
          pairedDevices: [testSavedDevice],
          discoveredDevices: [testDevice],
        ),
      ],
    );
  });

  group('Action failures', () {
    TypeMatcher<BluetoothState> failure(
      BluetoothErrorType type, [
      Map<String, dynamic>? data,
    ]) {
      var matcher = isA<BluetoothState>().having(
        (s) => s.error?.type,
        'error.type',
        type,
      );
      if (data != null) {
        matcher = matcher.having((s) => s.error?.data, 'error.data', data);
      }
      return matcher;
    }

    blocTest<BluetoothBloc, BluetoothState>(
      'pairing cancelled by the user stops the loader without an error',
      seed: () => const BluetoothState(),
      build: () {
        when(
          () => mockRepository.pairDevice(any()),
        ).thenThrow(const BluetoothPairingCancelledException());
        return bluetoothBloc;
      },
      act: (bloc) => bloc.add(ConnectToDeviceEvent(testDevice)),
      expect: () => [
        BluetoothState(connectingDevices: {testDevice.macAddress}),
        const BluetoothState(connectingDevices: {}),
      ],
      verify: (_) {
        verifyNever(() => mockRepository.connectToDevice(any()));
      },
    );

    blocTest<BluetoothBloc, BluetoothState>(
      'disconnect failure emits disconnectFailed with the device name',
      seed: () => const BluetoothState(),
      build: () {
        when(
          () => mockRepository.disconnectFromDevice(any()),
        ).thenThrow(Exception('Disconnect failed'));
        return bluetoothBloc;
      },
      act: (bloc) => bloc.add(DisconnectFromDeviceEvent(testSavedDevice)),
      expect: () => [
        failure(BluetoothErrorType.disconnectFailed, {
          'deviceName': testSavedDevice.name,
        }),
      ],
    );

    blocTest<BluetoothBloc, BluetoothState>(
      'forget failure emits forgetFailed with the device name',
      seed: () => const BluetoothState(),
      build: () {
        when(
          () => mockRepository.forgetDevice(any()),
        ).thenThrow(Exception('Forget failed'));
        return bluetoothBloc;
      },
      act: (bloc) => bloc.add(ForgetDeviceEvent(testSavedDevice)),
      expect: () => [
        failure(BluetoothErrorType.forgetFailed, {
          'deviceName': testSavedDevice.name,
        }),
      ],
    );

    blocTest<BluetoothBloc, BluetoothState>(
      'power toggle failure emits powerToggleFailed with the requested state',
      build: () {
        when(
          () => mockRepository.togglePower(any()),
        ).thenThrow(Exception('Power failed'));
        return bluetoothBloc;
      },
      seed: () => const BluetoothState(isBluetoothOn: true),
      act: (bloc) => bloc.add(const ToggleBluetoothPower(false)),
      expect: () => [
        const BluetoothState(isBluetoothOn: false),
        failure(BluetoothErrorType.powerToggleFailed, {
          'isOn': false,
        }).having((s) => s.isBluetoothOn, 'isBluetoothOn', true),
      ],
    );

    blocTest<BluetoothBloc, BluetoothState>(
      'discoverable failure emits discoverableFailed',
      seed: () => const BluetoothState(),
      build: () {
        when(
          () => mockRepository.setDiscoverable(any()),
        ).thenThrow(Exception('Discoverable failed'));
        return bluetoothBloc;
      },
      act: (bloc) => bloc.add(const ToggleBluetoothDiscoverable(true)),
      expect: () => [
        const BluetoothState(isDiscoverable: true),
        failure(
          BluetoothErrorType.discoverableFailed,
        ).having((s) => s.isDiscoverable, 'isDiscoverable', false),
      ],
    );

    blocTest<BluetoothBloc, BluetoothState>(
      'rename failure keeps the old name and emits renameFailed',
      seed: () => const BluetoothState(localDeviceName: 'OldName'),
      build: () {
        when(
          () => mockRepository.updateLocalDeviceName(any()),
        ).thenThrow(Exception('Rename failed'));
        return bluetoothBloc;
      },
      act: (bloc) => bloc.add(const RenameLocalDeviceEvent('NewName')),
      expect: () => [
        failure(
          BluetoothErrorType.renameFailed,
        ).having((s) => s.localDeviceName, 'localDeviceName', 'OldName'),
      ],
    );

    blocTest<BluetoothBloc, BluetoothState>(
      'the same failure twice in a row is emitted again',
      seed: () => const BluetoothState(),
      build: () {
        when(
          () => mockRepository.disconnectFromDevice(any()),
        ).thenThrow(Exception('Disconnect failed'));
        return bluetoothBloc;
      },
      act: (bloc) async {
        bloc.add(DisconnectFromDeviceEvent(testSavedDevice));
        await Future<void>.delayed(Duration.zero);
        bloc.add(DisconnectFromDeviceEvent(testSavedDevice));
      },
      expect: () => [
        failure(BluetoothErrorType.disconnectFailed),
        isA<BluetoothState>().having((s) => s.error, 'error', isNull),
        failure(BluetoothErrorType.disconnectFailed),
      ],
    );
  });
}

import 'dart:async';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:bluez/bluez.dart';
import 'package:dbus/dbus.dart';
import 'package:mechanix_settings/features/bluetooth/data/repositories/bluetooth_repository_impl.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/bluetooth_adapter.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/bluetooth_device.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/bluetooth_exceptions.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/enums.dart';

class MockBlueZClient extends Mock implements BlueZClient {}

class MockBlueZAdapter extends Mock implements BlueZAdapter {}

class MockBlueZDevice extends Mock implements BlueZDevice {}

class MockDBusRemoteObjectManager extends Mock
    implements DBusRemoteObjectManager {}

void main() {
  late BluetoothRepositoryImpl repository;
  late MockBlueZClient mockClient;
  late MockBlueZAdapter mockAdapter;
  late StreamController<List<String>> adapterPropsController;
  late StreamController<BlueZDevice> deviceAddedController;
  late StreamController<BlueZDevice> deviceRemovedController;
  late StreamController<BlueZAdapter> adapterAddedController;
  late StreamController<BlueZAdapter> adapterRemovedController;

  setUpAll(() {
    registerFallbackValue(MockBlueZDevice());
  });

  MockBlueZDevice createMockDevice({
    required String name,
    required String alias,
    required String address,
    required bool connected,
    required bool paired,
    bool trusted = false,
    String icon = '',
    BlueZAdapter? adapter,
  }) {
    final mockDevice = MockBlueZDevice();
    when(() => mockDevice.adapter).thenAnswer((_) => adapter ?? mockAdapter);
    when(() => mockDevice.name).thenReturn(name);
    when(() => mockDevice.alias).thenReturn(alias);
    when(() => mockDevice.address).thenReturn(address);
    when(() => mockDevice.connected).thenReturn(connected);
    when(() => mockDevice.paired).thenReturn(paired);
    when(() => mockDevice.trusted).thenReturn(trusted);
    when(() => mockDevice.icon).thenReturn(icon);
    when(() => mockDevice.setTrusted(any())).thenAnswer((_) async {});
    when(
      () => mockDevice.propertiesChanged,
    ).thenAnswer((_) => const Stream<List<String>>.empty());

    when(() => mockDevice.pair()).thenAnswer((_) async => {});
    when(() => mockDevice.connect()).thenAnswer((_) async => {});
    when(() => mockDevice.disconnect()).thenAnswer((_) async => {});
    return mockDevice;
  }

  setUp(() {
    mockClient = MockBlueZClient();
    mockAdapter = MockBlueZAdapter();
    adapterPropsController = StreamController<List<String>>.broadcast();
    deviceAddedController = StreamController<BlueZDevice>.broadcast();
    deviceRemovedController = StreamController<BlueZDevice>.broadcast();
    adapterAddedController = StreamController<BlueZAdapter>.broadcast();
    adapterRemovedController = StreamController<BlueZAdapter>.broadcast();

    when(() => mockClient.adapters).thenReturn([mockAdapter]);
    when(() => mockClient.devices).thenReturn([]);
    when(
      () => mockClient.deviceAdded,
    ).thenAnswer((_) => deviceAddedController.stream);
    when(
      () => mockClient.deviceRemoved,
    ).thenAnswer((_) => deviceRemovedController.stream);
    when(
      () => mockClient.adapterAdded,
    ).thenAnswer((_) => adapterAddedController.stream);
    when(
      () => mockClient.adapterRemoved,
    ).thenAnswer((_) => adapterRemovedController.stream);
    when(() => mockClient.close()).thenAnswer((_) async => {});

    when(() => mockAdapter.address).thenReturn('80:A1:97:50:15:68');
    when(() => mockAdapter.powered).thenReturn(true);
    when(() => mockAdapter.discoverable).thenReturn(false);
    when(() => mockAdapter.discovering).thenReturn(false);
    when(() => mockAdapter.name).thenReturn('Test Adapter');
    when(() => mockAdapter.alias).thenReturn('test-adapter');
    when(
      () => mockAdapter.propertiesChanged,
    ).thenAnswer((_) => adapterPropsController.stream);

    repository = BluetoothRepositoryImpl(client: mockClient);
  });

  tearDown(() async {
    await adapterPropsController.close();
    await deviceAddedController.close();
    await deviceRemovedController.close();
    await adapterAddedController.close();
    await adapterRemovedController.close();
    await repository.close();
  });

  group('Adapter removed and added', () {
    // A fresh adapter object, as BlueZ creates after bluetoothd restarts.
    MockBlueZAdapter newAdapter({required String address}) {
      final adapter = MockBlueZAdapter();
      when(() => adapter.address).thenReturn(address);
      when(() => adapter.powered).thenReturn(true);
      when(() => adapter.discoverable).thenReturn(false);
      when(() => adapter.discovering).thenReturn(false);
      when(() => adapter.alias).thenReturn('cometd');
      when(
        () => adapter.propertiesChanged,
      ).thenAnswer((_) => const Stream.empty());
      when(() => adapter.setPowered(any())).thenAnswer((_) async {});
      when(() => adapter.startDiscovery()).thenAnswer((_) async {});
      return adapter;
    }

    test('follows bluetoothd restarting', () async {
      await repository.init();
      final power = <bool>[];
      final devices = <List<BluetoothDevice>>[];
      repository.powerStream.listen(power.add);
      repository.devicesStream.listen(devices.add);

      // The old bluetoothd removes the adapter...
      when(() => mockClient.adapters).thenReturn([]);
      adapterRemovedController.add(mockAdapter);
      await Future.delayed(Duration.zero);

      expect(power, [false]);
      expect(devices.last, isEmpty);

      // ...and the new one adds it back as a new object.
      final restarted = newAdapter(address: '80:A1:97:50:15:68');
      adapterAddedController.add(restarted);
      await Future.delayed(Duration.zero);

      expect(power, [false, true]);
      expect(await repository.isBluetoothEnabled(), isTrue);

      // Actions now go to the new adapter object.
      when(() => restarted.setPowered(false)).thenAnswer((_) async {
        when(() => restarted.powered).thenReturn(false);
      });
      expect(await repository.togglePower(false), isTrue);
      verify(() => restarted.setPowered(false)).called(1);
      verifyNever(() => mockAdapter.setPowered(any()));
    });

    test('picks up an adapter that appears after start-up', () async {
      when(() => mockClient.adapters).thenReturn([]);
      await repository.init();
      expect(await repository.isBluetoothEnabled(), isFalse);

      adapterAddedController.add(newAdapter(address: '80:A1:97:50:15:68'));
      await Future.delayed(Duration.zero);

      expect(await repository.isBluetoothEnabled(), isTrue);
    });

    test(
      'reports the name of an adapter that appears after start-up',
      () async {
        when(() => mockClient.adapters).thenReturn([]);
        await repository.init();
        final names = <String>[];
        repository.localNameStream.listen(names.add);

        adapterAddedController.add(newAdapter(address: '80:A1:97:50:15:68'));
        await Future.delayed(Duration.zero);

        expect(names, ['cometd']);
      },
    );

    test('logs a failure to set up an added adapter', () async {
      when(() => mockClient.adapters).thenReturn([]);
      await repository.init();
      when(() => mockClient.devices).thenThrow(Exception('D-Bus error'));

      adapterAddedController.add(newAdapter(address: '80:A1:97:50:15:68'));
      await Future.delayed(Duration.zero);

      // An uncaught error here would fail the test.
      expect(await repository.isBluetoothEnabled(), isTrue);
    });

    group('adapter choice', () {
      late MockBlueZAdapter hci1;

      setUp(() {
        hci1 = newAdapter(address: '00:1A:7D:DA:71:13');
      });

      test('starts on the first adapter', () async {
        when(() => mockClient.adapters).thenReturn([mockAdapter, hci1]);
        await repository.init();

        expect(await repository.getBluezAdapter(), mockAdapter);
      });

      test(
        'switches to one added after start-up, showing only its devices',
        () async {
          final hci0Phone = createMockDevice(
            name: 'hci0 phone',
            alias: '',
            address: 'AA:AA:AA:AA:AA:AA',
            connected: false,
            paired: true,
          );
          final hci1Phone = createMockDevice(
            name: 'hci1 phone',
            alias: '',
            address: 'BB:BB:BB:BB:BB:BB',
            connected: false,
            paired: true,
            adapter: hci1,
          );
          when(() => mockClient.devices).thenReturn([hci0Phone, hci1Phone]);
          await repository.init();
          final devices = <List<BluetoothDevice>>[];
          repository.devicesStream.listen(devices.add);

          when(() => mockClient.adapters).thenReturn([mockAdapter, hci1]);
          adapterAddedController.add(hci1);
          await Future.delayed(Duration.zero);

          expect(await repository.getBluezAdapter(), hci1);
          expect(devices.last.map((d) => d.name), ['hci1 phone']);
        },
      );

      test(
        'goes back to the first adapter when the one in use is removed',
        () async {
          await repository.init();
          when(() => mockClient.adapters).thenReturn([mockAdapter, hci1]);
          adapterAddedController.add(hci1);
          await Future.delayed(Duration.zero);
          expect(await repository.getBluezAdapter(), hci1);

          when(() => mockClient.adapters).thenReturn([mockAdapter]);
          adapterRemovedController.add(hci1);
          await Future.delayed(Duration.zero);

          expect(await repository.getBluezAdapter(), mockAdapter);
        },
      );

      test('leaves out a device whose adapter is already gone', () async {
        final orphan = createMockDevice(
          name: 'orphan',
          alias: '',
          address: 'CC:CC:CC:CC:CC:CC',
          connected: false,
          paired: true,
        );
        // What bluez's `adapter` getter throws once the adapter is gone.
        when(() => orphan.adapter).thenThrow(TypeError());
        when(() => mockClient.devices).thenReturn([orphan]);
        await repository.init();

        expect(await repository.getPairedDevices(), isEmpty);
      });

      group('chosen by the user', () {
        setUp(() {
          when(() => mockClient.adapters).thenReturn([mockAdapter, hci1]);
          when(() => mockAdapter.stopDiscovery()).thenAnswer((_) async {});
        });

        test('reports the adapters and which is in use', () async {
          final adapters = <List<BluetoothAdapter>>[];
          repository.adaptersStream.listen(adapters.add);
          await repository.init();
          await Future.delayed(Duration.zero);

          expect(adapters.last, const [
            BluetoothAdapter(
              address: '80:A1:97:50:15:68',
              name: 'test-adapter',
              isInUse: true,
            ),
            BluetoothAdapter(address: '00:1A:7D:DA:71:13', name: 'cometd'),
          ]);

          await repository.useAdapter('00:1A:7D:DA:71:13');
          await Future.delayed(Duration.zero);

          expect(adapters.last.map((a) => a.isInUse), [false, true]);
        });

        test('moves power, visibility, scan, name and devices over', () async {
          when(() => hci1.powered).thenReturn(false);
          when(() => hci1.discoverable).thenReturn(true);
          final hci1Phone = createMockDevice(
            name: 'hci1 phone',
            alias: '',
            address: 'BB:BB:BB:BB:BB:BB',
            connected: false,
            paired: true,
            adapter: hci1,
          );
          when(() => mockClient.devices).thenReturn([hci1Phone]);
          await repository.init();
          final power = <bool>[];
          final discoverable = <bool>[];
          final names = <String>[];
          final devices = <List<BluetoothDevice>>[];
          repository.powerStream.listen(power.add);
          repository.discoverableStream.listen(discoverable.add);
          repository.localNameStream.listen(names.add);
          repository.devicesStream.listen(devices.add);

          await repository.useAdapter('00:1A:7D:DA:71:13');
          await Future.delayed(Duration.zero);

          expect(power, [false]);
          expect(discoverable, [true]);
          expect(names, ['cometd']);
          expect(devices.last.map((d) => d.name), ['hci1 phone']);
          expect(await repository.getBluezAdapter(), hci1);
        });

        test('stops the scan of the adapter it leaves', () async {
          when(() => mockAdapter.discovering).thenReturn(true);
          await repository.init();

          await repository.useAdapter('00:1A:7D:DA:71:13');

          verify(() => mockAdapter.stopDiscovery()).called(1);
          verifyNever(() => mockAdapter.setPowered(any()));
        });

        test('carries the scan over without a gap', () async {
          when(() => mockAdapter.discovering).thenReturn(true);
          await repository.init();
          final scanning = <bool>[];
          repository.scanningStream.listen(scanning.add);

          await repository.useAdapter('00:1A:7D:DA:71:13');
          await Future.delayed(Duration.zero);

          verifyInOrder([
            () => mockAdapter.stopDiscovery(),
            () => hci1.startDiscovery(),
          ]);
          expect(scanning, isNot(contains(false)));
          expect(scanning, isNotEmpty);
        });

        test('does not scan on a new adapter that is off', () async {
          when(() => mockAdapter.discovering).thenReturn(true);
          when(() => hci1.powered).thenReturn(false);
          await repository.init();
          final scanning = <bool>[];
          repository.scanningStream.listen(scanning.add);

          await repository.useAdapter('00:1A:7D:DA:71:13');
          await Future.delayed(Duration.zero);

          verifyNever(() => hci1.startDiscovery());
          expect(scanning, [false]);
        });

        test('starts no scan when the old adapter had none', () async {
          await repository.init();

          await repository.useAdapter('00:1A:7D:DA:71:13');

          verifyNever(() => mockAdapter.stopDiscovery());
          verifyNever(() => hci1.startDiscovery());
        });

        test('does nothing when choosing the adapter in use', () async {
          await repository.init();
          final power = <bool>[];
          repository.powerStream.listen(power.add);

          await repository.useAdapter('80:A1:97:50:15:68');
          await Future.delayed(Duration.zero);

          expect(power, isEmpty);
          verifyNever(() => mockAdapter.stopDiscovery());
        });

        test('fails for an adapter that is not there', () async {
          await repository.init();

          expect(
            () => repository.useAdapter('11:11:11:11:11:11'),
            throwsException,
          );
        });

        test('keeps the choice when another adapter is added', () async {
          await repository.init();
          await repository.useAdapter('00:1A:7D:DA:71:13');
          final hci2 = newAdapter(address: '22:22:22:22:22:22');
          when(() => mockClient.adapters).thenReturn([mockAdapter, hci1, hci2]);
          final adapters = <List<BluetoothAdapter>>[];
          repository.adaptersStream.listen(adapters.add);

          adapterAddedController.add(hci2);
          await Future.delayed(Duration.zero);

          expect(await repository.getBluezAdapter(), hci1);
          expect(adapters.last, hasLength(3));
        });

        test('returns to the choice when it comes back', () async {
          await repository.init();
          await repository.useAdapter('00:1A:7D:DA:71:13');

          when(() => mockClient.adapters).thenReturn([mockAdapter]);
          adapterRemovedController.add(hci1);
          await Future.delayed(Duration.zero);
          expect(await repository.getBluezAdapter(), mockAdapter);

          final back = newAdapter(address: '00:1A:7D:DA:71:13');
          when(() => mockClient.adapters).thenReturn([mockAdapter, back]);
          adapterAddedController.add(back);
          await Future.delayed(Duration.zero);

          expect(await repository.getBluezAdapter(), back);
        });
      });

      test('ignores the removal of an adapter not in use', () async {
        await repository.init();
        when(() => mockClient.adapters).thenReturn([mockAdapter, hci1]);
        adapterAddedController.add(hci1);
        await Future.delayed(Duration.zero);
        final power = <bool>[];
        repository.powerStream.listen(power.add);

        when(() => mockClient.adapters).thenReturn([hci1]);
        adapterRemovedController.add(mockAdapter);
        await Future.delayed(Duration.zero);

        expect(power, isEmpty);
        expect(await repository.getBluezAdapter(), hci1);
      });
    });
  });

  test('reports the local name when BlueZ changes it', () async {
    await repository.init();
    final names = <String>[];
    repository.localNameStream.listen(names.add);

    when(() => mockAdapter.alias).thenReturn('renamed');
    adapterPropsController.add(['Alias']);
    await Future.delayed(Duration.zero);

    expect(names, ['renamed']);
  });

  group('BluetoothRepositoryImpl initialization', () {
    test('init calls ensures connection and configures listeners', () async {
      await repository.init();
      expect(await repository.getBluezAdapter(), mockAdapter);
      verify(() => mockClient.adapters).called(greaterThanOrEqualTo(1));
    });

    test('init handles empty adapters list gracefully', () async {
      when(() => mockClient.adapters).thenReturn([]);
      await repository.init();
      expect(await repository.getBluezAdapter(), null);
    });
  });

  group('Bluetooth power status & toggling', () {
    test('isBluetoothEnabled returns correct state from adapter', () async {
      await repository.init();
      when(() => mockAdapter.powered).thenReturn(true);
      expect(await repository.isBluetoothEnabled(), true);

      when(() => mockAdapter.powered).thenReturn(false);
      expect(await repository.isBluetoothEnabled(), false);
    });

    test('isBluetoothEnabled returns false when adapter is null', () async {
      when(() => mockClient.adapters).thenReturn([]);
      await repository.init();
      expect(await repository.isBluetoothEnabled(), false);
    });

    test('togglePower returns true instantly if states match', () async {
      await repository.init();
      when(() => mockAdapter.powered).thenReturn(true);
      final result = await repository.togglePower(true);
      expect(result, true);
      verifyNever(() => mockAdapter.setPowered(any()));
    });

    test(
      'togglePower sets power and returns result when states differ',
      () async {
        await repository.init();
        var poweredValue = false;
        when(() => mockAdapter.powered).thenAnswer((_) => poweredValue);
        when(() => mockAdapter.setPowered(true)).thenAnswer((_) async {
          poweredValue = true;
        });

        final result = await repository.togglePower(true);
        expect(result, true);
        verify(() => mockAdapter.setPowered(true)).called(1);
      },
    );

    test('togglePower waits for BlueZ to report the new power state', () {
      fakeAsync((async) {
        repository.init();
        async.flushMicrotasks();

        var powered = false;
        when(() => mockAdapter.powered).thenAnswer((_) => powered);
        when(() => mockAdapter.setPowered(true)).thenAnswer((_) async {});

        bool? result;
        repository.togglePower(true).then((value) => result = value);

        // Slower than the radio usually is: still waiting, not failed.
        async.elapse(const Duration(seconds: 1));
        expect(result, isNull);

        powered = true;
        adapterPropsController.add(['Powered']);
        async.flushMicrotasks();

        expect(result, isTrue);
      });
    });

    test('togglePower returns false when BlueZ never reports the change', () {
      fakeAsync((async) {
        repository.init();
        async.flushMicrotasks();

        when(() => mockAdapter.powered).thenReturn(false);
        when(() => mockAdapter.setPowered(true)).thenAnswer((_) async {});

        bool? result;
        repository.togglePower(true).then((value) => result = value);

        async.elapse(const Duration(seconds: 4));
        expect(result, isNull);

        async.elapse(const Duration(seconds: 1));
        expect(result, isFalse);
      });
    });

    test('togglePower rethrows if setPowered throws', () async {
      await repository.init();
      when(() => mockAdapter.powered).thenReturn(false);
      when(() => mockAdapter.setPowered(true)).thenThrow(Exception('Fail'));

      await expectLater(repository.togglePower(true), throwsException);
    });
  });

  group('Discoverable settings', () {
    test('isDiscoverable returns correct state', () async {
      await repository.init();
      when(() => mockAdapter.discoverable).thenReturn(true);
      expect(await repository.isDiscoverable(), true);

      when(() => mockAdapter.discoverable).thenReturn(false);
      expect(await repository.isDiscoverable(), false);
    });

    test('setDiscoverable calls setDiscoverable on adapter', () async {
      await repository.init();
      when(() => mockAdapter.setDiscoverable(true)).thenAnswer((_) async {});
      await repository.setDiscoverable(true);
      verify(() => mockAdapter.setDiscoverable(true)).called(1);
    });
  });

  group('Discovery/Scanning management', () {
    test('startDiscovery calls adapter startDiscovery if powered', () async {
      await repository.init();
      when(() => mockAdapter.powered).thenReturn(true);
      when(() => mockAdapter.discovering).thenReturn(false);
      when(() => mockAdapter.startDiscovery()).thenAnswer((_) async {});

      await repository.startDiscovery();
      verify(() => mockAdapter.startDiscovery()).called(1);
    });

    test(
      'startDiscovery takes a scan already in progress as running',
      () async {
        await repository.init();
        when(() => mockAdapter.startDiscovery()).thenThrow(
          BlueZInProgressException(
            DBusMethodErrorResponse('org.bluez.Error.InProgress'),
          ),
        );
        final scanning = <bool>[];
        repository.scanningStream.listen(scanning.add);

        await repository.startDiscovery();
        await Future.delayed(Duration.zero);

        expect(scanning, [true]);
      },
    );

    test(
      'startDiscovery does not call adapter startDiscovery if already discovering',
      () async {
        await repository.init();
        when(() => mockAdapter.powered).thenReturn(true);
        when(() => mockAdapter.discovering).thenReturn(true);

        await repository.startDiscovery();
        verifyNever(() => mockAdapter.startDiscovery());
      },
    );

    test(
      'startDiscovery does not call adapter startDiscovery if adapter powered off',
      () async {
        await repository.init();
        when(() => mockAdapter.powered).thenReturn(false);

        await repository.startDiscovery();
        verifyNever(() => mockAdapter.startDiscovery());
      },
    );

    test('stopDiscovery calls adapter stopDiscovery', () async {
      await repository.init();
      when(() => mockAdapter.stopDiscovery()).thenAnswer((_) async {});

      await repository.stopDiscovery();
      verify(() => mockAdapter.stopDiscovery()).called(1);
    });

    test('stopDiscovery treats BlueZ Failed as already stopped', () async {
      await repository.init();
      when(() => mockAdapter.stopDiscovery()).thenThrow(
        BlueZFailedException(
          DBusMethodErrorResponse('org.bluez.Error.Failed', [
            const DBusString('No discovery started'),
          ]),
        ),
      );

      final scanningStates = <bool>[];
      final sub = repository.scanningStream.listen(scanningStates.add);

      await repository.stopDiscovery();
      await Future<void>.delayed(Duration.zero);
      await sub.cancel();

      // Not scanning, as when the stop succeeds.
      expect(scanningStates, [false]);
    });

    test('stopDiscovery does not report stopped on other errors', () async {
      await repository.init();
      when(() => mockAdapter.stopDiscovery()).thenThrow(
        BlueZNotReadyException(
          DBusMethodErrorResponse('org.bluez.Error.NotReady'),
        ),
      );

      final scanningStates = <bool>[];
      final sub = repository.scanningStream.listen(scanningStates.add);

      // Should not throw: the error is logged.
      await repository.stopDiscovery();
      await Future<void>.delayed(Duration.zero);
      await sub.cancel();

      expect(scanningStates, isEmpty);
    });
  });

  group('Device interactions', () {
    test('pairDevice calls pair on matching device', () async {
      final mockDevice = createMockDevice(
        name: 'Device1',
        alias: 'Dev1',
        address: '11:22:33:44:55:66',
        connected: false,
        paired: false,
      );
      when(() => mockClient.devices).thenReturn([mockDevice]);

      await repository.init();
      await repository.pairDevice('11:22:33:44:55:66');

      verify(() => mockDevice.pair()).called(1);
    });

    MockBlueZDevice unpairedDevice({bool trusted = false}) {
      final device = createMockDevice(
        name: 'Headphones',
        alias: '',
        address: 'AA:BB:CC:DD:EE:FF',
        connected: false,
        paired: false,
        trusted: trusted,
      );
      return device;
    }

    test('pairDevice trusts the device after pairing', () async {
      final device = unpairedDevice();
      when(() => mockClient.devices).thenReturn([device]);

      await repository.init();
      await repository.pairDevice('AA:BB:CC:DD:EE:FF');

      verifyInOrder([() => device.pair(), () => device.setTrusted(true)]);
    });

    test('pairDevice skips trusting an already trusted device', () async {
      final device = unpairedDevice(trusted: true);
      when(() => mockClient.devices).thenReturn([device]);

      await repository.init();
      await repository.pairDevice('AA:BB:CC:DD:EE:FF');

      verify(() => device.pair()).called(1);
      verifyNever(() => device.setTrusted(any()));
    });

    test('pairDevice succeeds even if trusting fails', () async {
      final device = unpairedDevice();
      when(
        () => device.setTrusted(any()),
      ).thenThrow(Exception('org.bluez.Error.Failed'));
      when(() => mockClient.devices).thenReturn([device]);

      await repository.init();

      await expectLater(repository.pairDevice('AA:BB:CC:DD:EE:FF'), completes);
    });

    test('pairDevice does not trust when pairing fails', () async {
      final device = unpairedDevice();
      when(
        () => device.pair(),
      ).thenThrow(Exception('org.bluez.Error.AuthenticationFailed'));
      when(() => mockClient.devices).thenReturn([device]);

      await repository.init();

      await expectLater(
        repository.pairDevice('AA:BB:CC:DD:EE:FF'),
        throwsException,
      );
      verifyNever(() => device.setTrusted(any()));
    });

    test('pairDevice throws when device not found', () async {
      when(() => mockClient.devices).thenReturn([]);
      await repository.init();

      expect(() => repository.pairDevice('NonExistent'), throwsException);
    });

    test('connectToDevice calls connect on matching device', () async {
      final mockDevice = createMockDevice(
        name: 'Device1',
        alias: 'Dev1',
        address: '11:22:33:44:55:66',
        connected: false,
        paired: false,
      );
      when(() => mockClient.devices).thenReturn([mockDevice]);

      await repository.init();
      await repository.connectToDevice('11:22:33:44:55:66');

      verify(() => mockDevice.connect()).called(1);
    });

    group('connectToDevice when BlueZ fails', () {
      late MockBlueZDevice device;

      setUp(() {
        device = createMockDevice(
          name: 'Phone',
          alias: '',
          address: '11:22:33:44:55:66',
          connected: false,
          paired: true,
        );
        when(() => mockClient.devices).thenReturn([device]);
      });

      void failConnect(String message) {
        when(() => device.connect()).thenThrow(
          BlueZFailedException(
            DBusMethodErrorResponse('org.bluez.Error.Failed', [
              DBusString(message),
            ]),
          ),
        );
      }

      test('reports a missing pairing key', () async {
        failConnect('br-connection-key-missing');
        await repository.init();

        expect(
          () => repository.connectToDevice('11:22:33:44:55:66'),
          throwsA(isA<BluetoothKeyMissingException>()),
        );
      });

      test('passes on any other failure', () async {
        failConnect('br-connection-page-timeout');
        await repository.init();

        expect(
          () => repository.connectToDevice('11:22:33:44:55:66'),
          throwsA(isA<BlueZFailedException>()),
        );
      });
    });

    test('disconnectFromDevice calls disconnect on matching device', () async {
      final mockDevice = createMockDevice(
        name: 'Device1',
        alias: 'Dev1',
        address: '11:22:33:44:55:66',
        connected: true,
        paired: true,
      );
      when(() => mockClient.devices).thenReturn([mockDevice]);

      await repository.init();
      await repository.disconnectFromDevice('11:22:33:44:55:66');

      verify(() => mockDevice.disconnect()).called(1);
    });

    test('finds devices by MAC address only, not by name', () async {
      final namedLikeMac = createMockDevice(
        name: '11:22:33:44:55:66',
        alias: '11:22:33:44:55:66',
        address: 'AA:BB:CC:DD:EE:FF',
        connected: false,
        paired: true,
      );
      final target = createMockDevice(
        name: 'Headphones',
        alias: 'Headphones',
        address: '11:22:33:44:55:66',
        connected: false,
        paired: true,
      );
      when(() => mockClient.devices).thenReturn([namedLikeMac, target]);

      await repository.init();
      await repository.connectToDevice('11:22:33:44:55:66');

      verify(() => target.connect()).called(1);
      verifyNever(() => namedLikeMac.connect());
    });

    test(
      'forgetDevice disconnects if connected and then removes device',
      () async {
        final mockDevice = createMockDevice(
          name: 'Device1',
          alias: 'Dev1',
          address: '11:22:33:44:55:66',
          connected: true,
          paired: true,
        );
        when(() => mockClient.devices).thenReturn([mockDevice]);
        when(
          () => mockAdapter.removeDevice(mockDevice),
        ).thenAnswer((_) async {});

        await repository.init();
        await repository.forgetDevice('11:22:33:44:55:66');

        verify(() => mockDevice.disconnect()).called(1);
        verify(() => mockAdapter.removeDevice(mockDevice)).called(1);
      },
    );

    test('forgetDevice removes the device as soon as disconnect completes', () {
      fakeAsync((async) {
        final mockDevice = createMockDevice(
          name: 'Device1',
          alias: 'Dev1',
          address: '11:22:33:44:55:66',
          connected: true,
          paired: true,
        );
        when(() => mockClient.devices).thenReturn([mockDevice]);
        when(
          () => mockAdapter.removeDevice(mockDevice),
        ).thenAnswer((_) async {});

        repository.init();
        async.flushMicrotasks();

        repository.forgetDevice('11:22:33:44:55:66');
        // BlueZ replies to Disconnect only once the device is disconnected,
        // so no time has to pass before removing it.
        async.flushMicrotasks();

        verify(() => mockAdapter.removeDevice(mockDevice)).called(1);
      });
    });
  });

  group('Action failures are passed on', () {
    MockBlueZDevice knownDevice() => createMockDevice(
      name: 'Device1',
      alias: 'Dev1',
      address: '11:22:33:44:55:66',
      connected: true,
      paired: true,
    );

    DBusMethodResponseException bluezError(String name) =>
        DBusMethodResponseException(DBusMethodErrorResponse(name));

    for (final errorName in [
      'org.bluez.Error.AuthenticationCanceled',
      'org.bluez.Error.AuthenticationRejected',
    ]) {
      test('pairDevice reports $errorName as cancelled', () async {
        final device = knownDevice();
        when(() => device.pair()).thenThrow(bluezError(errorName));
        when(() => mockClient.devices).thenReturn([device]);
        await repository.init();

        await expectLater(
          repository.pairDevice('11:22:33:44:55:66'),
          throwsA(isA<BluetoothPairingCancelledException>()),
        );
      });
    }

    test('pairDevice passes other BlueZ errors on unchanged', () async {
      final device = knownDevice();
      when(
        () => device.pair(),
      ).thenThrow(bluezError('org.bluez.Error.AuthenticationFailed'));
      when(() => mockClient.devices).thenReturn([device]);
      await repository.init();

      await expectLater(
        repository.pairDevice('11:22:33:44:55:66'),
        throwsA(
          isA<DBusMethodResponseException>().having(
            (e) => e.errorName,
            'errorName',
            'org.bluez.Error.AuthenticationFailed',
          ),
        ),
      );
    });

    test('disconnectFromDevice rethrows on BlueZ error', () async {
      final device = knownDevice();
      when(() => device.disconnect()).thenThrow(Exception('Fail'));
      when(() => mockClient.devices).thenReturn([device]);
      await repository.init();

      await expectLater(
        repository.disconnectFromDevice('11:22:33:44:55:66'),
        throwsException,
      );
    });

    test('disconnectFromDevice throws when device not found', () async {
      when(() => mockClient.devices).thenReturn([]);
      await repository.init();

      await expectLater(
        repository.disconnectFromDevice('NonExistent'),
        throwsException,
      );
    });

    test('forgetDevice rethrows when removing fails', () async {
      final device = knownDevice();
      when(() => mockClient.devices).thenReturn([device]);
      when(() => mockAdapter.removeDevice(device)).thenThrow(Exception('Fail'));
      await repository.init();

      await expectLater(
        repository.forgetDevice('11:22:33:44:55:66'),
        throwsException,
      );
    });

    test('forgetDevice throws when device not found', () async {
      when(() => mockClient.devices).thenReturn([]);
      await repository.init();

      await expectLater(
        repository.forgetDevice('NonExistent'),
        throwsException,
      );
    });

    test('setDiscoverable rethrows on BlueZ error', () async {
      when(
        () => mockAdapter.setDiscoverable(true),
      ).thenThrow(Exception('Fail'));
      await repository.init();

      await expectLater(repository.setDiscoverable(true), throwsException);
    });

    test('updateLocalDeviceName rethrows on BlueZ error', () async {
      when(() => mockAdapter.setAlias('new-name')).thenThrow(Exception('Fail'));
      await repository.init();

      await expectLater(
        repository.updateLocalDeviceName('new-name'),
        throwsException,
      );
    });
  });

  group('Local device name info', () {
    test('getLocalDeviceName returns the adapter alias', () async {
      // BlueZ's Alias already falls back to the system name.
      await repository.init();
      when(() => mockAdapter.alias).thenReturn('my-alias');
      expect(await repository.getLocalDeviceName(), 'my-alias');
    });

    test('getLocalDeviceName is empty without an adapter', () async {
      when(() => mockClient.adapters).thenReturn([]);
      await repository.init();
      expect(await repository.getLocalDeviceName(), isEmpty);
    });

    test('updateLocalDeviceName updates adapter alias', () async {
      await repository.init();
      when(() => mockAdapter.setAlias('new-name')).thenAnswer((_) async {});

      await repository.updateLocalDeviceName('new-name');
      verify(() => mockAdapter.setAlias('new-name')).called(1);
    });
  });

  group('Device mapping & classification', () {
    Future<BluetoothDeviceType> typeOf(String icon) async {
      final device = createMockDevice(
        name: 'Device',
        alias: '',
        address: 'AA:BB:CC:DD:EE:FF',
        connected: false,
        paired: true,
        icon: icon,
      );
      when(() => mockClient.devices).thenReturn([device]);

      await repository.init();
      final paired = await repository.getPairedDevices();
      return paired.single.type;
    }

    // BlueZ's icon names, the same set the launcher maps.
    const cases = {
      'phone': BluetoothDeviceType.mobile,
      'computer': BluetoothDeviceType.computer,
      'audio-headset': BluetoothDeviceType.headphones,
      'audio-headphones': BluetoothDeviceType.headphones,
      'audio-card': BluetoothDeviceType.speaker,
      'multimedia-player': BluetoothDeviceType.speaker,
      'input-keyboard': BluetoothDeviceType.keyboard,
      'input-mouse': BluetoothDeviceType.mouse,
      'input-gaming': BluetoothDeviceType.gamepad,
      'video-display': BluetoothDeviceType.tv,
      'camera-video': BluetoothDeviceType.tv,
      'input-tablet': BluetoothDeviceType.pen,
      'camera-photo': BluetoothDeviceType.camera,
      'printer': BluetoothDeviceType.printer,
      'modem': BluetoothDeviceType.unknown,
      '': BluetoothDeviceType.unknown,
    };

    for (final entry in cases.entries) {
      test('maps icon "${entry.key}" to ${entry.value.name}', () async {
        expect(await typeOf(entry.key), entry.value);
      });
    }

    test(
      'ignores non-saved anonymous devices matching MAC address pattern',
      () async {
        final anonymousDevice = createMockDevice(
          name: '11:22:33:44:55:66',
          alias: '',
          address: '11:22:33:44:55:66',
          connected: false,
          paired: false, // Unsaved
        );
        when(() => mockClient.devices).thenReturn([anonymousDevice]);

        await repository.init();
        final paired = await repository.getPairedDevices();
        expect(paired, isEmpty);
      },
    );
  });

  group('Event Streams & Broadcast Controllers', () {
    test('broadcast controllers emit events on properties changed', () async {
      await repository.init();

      // Setup expectations for stream listeners
      final powerStates = <bool>[];
      final discoverableStates = <bool>[];
      final scanningStates = <bool>[];

      final powerSub = repository.powerStream.listen(powerStates.add);
      final discoverableSub = repository.discoverableStream.listen(
        discoverableStates.add,
      );
      final scanningSub = repository.scanningStream.listen(scanningStates.add);

      // Trigger changes via the adapter propertiesChanged stream
      when(() => mockAdapter.powered).thenReturn(false);
      adapterPropsController.add(['Powered']);
      await Future.delayed(Duration.zero);

      when(() => mockAdapter.discoverable).thenReturn(true);
      adapterPropsController.add(['Discoverable']);
      await Future.delayed(Duration.zero);

      when(() => mockAdapter.discovering).thenReturn(true);
      adapterPropsController.add(['Discovering']);
      await Future.delayed(Duration.zero);

      // Cancel subscriptions
      await powerSub.cancel();
      await discoverableSub.cancel();
      await scanningSub.cancel();

      expect(powerStates, contains(false));
      expect(discoverableStates, contains(true));
      expect(scanningStates, contains(true));
    });

    test('emits the device list as soon as Bluetooth powers back on', () {
      fakeAsync((async) {
        final mockDevice = createMockDevice(
          name: 'Headphones',
          alias: 'Headphones',
          address: 'AA:BB:CC:DD:EE:FF',
          connected: false,
          paired: true,
        );
        when(() => mockClient.devices).thenReturn([mockDevice]);

        repository.init();
        async.flushMicrotasks();

        final emitted = <List<String>>[];
        repository.devicesStream.listen(
          (devices) => emitted.add([for (final d in devices) d.macAddress]),
        );

        when(() => mockAdapter.powered).thenReturn(true);
        adapterPropsController.add(['Powered']);
        async.flushMicrotasks();

        expect(emitted, isNotEmpty);
        expect(emitted.last, ['AA:BB:CC:DD:EE:FF']);
      });
    });

    group('device property changes', () {
      late StreamController<List<String>> devicePropsController;
      late List<Object> emitted;

      setUp(() async {
        devicePropsController = StreamController<List<String>>.broadcast();
        final mockDevice = createMockDevice(
          name: 'Headphones',
          alias: 'Headphones',
          address: 'AA:BB:CC:DD:EE:FF',
          connected: false,
          paired: true,
        );
        when(
          () => mockDevice.propertiesChanged,
        ).thenAnswer((_) => devicePropsController.stream);
        when(() => mockClient.devices).thenReturn([mockDevice]);

        await repository.init();
        emitted = [];
        repository.devicesStream.listen(emitted.add);
      });

      tearDown(() => devicePropsController.close());

      test('ignores changes the device list does not show', () async {
        devicePropsController.add(['RSSI']);
        devicePropsController.add(['RSSI', 'ManufacturerData', 'TxPower']);
        await Future.delayed(Duration.zero);

        expect(emitted, isEmpty);
      });

      test('emits the device list when a shown property changes', () async {
        devicePropsController.add(['RSSI', 'Connected']);
        await Future.delayed(Duration.zero);

        expect(emitted, hasLength(1));
      });
    });
  });

  group('Battery level', () {
    const batteryInterface = 'org.bluez.Battery1';
    const devicePath = '/org/bluez/hci0/dev_AA_BB_CC_DD_EE_FF';
    final root = DBusObjectPath('/');

    late MockDBusRemoteObjectManager mockManager;
    late StreamController<DBusSignal> signalsController;

    DBusSignal rawSignal(
      String interface,
      String name,
      List<DBusValue> values, {
      DBusObjectPath? path,
    }) {
      return DBusSignal(
        sender: ':1.1',
        path: path ?? root,
        interface: interface,
        name: name,
        values: values,
      );
    }

    DBusSignal batteryAdded(int percentage) =>
        DBusObjectManagerInterfacesAddedSignal(
          rawSignal('org.freedesktop.DBus.ObjectManager', 'InterfacesAdded', [
            DBusObjectPath(devicePath),
            DBusDict(DBusSignature('s'), DBusSignature('a{sv}'), {
              const DBusString(batteryInterface): DBusDict.stringVariant({
                'Percentage': DBusByte(percentage),
              }),
            }),
          ]),
        );

    DBusSignal batteryRemoved() => DBusObjectManagerInterfacesRemovedSignal(
      rawSignal('org.freedesktop.DBus.ObjectManager', 'InterfacesRemoved', [
        DBusObjectPath(devicePath),
        DBusArray.string([batteryInterface]),
      ]),
    );

    DBusSignal batteryChanged(int percentage) => DBusPropertiesChangedSignal(
      rawSignal('org.freedesktop.DBus.Properties', 'PropertiesChanged', [
        const DBusString(batteryInterface),
        DBusDict.stringVariant({'Percentage': DBusByte(percentage)}),
        DBusArray.string([]),
      ], path: DBusObjectPath(devicePath)),
    );

    MockBlueZDevice headphones({required bool connected}) {
      final device = createMockDevice(
        name: 'Headphones',
        alias: '',
        address: 'AA:BB:CC:DD:EE:FF',
        connected: connected,
        paired: true,
      );
      when(() => device.path).thenReturn(DBusObjectPath(devicePath));
      return device;
    }

    void stubManagedObjects({int? percentage}) {
      when(() => mockManager.getManagedObjects()).thenAnswer(
        (_) async => {
          if (percentage != null)
            DBusObjectPath(devicePath): {
              batteryInterface: {'Percentage': DBusByte(percentage)},
            },
        },
      );
    }

    Future<int?> batteryOf() async {
      final devices = await repository.getPairedDevices();
      return devices.single.batteryPercentage;
    }

    setUp(() {
      mockManager = MockDBusRemoteObjectManager();
      signalsController = StreamController<DBusSignal>.broadcast();
      when(
        () => mockManager.signals,
      ).thenAnswer((_) => signalsController.stream);
      stubManagedObjects();

      repository = BluetoothRepositoryImpl(
        client: mockClient,
        batteryObjectManager: mockManager,
      );
    });

    tearDown(() async {
      await signalsController.close();
    });

    test('reads initial battery level for connected device', () async {
      final device = headphones(connected: true);
      when(() => mockClient.devices).thenReturn([device]);
      stubManagedObjects(percentage: 80);

      await repository.init();

      expect(await batteryOf(), 80);
    });

    test('battery is null for disconnected device', () async {
      final device = headphones(connected: false);
      when(() => mockClient.devices).thenReturn([device]);
      stubManagedObjects(percentage: 80);

      await repository.init();

      expect(await batteryOf(), isNull);
    });

    test('Battery1 added, changed and removed update the device', () async {
      final device = headphones(connected: true);
      when(() => mockClient.devices).thenReturn([device]);
      await repository.init();
      expect(await batteryOf(), isNull);

      final emitted = <int?>[];
      final sub = repository.devicesStream.listen(
        (devices) => emitted.add(devices.single.batteryPercentage),
      );

      signalsController.add(batteryAdded(60));
      await Future.delayed(Duration.zero);
      signalsController.add(batteryChanged(55));
      await Future.delayed(Duration.zero);
      // Unchanged value must not trigger another emission.
      signalsController.add(batteryChanged(55));
      await Future.delayed(Duration.zero);
      signalsController.add(batteryRemoved());
      await Future.delayed(Duration.zero);

      await sub.cancel();

      expect(emitted, [60, 55, null]);
    });

    test('ignores property changes of other interfaces', () async {
      final device = headphones(connected: true);
      when(() => mockClient.devices).thenReturn([device]);
      await repository.init();

      final emitted = <int?>[];
      final sub = repository.devicesStream.listen(
        (devices) => emitted.add(devices.single.batteryPercentage),
      );

      signalsController.add(
        DBusPropertiesChangedSignal(
          rawSignal('org.freedesktop.DBus.Properties', 'PropertiesChanged', [
            const DBusString('org.bluez.Device1'),
            DBusDict.stringVariant({'RSSI': const DBusInt16(-40)}),
            DBusArray.string([]),
          ], path: DBusObjectPath(devicePath)),
        ),
      );
      await Future.delayed(Duration.zero);
      await sub.cancel();

      expect(emitted, isEmpty);
    });

    test('battery tracking failure does not break device loading', () async {
      final device = headphones(connected: true);
      when(() => mockClient.devices).thenReturn([device]);
      when(
        () => mockManager.getManagedObjects(),
      ).thenThrow(Exception('D-Bus unavailable'));

      await repository.init();

      expect(await batteryOf(), isNull);
    });
  });
}

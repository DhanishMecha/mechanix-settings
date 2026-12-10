import 'dart:async';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:bluez/bluez.dart';
import 'package:dbus/dbus.dart';
import 'package:mechanix_settings/features/bluetooth/data/repositories/bluetooth_repository_impl.dart';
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

  setUpAll(() {
    registerFallbackValue(MockBlueZDevice());
  });

  MockBlueZDevice createMockDevice({
    required String name,
    required String alias,
    required String address,
    required int deviceClass,
    required List<BlueZUUID> uuids,
    required bool connected,
    required bool paired,
    bool trusted = false,
    int appearance = 0,
  }) {
    final mockDevice = MockBlueZDevice();
    when(() => mockDevice.name).thenReturn(name);
    when(() => mockDevice.alias).thenReturn(alias);
    when(() => mockDevice.address).thenReturn(address);
    when(() => mockDevice.deviceClass).thenReturn(deviceClass);
    when(() => mockDevice.uuids).thenReturn(uuids);
    when(() => mockDevice.connected).thenReturn(connected);
    when(() => mockDevice.paired).thenReturn(paired);
    when(() => mockDevice.trusted).thenReturn(trusted);
    when(() => mockDevice.appearance).thenReturn(appearance);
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

    when(() => mockClient.adapters).thenReturn([mockAdapter]);
    when(() => mockClient.devices).thenReturn([]);
    when(
      () => mockClient.deviceAdded,
    ).thenAnswer((_) => deviceAddedController.stream);
    when(
      () => mockClient.deviceRemoved,
    ).thenAnswer((_) => deviceRemovedController.stream);
    when(() => mockClient.close()).thenAnswer((_) async => {});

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
    await repository.close();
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

    test('stopDiscovery ignores No discovery started exception', () async {
      await repository.init();
      when(
        () => mockAdapter.stopDiscovery(),
      ).thenThrow(Exception('No discovery started'));

      // Should not throw
      await repository.stopDiscovery();
    });
  });

  group('Device interactions', () {
    test('pairDevice calls pair on matching device', () async {
      final mockDevice = createMockDevice(
        name: 'Device1',
        alias: 'Dev1',
        address: '11:22:33:44:55:66',
        deviceClass: 0,
        uuids: [],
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
        deviceClass: 0,
        uuids: [],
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
        deviceClass: 0,
        uuids: [],
        connected: false,
        paired: false,
      );
      when(() => mockClient.devices).thenReturn([mockDevice]);

      await repository.init();
      await repository.connectToDevice('Dev1');

      verify(() => mockDevice.connect()).called(1);
    });

    test('disconnectFromDevice calls disconnect on matching device', () async {
      final mockDevice = createMockDevice(
        name: 'Device1',
        alias: 'Dev1',
        address: '11:22:33:44:55:66',
        deviceClass: 0,
        uuids: [],
        connected: true,
        paired: true,
      );
      when(() => mockClient.devices).thenReturn([mockDevice]);

      await repository.init();
      await repository.disconnectFromDevice('Device1');

      verify(() => mockDevice.disconnect()).called(1);
    });

    test(
      'forgetDevice disconnects if connected and then removes device',
      () async {
        final mockDevice = createMockDevice(
          name: 'Device1',
          alias: 'Dev1',
          address: '11:22:33:44:55:66',
          deviceClass: 0,
          uuids: [],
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
          deviceClass: 0,
          uuids: [],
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
      deviceClass: 0,
      uuids: [],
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
    test('getLocalDeviceName returns alias or name from adapter', () async {
      await repository.init();
      when(() => mockAdapter.alias).thenReturn('my-alias');
      expect(await repository.getLocalDeviceName(), 'my-alias');

      when(() => mockAdapter.alias).thenReturn('');
      when(() => mockAdapter.name).thenReturn('my-name');
      expect(await repository.getLocalDeviceName(), 'my-name');
    });

    test('updateLocalDeviceName updates adapter alias', () async {
      await repository.init();
      when(() => mockAdapter.setAlias('new-name')).thenAnswer((_) async {});

      await repository.updateLocalDeviceName('new-name');
      verify(() => mockAdapter.setAlias('new-name')).called(1);
    });
  });

  group('Device mapping & classification', () {
    Future<BluetoothDeviceType> typeOf({
      int deviceClass = 0,
      int appearance = 0,
      List<BlueZUUID> uuids = const [],
    }) async {
      final device = createMockDevice(
        name: 'Device',
        alias: '',
        address: 'AA:BB:CC:DD:EE:FF',
        deviceClass: deviceClass,
        uuids: uuids,
        connected: false,
        paired: true,
        appearance: appearance,
      );
      when(() => mockClient.devices).thenReturn([device]);

      await repository.init();
      final paired = await repository.getPairedDevices();
      return paired.single.type;
    }

    // Class of Device helper: major in bits 12-8, minor in bits 7-2.
    int cod(int major, int minor) => (major << 8) | (minor << 2);

    group('BLE appearance', () {
      const cases = {
        0x03C1: BluetoothDeviceType.keyboard,
        0x03C2: BluetoothDeviceType.mouse,
        0x03C3: BluetoothDeviceType.gamepad, // joystick
        0x03C4: BluetoothDeviceType.gamepad,
        0x00C0: BluetoothDeviceType.watch, // generic watch
        0x00C2: BluetoothDeviceType.watch, // smartwatch
        0x0941: BluetoothDeviceType.earbuds,
        0x0942: BluetoothDeviceType.headphones, // headset
        0x0943: BluetoothDeviceType.headphones,
        0x0841: BluetoothDeviceType.speaker,
        0x0040: BluetoothDeviceType.mobile,
        0x0080: BluetoothDeviceType.computer,
      };

      for (final entry in cases.entries) {
        test(
          'maps 0x${entry.key.toRadixString(16)} to ${entry.value.name}',
          () async {
            expect(await typeOf(appearance: entry.key), entry.value);
          },
        );
      }

      test('appearance wins over device class (earbuds)', () async {
        expect(
          await typeOf(appearance: 0x0941, deviceClass: cod(0x04, 0x01)),
          BluetoothDeviceType.earbuds,
        );
      });

      test('no appearance falls back to device class', () async {
        expect(
          await typeOf(deviceClass: cod(0x04, 0x01)),
          BluetoothDeviceType.headphones,
        );
      });

      test('unmapped appearance falls back to device class', () async {
        // HID digitizer tablet has no dedicated type.
        expect(await typeOf(appearance: 0x03C5), BluetoothDeviceType.unknown);
        expect(
          await typeOf(appearance: 0x03C5, deviceClass: cod(0x05, 0x10)),
          BluetoothDeviceType.keyboard,
        );
      });
    });

    group('classic device class', () {
      test('peripheral keyboard', () async {
        expect(
          await typeOf(deviceClass: cod(0x05, 0x10)),
          BluetoothDeviceType.keyboard,
        );
      });

      test('peripheral keyboard + pointing combo maps to keyboard', () async {
        expect(
          await typeOf(deviceClass: cod(0x05, 0x30)),
          BluetoothDeviceType.keyboard,
        );
      });

      test('peripheral mouse', () async {
        expect(
          await typeOf(deviceClass: cod(0x05, 0x20)),
          BluetoothDeviceType.mouse,
        );
      });

      test('peripheral joystick and gamepad', () async {
        expect(
          await typeOf(deviceClass: cod(0x05, 0x01)),
          BluetoothDeviceType.gamepad,
        );
        expect(
          await typeOf(deviceClass: cod(0x05, 0x02)),
          BluetoothDeviceType.gamepad,
        );
      });

      test('other peripheral stays unknown', () async {
        expect(
          await typeOf(deviceClass: cod(0x05, 0x05)),
          BluetoothDeviceType.unknown,
        );
      });

      test('wearable wristwatch', () async {
        expect(
          await typeOf(deviceClass: cod(0x07, 0x01)),
          BluetoothDeviceType.watch,
        );
      });
    });

    group('audio class vs advertised services', () {
      final audioSink = BlueZUUID.short(0x110B);
      final handsFree = BlueZUUID.short(0x111E);

      test('headset advertising Audio Sink maps to headphones', () async {
        expect(
          await typeOf(
            deviceClass: cod(0x04, 0x01),
            uuids: [audioSink, handsFree],
          ),
          BluetoothDeviceType.headphones,
        );
      });

      test('headphones advertising Audio Sink maps to headphones', () async {
        expect(
          await typeOf(deviceClass: cod(0x04, 0x06), uuids: [audioSink]),
          BluetoothDeviceType.headphones,
        );
      });

      test('loudspeaker advertising Audio Sink maps to speaker', () async {
        expect(
          await typeOf(deviceClass: cod(0x04, 0x05), uuids: [audioSink]),
          BluetoothDeviceType.speaker,
        );
      });

      test(
        'unspecified audio device with Audio Sink only is a speaker',
        () async {
          expect(
            await typeOf(deviceClass: cod(0x04, 0x00), uuids: [audioSink]),
            BluetoothDeviceType.speaker,
          );
        },
      );

      test('unspecified audio device with calls is headphones', () async {
        expect(
          await typeOf(
            deviceClass: cod(0x04, 0x00),
            uuids: [audioSink, handsFree],
          ),
          BluetoothDeviceType.headphones,
        );
      });
    });

    group('advertised services fallback', () {
      test('HID device advertising PnP is not a computer', () async {
        expect(
          await typeOf(
            uuids: [BlueZUUID.short(0x1812), BlueZUUID.short(0x1200)],
          ),
          BluetoothDeviceType.unknown,
        );
        expect(
          await typeOf(
            uuids: [BlueZUUID.short(0x1124), BlueZUUID.short(0x1200)],
          ),
          BluetoothDeviceType.unknown,
        );
      });

      test('PnP without HID still maps to computer', () async {
        expect(
          await typeOf(uuids: [BlueZUUID.short(0x1200)]),
          BluetoothDeviceType.computer,
        );
      });
    });

    test('maps deviceClass computer to computer type', () async {
      final mockDevice = createMockDevice(
        name: 'MyPC',
        alias: 'MyPC',
        address: '11:22:33:44:55:66',
        deviceClass: 0x01 << 8, // Computer
        uuids: [],
        connected: false,
        paired: true,
      );
      when(() => mockClient.devices).thenReturn([mockDevice]);

      await repository.init();
      final paired = await repository.getPairedDevices();

      expect(paired.length, 1);
      expect(paired.first.type, BluetoothDeviceType.computer);
    });

    test('maps deviceClass phone to mobile type', () async {
      final mockDevice = createMockDevice(
        name: 'MyPhone',
        alias: 'MyPhone',
        address: '11:22:33:44:55:66',
        deviceClass: 0x02 << 8, // Phone
        uuids: [],
        connected: false,
        paired: true,
      );
      when(() => mockClient.devices).thenReturn([mockDevice]);

      await repository.init();
      final paired = await repository.getPairedDevices();

      expect(paired.length, 1);
      expect(paired.first.type, BluetoothDeviceType.mobile);
    });

    test(
      'maps audio major class and speaker minor class to speaker type',
      () async {
        final mockDevice = createMockDevice(
          name: 'MySpeaker',
          alias: 'MySpeaker',
          address: '11:22:33:44:55:66',
          deviceClass: (0x04 << 8) | (0x05 << 2), // Audio Major, Speaker Minor
          uuids: [],
          connected: false,
          paired: true,
        );
        when(() => mockClient.devices).thenReturn([mockDevice]);

        await repository.init();
        final paired = await repository.getPairedDevices();

        expect(paired.length, 1);
        expect(paired.first.type, BluetoothDeviceType.speaker);
      },
    );

    test(
      'maps audio major class and headphones minor class to headphones type',
      () async {
        final mockDevice = createMockDevice(
          name: 'MyHeadphones',
          alias: 'MyHeadphones',
          address: '11:22:33:44:55:66',
          deviceClass:
              (0x04 << 8) | (0x01 << 2), // Audio Major, Wearable Headset Minor
          uuids: [],
          connected: false,
          paired: true,
        );
        when(() => mockClient.devices).thenReturn([mockDevice]);

        await repository.init();
        final paired = await repository.getPairedDevices();

        expect(paired.length, 1);
        expect(paired.first.type, BluetoothDeviceType.headphones);
      },
    );

    test(
      'ignores non-saved anonymous devices matching MAC address pattern',
      () async {
        final anonymousDevice = createMockDevice(
          name: '11:22:33:44:55:66',
          alias: '',
          address: '11:22:33:44:55:66',
          deviceClass: 0,
          uuids: [],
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
          deviceClass: 0,
          uuids: [],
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
          deviceClass: 0,
          uuids: [],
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
        deviceClass: 0x240404,
        uuids: [],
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

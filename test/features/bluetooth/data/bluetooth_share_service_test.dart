import 'dart:async';
import 'dart:io';

import 'package:dbus/dbus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mechanix_settings/features/bluetooth/data/bluetooth_share_service.dart';

const _name = 'org.mechanix.settings.BluetoothSend';

void main() {
  late DBusAddress address;
  late DBusClient caller;
  late String photo;
  late String notes;

  setUp(() async {
    final server = DBusServer();
    address = await server.listenAddress(
      DBusAddress.unix(dir: Directory.systemTemp),
    );
    addTearDown(server.close);
    caller = DBusClient(address);
    addTearDown(caller.close);

    final dir = Directory.systemTemp.createTempSync('bluetooth_share');
    addTearDown(() => dir.deleteSync(recursive: true));
    photo = (File('${dir.path}/my photo.jpg')..writeAsStringSync('x')).path;
    notes = (File('${dir.path}/notes.txt')..writeAsStringSync('x')).path;
  });

  /// Starts taking shares, as the bus would start the process.
  Future<BluetoothShareService> start({
    Duration initialShareTimeout = const Duration(seconds: 5),
  }) async {
    final service = (await BluetoothShareService.start(
      sessionBus: DBusClient(address),
      initialShareTimeout: initialShareTimeout,
    ))!;
    addTearDown(service.close);
    return service;
  }

  Future<void> call(String method, List<DBusValue> values) =>
      DBusRemoteObject(
        caller,
        name: _name,
        path: DBusObjectPath('/org/mechanix/settings/BluetoothSend'),
      ).callMethod(
        'org.freedesktop.Application',
        method,
        values,
        replySignature: DBusSignature(''),
      );

  final platformData = DBusDict.stringVariant({
    'activation-token': const DBusString('token'),
  });

  Future<void> open(List<String> paths) => call('Open', [
    DBusArray.string([for (final path in paths) Uri.file(path).toString()]),
    platformData,
  ]);

  test('Open gives the local files shared, and is answered', () async {
    final service = await start();

    await call('Open', [
      DBusArray.string([
        Uri.file(photo).toString(),
        Uri.file(notes).toString(),
        Uri.file(File(photo).parent.path).toString(),
        'https://example.com/a.jpg',
      ]),
      platformData,
    ]);

    expect(await service.initialFiles, [photo, notes]);
  });

  test('keeps its name, so later shares come to the same process', () async {
    final service = await start();
    final later = <List<String>>[];
    service.moreFiles.listen(later.add);

    await open([photo]);
    await call('Activate', [platformData]);
    await open([notes]);
    await open([notes, photo]);

    expect(await service.initialFiles, [photo]);
    expect(await caller.nameHasOwner(_name), isTrue);
    await pumpEventQueue();
    // The Activate call, with no files, is left out.
    expect(later, [
      [notes],
      [notes, photo],
    ]);
  });

  test('Activate gives no files', () async {
    final service = await start();

    await call('Activate', [platformData]);

    expect(await service.initialFiles, isEmpty);
  });

  test('is null when another process has the name', () async {
    await start();

    final bus = DBusClient(address);
    addTearDown(bus.close);
    expect(await BluetoothShareService.start(sessionBus: bus), isNull);
  });

  test('close releases the name and ends both getters', () async {
    final service = await start();
    final moreFiles = service.moreFiles.toList();

    await service.close();

    expect(await moreFiles, isEmpty);
    expect(await service.initialFiles, isNull);
    expect(await caller.nameHasOwner(_name), isFalse);
  });

  test('keeps waiting after a call with the wrong arguments', () async {
    final service = await start();

    await expectLater(
      call('Open', [const DBusString('file:///a')]),
      throwsA(isA<DBusInvalidArgsException>()),
    );
    await open([photo]);

    expect(await service.initialFiles, [photo]);
  });

  test('answers a share with a file URI it cannot convert', () async {
    final service = await start();
    // A host, so it is not a local path: converting it throws.
    const remote = 'file://host/a.jpg';
    Future<void> openUris(List<String> uris) => call('Open', [
      DBusArray.string(uris),
      platformData,
    ]).timeout(const Duration(seconds: 2));

    await openUris([remote, Uri.file(photo).toString()]);
    expect(await service.initialFiles, [photo]);

    await expectLater(
      openUris([remote]),
      throwsA(isA<DBusInvalidArgsException>()),
    );
  });

  test('takes a file URI naming localhost as a local file', () async {
    final service = await start();

    await call('Open', [
      DBusArray.string(['file://localhost${Uri.file(photo).path}']),
      platformData,
    ]);

    expect(await service.initialFiles, [photo]);
  });

  /// An Open of a web page and a folder: nothing it can send.
  Future<void> openNothingLocal() => call('Open', [
    DBusArray.string([
      'https://example.com/a.jpg',
      Uri.file(File(photo).parent.path).toString(),
    ]),
    platformData,
  ]);

  test('refuses a first Open with no local files, and gives null', () async {
    final service = await start();

    await expectLater(
      openNothingLocal(),
      throwsA(isA<DBusInvalidArgsException>()),
    );

    expect(await service.initialFiles, isNull);
  });

  test('the rejection reaches the caller when closed at once', () async {
    final service = await start();
    // As main does: close, and exit, as soon as the first share is rejected.
    unawaited(service.initialFiles.then((_) => service.close()));

    await expectLater(
      openNothingLocal(),
      throwsA(isA<DBusInvalidArgsException>()),
    );
  });

  test('refuses a later Open with no local files, and leaves it out', () async {
    final service = await start();
    final later = <List<String>>[];
    service.moreFiles.listen(later.add);
    await open([photo]);

    await expectLater(
      openNothingLocal(),
      throwsA(isA<DBusInvalidArgsException>()),
    );
    await open([notes]);

    expect(await service.initialFiles, [photo]);
    await pumpEventQueue();
    expect(later, [
      [notes],
    ]);
  });

  test('gives no first files if no call comes in time', () async {
    final service = await start(initialShareTimeout: Duration.zero);
    final later = <List<String>>[];
    service.moreFiles.listen(later.add);

    expect(await service.initialFiles, isEmpty);

    await open([photo]);
    await pumpEventQueue();
    expect(later, [
      [photo],
    ]);
  });
}

import 'dart:async';
import 'dart:io';

import 'package:dbus/dbus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/file_transfer.dart';
import 'package:mechanix_settings/features/bluetooth/data/repositories/bluetooth_transfer_repository_impl.dart';

const _transferInterface = 'org.bluez.obex.Transfer1';

/// A fake obexd: `org.bluez.obex` with Client1, ObjectPush1 and Transfer1.
class FakeObexd extends DBusClient {
  FakeObexd(super.address);

  bool failCreateSession = false;

  /// Runs each transfer before SendFile replies instead of after it.
  bool runBeforeReply = false;
  final createdSessions = <String>[];
  final sessionOptions = <Map<String, DBusValue>>[];
  final removedSessions = <String>[];
  final sentFiles = <String>[];
  final cancelledTransfers = <String>[];

  /// Runs each transfer once SendFile has replied. By default it is sent.
  Future<void> Function(FakeTransfer transfer) runTransfer = (transfer) async {
    await transfer.emit(status: 'active', transferred: 0);
    await transfer.emit(transferred: transfer.size ~/ 2);
    await transfer.emit(status: 'complete', transferred: transfer.size);
  };

  Future<void> start() async {
    await requestName('org.bluez.obex');
    await registerObject(_FakeClient(this));
  }
}

class _FakeClient extends DBusObject {
  final FakeObexd obexd;
  int _sessions = 0;

  _FakeClient(this.obexd) : super(DBusObjectPath('/org/bluez/obex'));

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall call) async {
    if (call.interface != 'org.bluez.obex.Client1') {
      return DBusMethodErrorResponse.unknownInterface();
    }
    switch (call.name) {
      case 'CreateSession':
        if (obexd.failCreateSession) {
          return DBusMethodErrorResponse('org.bluez.obex.Error.Failed', [
            const DBusString('Unable to connect'),
          ]);
        }
        final path = '/org/bluez/obex/client/session${_sessions++}';
        await obexd.registerObject(_FakeSession(obexd, DBusObjectPath(path)));
        obexd.createdSessions.add(call.values[0].asString());
        obexd.sessionOptions.add(call.values[1].asStringVariantDict());
        return DBusMethodSuccessResponse([DBusObjectPath(path)]);
      case 'RemoveSession':
        obexd.removedSessions.add(call.values[0].asObjectPath().value);
        return DBusMethodSuccessResponse();
      default:
        return DBusMethodErrorResponse.unknownMethod();
    }
  }
}

class _FakeSession extends DBusObject {
  final FakeObexd obexd;
  int _transfers = 0;

  _FakeSession(this.obexd, super.path);

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall call) async {
    if (call.interface != 'org.bluez.obex.ObjectPush1' ||
        call.name != 'SendFile') {
      return DBusMethodErrorResponse.unknownMethod();
    }
    final file = call.values[0].asString();
    if (file.startsWith('/missing')) {
      return DBusMethodErrorResponse('org.bluez.obex.Error.Failed', [
        const DBusString('No such file'),
      ]);
    }
    obexd.sentFiles.add(file);

    final transfer = FakeTransfer(
      obexd,
      DBusObjectPath('${path.value}/transfer${_transfers++}'),
    );
    await obexd.registerObject(transfer);
    if (obexd.runBeforeReply) {
      await obexd.runTransfer(transfer);
    } else {
      // Run it after the reply, as obexd does.
      Timer.run(() => obexd.runTransfer(transfer));
    }

    return DBusMethodSuccessResponse([
      transfer.path,
      DBusDict.stringVariant({
        'Status': const DBusString('queued'),
        'Size': DBusUint64(transfer.size),
      }),
    ]);
  }
}

class FakeTransfer extends DBusObject {
  final FakeObexd obexd;
  final int size = 1000;

  FakeTransfer(this.obexd, super.path);

  Future<void> emit({String? status, int? transferred}) {
    return emitPropertiesChanged(
      _transferInterface,
      changedProperties: {
        if (status != null) 'Status': DBusString(status),
        if (transferred != null) 'Transferred': DBusUint64(transferred),
      },
    );
  }

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall call) async {
    if (call.interface == _transferInterface && call.name == 'Cancel') {
      obexd.cancelledTransfers.add(path.value);
      await emit(status: 'error');
      return DBusMethodSuccessResponse();
    }
    return DBusMethodErrorResponse.unknownMethod();
  }
}

void main() {
  const address = 'AA:BB:CC:DD:EE:FF';
  late FakeObexd obexd;
  late BluetoothTransferRepositoryImpl repository;

  setUp(() async {
    final server = DBusServer();
    final clientAddress = await server.listenAddress(
      DBusAddress.unix(dir: Directory.systemTemp),
    );
    addTearDown(server.close);

    obexd = FakeObexd(clientAddress);
    await obexd.start();
    addTearDown(obexd.close);

    final bus = DBusClient(clientAddress);
    addTearDown(bus.close);
    repository = BluetoothTransferRepositoryImpl(bus: bus);
  });

  test('sends each file in order and reports its progress', () async {
    final updates = await repository.sendFiles(address, [
      '/home/u/a.jpg',
      '/home/u/b.pdf',
    ]).toList();

    expect(obexd.createdSessions, [address]);
    expect(obexd.sentFiles, ['/home/u/a.jpg', '/home/u/b.pdf']);
    expect(obexd.removedSessions, ['/org/bluez/obex/client/session0']);

    expect(updates.where((u) => u.status == FileTransferStatus.sent).toList(), [
      const FileTransferProgress(
        fileIndex: 0,
        fileName: 'a.jpg',
        transferred: 1000,
        size: 1000,
        status: FileTransferStatus.sent,
      ),
      const FileTransferProgress(
        fileIndex: 1,
        fileName: 'b.pdf',
        transferred: 1000,
        size: 1000,
        status: FileTransferStatus.sent,
      ),
    ]);
    expect(
      updates.map((u) => u.transferred).where((t) => t == 500),
      hasLength(2),
      reason: 'the half-way progress of each file is reported',
    );
  });

  test('sends from the adapter given as the source', () async {
    await repository.sendFiles(address, [
      '/home/u/a.jpg',
    ], source: '00:1A:7D:DA:71:13').toList();
    await repository.sendFiles(address, ['/home/u/a.jpg']).toList();

    expect(obexd.sessionOptions, [
      {
        'Target': const DBusString('opp'),
        'Source': const DBusString('00:1A:7D:DA:71:13'),
      },
      {'Target': const DBusString('opp')},
    ]);
  });

  test('keeps a result that arrives before SendFile replies', () async {
    obexd.runBeforeReply = true;

    final updates = await repository
        .sendFiles(address, ['/home/u/a.jpg', '/home/u/b.pdf'])
        .toList()
        .timeout(const Duration(seconds: 5));

    expect(obexd.sentFiles, ['/home/u/a.jpg', '/home/u/b.pdf']);
    expect(updates.last.fileIndex, 1);
    expect(updates.last.status, FileTransferStatus.sent);
    expect(updates.last.transferred, 1000);
  });

  test('stops after a file the receiver declines', () async {
    obexd.runTransfer = (transfer) => transfer.emit(status: 'error');

    final updates = await repository.sendFiles(address, [
      '/home/u/a.jpg',
      '/home/u/b.pdf',
    ]).toList();

    expect(obexd.sentFiles, ['/home/u/a.jpg']);
    expect(updates.last.fileIndex, 0);
    expect(updates.last.status, FileTransferStatus.failed);
    expect(updates.last.failure, FileTransferFailure.declinedOrLost);
    expect(obexd.removedSessions, hasLength(1));
  });

  test('carries on from the file that failed, in a new session', () async {
    obexd.runTransfer = (transfer) => transfer.emit(status: 'error');
    const files = ['/home/u/a.jpg', '/home/u/b.pdf', '/home/u/c.png'];
    await repository.sendFiles(address, files, from: 1).toList();

    obexd.runTransfer = (transfer) => transfer.emit(status: 'complete');
    final updates = await repository
        .sendFiles(address, files, from: 1)
        .toList();

    expect(obexd.sentFiles, [
      '/home/u/b.pdf',
      '/home/u/b.pdf',
      '/home/u/c.png',
    ]);
    expect(obexd.createdSessions, hasLength(2));
    expect(
      updates
          .where((u) => u.status == FileTransferStatus.sent)
          .map((u) => u.fileIndex),
      [1, 2],
    );
  });

  test('reports a file obexd refuses as failed', () async {
    final updates = await repository.sendFiles(address, [
      '/missing/a.jpg',
      '/home/u/b.pdf',
    ]).toList();

    expect(updates, [
      const FileTransferProgress(
        fileIndex: 0,
        fileName: 'a.jpg',
        transferred: 0,
        size: 0,
        status: FileTransferStatus.failed,
        failure: FileTransferFailure.declinedOrLost,
      ),
    ]);
    expect(obexd.sentFiles, isEmpty);
    expect(obexd.removedSessions, hasLength(1));
  });

  test('ends with an error when the device cannot be reached', () async {
    obexd.failCreateSession = true;

    await expectLater(
      repository.sendFiles(address, ['/home/u/a.jpg']),
      emitsError(isA<DBusMethodResponseException>()),
    );
    expect(obexd.sentFiles, isEmpty);
  });

  test('fails the file being sent when obexd stops', () async {
    obexd.runTransfer = (transfer) async {
      await transfer.emit(status: 'active', transferred: 10);
      await obexd.close();
    };

    final updates = await repository
        .sendFiles(address, ['/home/u/a.jpg', '/home/u/b.pdf'])
        .toList()
        .timeout(const Duration(seconds: 5));

    expect(obexd.sentFiles, ['/home/u/a.jpg']);
    expect(updates.last.fileIndex, 0);
    expect(updates.last.status, FileTransferStatus.failed);
    expect(updates.last.failure, FileTransferFailure.serviceStopped);
  });

  test('cancel stops the file being sent and the rest', () async {
    // The transfer starts and then waits, as a large file would.
    obexd.runTransfer = (transfer) =>
        transfer.emit(status: 'active', transferred: 10);

    final updates = <FileTransferProgress>[];
    final done = Completer<void>();
    repository.sendFiles(address, ['/home/u/a.jpg', '/home/u/b.pdf']).listen((
      update,
    ) {
      updates.add(update);
      if (update.transferred == 10) repository.cancel();
    }, onDone: done.complete);
    await done.future;

    expect(obexd.cancelledTransfers, [
      '/org/bluez/obex/client/session0/transfer0',
    ]);
    expect(obexd.sentFiles, ['/home/u/a.jpg']);
    expect(updates.last.status, FileTransferStatus.failed);
    expect(updates.last.failure, FileTransferFailure.cancelled);
    expect(obexd.removedSessions, hasLength(1));
  });
}

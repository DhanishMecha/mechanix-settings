import 'dart:async';

import 'package:dbus/dbus.dart';
import 'package:mechanix_settings/core/utils/app_logger.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/file_transfer.dart';
import 'package:mechanix_settings/features/bluetooth/data/repositories/bluetooth_transfer_repository.dart';

/// Sends files through obexd: BlueZ's OBEX service, `org.bluez.obex` on the
/// session bus. The bus starts obexd when it is first called.
class BluetoothTransferRepositoryImpl implements BluetoothTransferRepository {
  static const _service = 'org.bluez.obex';
  static const _clientInterface = 'org.bluez.obex.Client1';
  static const _objectPushInterface = 'org.bluez.obex.ObjectPush1';
  static const _transferInterface = 'org.bluez.obex.Transfer1';
  static final _clientPath = DBusObjectPath('/org/bluez/obex');

  final DBusClient? _injectedBus;

  /// Session bus owned by this repository (null when a bus is injected).
  DBusClient? _ownBus;

  /// The file being sent, while there is one.
  _Transfer? _transfer;

  /// Changes that arrived before [_transfer] was set, by transfer path.
  final _earlyChanges = <String, Map<String, DBusValue>>{};
  bool _cancelled = false;

  /// [bus] is injectable for tests; without it the session bus is used.
  BluetoothTransferRepositoryImpl({DBusClient? bus}) : _injectedBus = bus;

  DBusClient get _bus => _injectedBus ?? (_ownBus ??= DBusClient.session());

  @override
  Stream<FileTransferProgress> sendFiles(
    String address,
    List<String> paths, {
    int from = 0,
    String? source,
  }) {
    final controller = StreamController<FileTransferProgress>();
    controller.onListen = () async {
      try {
        await _send(address, paths, from, source, controller.add);
      } catch (e, stack) {
        AppLogger.e('Failed to send files over bluetooth: $e', stack: stack);
        controller.addError(e, stack);
      } finally {
        await controller.close();
      }
    };
    return controller.stream;
  }

  Future<void> _send(
    String address,
    List<String> paths,
    int from,
    String? source,
    void Function(FileTransferProgress) report,
  ) async {
    _cancelled = false;

    // Subscribe before the first SendFile, and keep what arrives before its
    // reply is handled, so no change of a transfer is missed.
    final changes =
        DBusSignalStream(
          _bus,
          sender: _service,
          interface: 'org.freedesktop.DBus.Properties',
          name: 'PropertiesChanged',
          pathNamespace: _clientPath,
        ).listen((signal) {
          final changed = DBusPropertiesChangedSignal(signal);
          if (changed.propertiesInterface != _transferInterface) return;

          final transfer = _transfer;
          if (transfer == null) {
            (_earlyChanges[signal.path.value] ??= {}).addAll(
              changed.changedProperties,
            );
          } else if (signal.path == transfer.path) {
            transfer.update(changed.changedProperties);
          }
        });

    // If obexd stops, the transfer it was running never reports its end.
    final obexdStops = _bus.nameOwnerChanged
        .where((event) => event.name == _service && event.oldOwner != null)
        .listen((_) {
          AppLogger.e('obexd stopped during a bluetooth send');
          _transfer?.finish(FileTransferFailure.serviceStopped);
        });

    try {
      final client = DBusRemoteObject(_bus, name: _service, path: _clientPath);
      final created = await client.callMethod(
        _clientInterface,
        'CreateSession',
        [
          DBusString(address),
          DBusDict.stringVariant({
            'Target': const DBusString('opp'),
            if (source != null) 'Source': DBusString(source),
          }),
        ],
        replySignature: DBusSignature('o'),
      );
      final session = created.values.first.asObjectPath();
      AppLogger.i('Bluetooth send session opened with $address');

      try {
        await _sendEach(session, paths, from, report);
      } finally {
        await _removeSession(client, session);
      }
    } finally {
      await changes.cancel();
      await obexdStops.cancel();
    }
  }

  Future<void> _sendEach(
    DBusObjectPath session,
    List<String> paths,
    int from,
    void Function(FileTransferProgress) report,
  ) async {
    final push = DBusRemoteObject(_bus, name: _service, path: session);

    for (var i = from; i < paths.length && !_cancelled; i++) {
      final fileName = paths[i].split('/').last;
      FileTransferProgress progress(
        FileTransferStatus status, {
        _Transfer? transfer,
        FileTransferFailure? failure,
      }) => FileTransferProgress(
        fileIndex: i,
        fileName: fileName,
        transferred: transfer?.transferred ?? 0,
        size: transfer?.size ?? 0,
        status: status,
        // obexd ends a cancelled transfer with the same error as a failed one.
        failure: failure != null && _cancelled
            ? FileTransferFailure.cancelled
            : failure,
      );

      _earlyChanges.clear();
      final DBusMethodSuccessResponse sent;
      try {
        sent = await push.callMethod(_objectPushInterface, 'SendFile', [
          DBusString(paths[i]),
        ], replySignature: DBusSignature('oa{sv}'));
      } on DBusMethodResponseException catch (e) {
        AppLogger.e('obexd refused to send $fileName: $e');
        final failure = e.errorName == 'org.freedesktop.DBus.Error.NoReply'
            ? FileTransferFailure.serviceStopped
            : FileTransferFailure.declinedOrLost;
        report(progress(FileTransferStatus.failed, failure: failure));
        return;
      }

      final path = sent.values[0].asObjectPath();
      late final _Transfer transfer;
      transfer = _Transfer(
        path,
        {
          ...sent.values[1].asStringVariantDict(),
          ...?_earlyChanges[path.value],
        },
        onProgress: () =>
            report(progress(FileTransferStatus.sending, transfer: transfer)),
      );
      _transfer = transfer;
      report(progress(FileTransferStatus.sending, transfer: transfer));

      // cancel() came while obexd was answering SendFile.
      if (_cancelled) await cancel();

      final failure = await transfer.done;
      _transfer = null;
      AppLogger.i('Bluetooth send of $fileName ended, failure=$failure');

      if (failure != null) {
        report(
          progress(
            FileTransferStatus.failed,
            transfer: transfer,
            failure: failure,
          ),
        );
        return;
      }
      report(progress(FileTransferStatus.sent, transfer: transfer));
    }
  }

  Future<void> _removeSession(
    DBusRemoteObject client,
    DBusObjectPath session,
  ) async {
    try {
      await client.callMethod(_clientInterface, 'RemoveSession', [
        session,
      ], replySignature: DBusSignature(''));
    } catch (e, stack) {
      AppLogger.e('Failed to remove bluetooth send session: $e', stack: stack);
    }
  }

  @override
  Future<void> cancel() async {
    _cancelled = true;

    final transfer = _transfer;
    if (transfer == null) return;

    try {
      await DBusRemoteObject(
        _bus,
        name: _service,
        path: transfer.path,
      ).callMethod(
        _transferInterface,
        'Cancel',
        [],
        replySignature: DBusSignature(''),
      );
    } catch (e, stack) {
      AppLogger.e('Failed to cancel bluetooth transfer: $e', stack: stack);
    } finally {
      transfer.finish(FileTransferFailure.cancelled);
    }
  }

  @override
  Future<void> close() async {
    await _ownBus?.close();
    _ownBus = null;
  }
}

/// One `org.bluez.obex.Transfer1`: its progress, and whether it was sent.
class _Transfer {
  final DBusObjectPath path;
  final void Function() onProgress;
  final _done = Completer<FileTransferFailure?>();
  int size = 0;
  int transferred = 0;

  _Transfer(
    this.path,
    Map<String, DBusValue> properties, {
    required this.onProgress,
  }) {
    _apply(properties);
  }

  /// Completes with null once the file is sent, otherwise with why it was not.
  Future<FileTransferFailure?> get done => _done.future;

  void update(Map<String, DBusValue> properties) {
    _apply(properties);
    if (!_done.isCompleted) onProgress();
  }

  void _apply(Map<String, DBusValue> properties) {
    final size = properties['Size'];
    if (size is DBusUint64) this.size = size.value;

    final transferred = properties['Transferred'];
    if (transferred is DBusUint64) this.transferred = transferred.value;

    final status = properties['Status'];
    if (status is DBusString) {
      switch (status.value) {
        case 'complete':
          finish(null);
        case 'error':
          finish(FileTransferFailure.declinedOrLost);
      }
    }
  }

  void finish(FileTransferFailure? failure) {
    if (!_done.isCompleted) _done.complete(failure);
  }
}

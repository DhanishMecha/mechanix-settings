import 'dart:async';

import 'package:dbus/dbus.dart';
import 'package:flutter/foundation.dart' show protected;
import 'package:mechanix_settings/core/utils/app_logger.dart';
import 'package:mechanix_settings/features/bluetooth/data/bluetooth_send_args.dart';

/// Must match the D-Bus service file and the desktop entry file name.
const _busName = 'org.mechanix.settings.BluetoothSend';
const _objectPath = '/org/mechanix/settings/BluetoothSend';
const _interface = 'org.freedesktop.Application';

/// Receives files other apps share to Bluetooth via
/// `org.freedesktop.Application.Open`. The session bus starts Settings for the
/// first share; later shares reach the same window.
class BluetoothShareService extends DBusObject {
  BluetoothShareService._(this._bus) : super(DBusObjectPath(_objectPath));

  final DBusClient _bus;
  late final Timer _initialShareTimer;
  final _initialFiles = Completer<List<String>?>();
  final _moreFiles = StreamController<List<String>>();

  /// Takes ownership of [sessionBus]. Returns `null`, and closes the bus, if
  /// another process already owns the name; otherwise [close] closes it.
  static Future<BluetoothShareService?> start({
    DBusClient? sessionBus,
    Duration initialShareTimeout = const Duration(seconds: 5),
  }) async {
    final bus = sessionBus ?? DBusClient.session();
    final service = BluetoothShareService._(bus);

    // Before claiming the name: the bus delivers the pending share right away.
    await bus.registerObject(service);
    final reply = await bus.requestName(
      _busName,
      flags: {DBusRequestNameFlag.doNotQueue},
    );
    if (reply != DBusRequestNameReply.primaryOwner) {
      AppLogger.e('Not receiving shared files: $_busName is already taken');
      await bus.close();
      return null;
    }

    service._initialShareTimer = Timer(
      initialShareTimeout,
      () => service._setInitialFiles(const []),
    );
    return service;
  }

  /// Closes the bus, which releases the name, and ends [moreFiles]. If no
  /// share came yet, [initialFiles] gives `null`.
  Future<void> close() async {
    _initialShareTimer.cancel();
    // The bus first, so no share arrives after the stream ends.
    await _bus.close();
    _setInitialFiles(null);
    // Not awaited: it completes only once a listener has seen the stream end.
    unawaited(_moreFiles.close());
  }

  /// Empty after `Activate` or a timeout; `null` if the first share was
  /// rejected, or [close] came first.
  Future<List<String>?> get initialFiles => _initialFiles.future;

  Stream<List<String>> get moreFiles => _moreFiles.stream;

  @override
  @protected
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall methodCall) async {
    if (methodCall.interface != _interface) {
      return DBusMethodErrorResponse.unknownInterface();
    }

    return switch (methodCall.name) {
      'Open' when methodCall.signature == DBusSignature('asa{sv}') =>
        _handleOpen(methodCall.values[0].asStringArray()),
      'Activate' when methodCall.signature == DBusSignature('a{sv}') =>
        _handleActivate(),
      'Open' || 'Activate' => DBusMethodErrorResponse.invalidArgs(),
      _ => DBusMethodErrorResponse.unknownMethod(),
    };
  }

  /// Rejects a share with nothing to send, so the caller can report it.
  DBusMethodResponse _handleOpen(Iterable<String> uris) {
    final files = _sendableFiles(uris);
    if (files.isEmpty) {
      _setInitialFiles(null);
      return DBusMethodErrorResponse.invalidArgs('No local files to send');
    }

    if (_initialFiles.isCompleted) {
      _moreFiles.add(files);
    } else {
      _setInitialFiles(files);
    }
    return DBusMethodSuccessResponse();
  }

  DBusMethodResponse _handleActivate() {
    _setInitialFiles(const []);
    return DBusMethodSuccessResponse();
  }

  void _setInitialFiles(List<String>? files) {
    if (!_initialFiles.isCompleted) _initialFiles.complete(files);
  }

  static List<String> _sendableFiles(Iterable<String> uris) =>
      regularFiles([for (final uri in uris) ?_localPath(uri)]);

  /// Null unless [uri] is a local `file://` path. One with a host would
  /// otherwise throw and leave the caller without a reply.
  static String? _localPath(String uri) {
    final parsed = Uri.tryParse(uri);
    if (parsed == null || !parsed.isScheme('file')) return null;
    // `localhost` names this machine, like an empty host.
    final local = parsed.host == 'localhost'
        ? parsed.replace(host: '')
        : parsed;
    try {
      return local.toFilePath();
    } on UnsupportedError catch (e) {
      AppLogger.e('Not sending "$uri": $e');
      return null;
    }
  }

  @override
  @protected
  List<DBusIntrospectInterface> introspect() => [
    DBusIntrospectInterface(
      _interface,
      methods: [
        DBusIntrospectMethod('Activate', args: [_platformData]),
        DBusIntrospectMethod(
          'Open',
          args: [_inputArgument('uris', 'as'), _platformData],
        ),
      ],
    ),
  ];

  static final _platformData = _inputArgument('platform_data', 'a{sv}');

  static DBusIntrospectArgument _inputArgument(String name, String type) =>
      DBusIntrospectArgument(
        DBusSignature(type),
        DBusArgumentDirection.in_,
        name: name,
      );
}

import 'dart:io';

import 'package:mechanix_settings/core/utils/app_logger.dart';

/// The files to send if [args] are `--bluetooth-send <path>...`, otherwise
/// null.
///
/// Keeps the regular files, as absolute paths: obexd cannot send a folder, and
/// resolves relative paths against its own directory.
List<String>? bluetoothSendFiles(List<String> args) {
  if (args.isEmpty || args.first != '--bluetooth-send') return null;

  final files = <String>[];
  for (final path in args.skip(1)) {
    if (FileSystemEntity.isFileSync(path)) {
      files.add(File(path).absolute.path);
    } else {
      AppLogger.e('Not sending "$path": not a file');
    }
  }
  return files;
}

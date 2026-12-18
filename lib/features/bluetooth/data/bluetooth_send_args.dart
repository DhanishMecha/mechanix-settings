import 'dart:io';

import 'package:mechanix_settings/core/utils/app_logger.dart';

/// The files to send if [args] are `--bluetooth-send <path>...`, otherwise
/// null. Empty with no paths, as when the send desktop entry is opened without
/// files: its window carries that entry's name, so it shows the send screen.
///
/// Keeps the regular files, as absolute paths: obexd cannot send a folder, and
/// resolves relative paths against its own directory.
List<String>? bluetoothSendFiles(List<String> args) {
  if (args.firstOrNull != '--bluetooth-send') return null;

  return regularFiles(args.skip(1));
}

/// The regular files among [paths], as absolute paths.
List<String> regularFiles(Iterable<String> paths) {
  final files = <String>[];
  for (final path in paths) {
    if (FileSystemEntity.isFileSync(path)) {
      files.add(File(path).absolute.path);
    } else {
      AppLogger.e('Not sending "$path": not a file');
    }
  }
  return files;
}

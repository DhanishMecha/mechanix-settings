import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mechanix_settings/features/bluetooth/data/bluetooth_send_args.dart';

void main() {
  late Directory dir;
  late String photo;
  late String notes;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('bluetooth_send_args');
    addTearDown(() => dir.deleteSync(recursive: true));
    photo = (File('${dir.path}/photo.jpg')..writeAsStringSync('x')).path;
    notes = (File(
      '${dir.path}/my notes, 1=2.txt',
    )..writeAsStringSync('x')).path;
  });

  test('is null without the option', () {
    expect(bluetoothSendFiles([]), isNull);
    expect(bluetoothSendFiles([photo]), isNull);
  });

  test('is empty with the option but no files', () {
    expect(bluetoothSendFiles(['--bluetooth-send']), isEmpty);
  });

  test('takes one or many files, whatever is in their names', () {
    expect(bluetoothSendFiles(['--bluetooth-send', photo]), [photo]);
    expect(bluetoothSendFiles(['--bluetooth-send', notes, photo]), [
      notes,
      photo,
    ]);
  });

  test('makes relative paths absolute', () {
    final previous = Directory.current;
    addTearDown(() => Directory.current = previous);
    Directory.current = dir;

    expect(bluetoothSendFiles(['--bluetooth-send', 'photo.jpg']), [
      '${Directory.current.path}/photo.jpg',
    ]);
  });

  test('skips folders and missing files', () {
    expect(
      bluetoothSendFiles([
        '--bluetooth-send',
        dir.path,
        '${dir.path}/missing.jpg',
        photo,
      ]),
      [photo],
    );
    expect(bluetoothSendFiles(['--bluetooth-send', dir.path]), isEmpty);
  });
}

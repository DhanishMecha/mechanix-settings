import 'package:mechanix_settings/features/bluetooth/data/models/file_transfer.dart';

abstract class BluetoothTransferRepository {
  /// Sends [paths] to the device at [address] over OBEX Object Push, one
  /// file after another, and reports each file's progress.
  ///
  /// Stops after the first file that fails. The stream ends with an error if
  /// the device cannot be reached.
  Stream<FileTransferProgress> sendFiles(String address, List<String> paths);

  /// Stops the send that is running, if any.
  Future<void> cancel();

  Future<void> close();
}

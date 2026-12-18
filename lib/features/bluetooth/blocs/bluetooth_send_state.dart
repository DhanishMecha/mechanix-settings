import 'package:equatable/equatable.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/bluetooth_device.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/file_transfer.dart';

enum BluetoothSendStatus { choosingDevice, sending, finished }

enum BluetoothSendError {
  /// The device could not be reached.
  connectFailed,

  /// A file was declined or failed part way: the files after it were not sent.
  fileFailed,
}

class BluetoothSendState extends Equatable {
  /// Absolute paths of the files to send.
  final List<String> files;
  final BluetoothSendStatus status;
  final BluetoothDevice? device;

  /// The file being sent, or the last one that was.
  final FileTransferProgress? progress;
  final int sentCount;
  final BluetoothSendError? error;

  const BluetoothSendState({
    required this.files,
    this.status = BluetoothSendStatus.choosingDevice,
    this.device,
    this.progress,
    this.sentCount = 0,
    this.error,
  });

  BluetoothSendState copyWith({
    List<String>? files,
    BluetoothSendStatus? status,
    BluetoothDevice? device,
    FileTransferProgress? progress,
    int? sentCount,
    BluetoothSendError? error,
  }) {
    return BluetoothSendState(
      files: files ?? this.files,
      status: status ?? this.status,
      device: device ?? this.device,
      progress: progress ?? this.progress,
      sentCount: sentCount ?? this.sentCount,
      error: error ?? this.error,
    );
  }

  @override
  List<Object?> get props => [
    files,
    status,
    device,
    progress,
    sentCount,
    error,
  ];
}

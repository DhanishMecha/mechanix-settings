import 'package:equatable/equatable.dart';

enum FileTransferStatus { sending, sent, failed }

enum FileTransferFailure {
  /// The receiver declined the file, or the connection was lost. obexd does
  /// not say which. Also used when obexd refuses to start the transfer.
  declinedOrLost,

  /// obexd stopped during the send.
  serviceStopped,

  cancelled,
}

/// Where one file of a Bluetooth send is: [fileIndex] counts from 0 in the
/// list of files given to the send.
class FileTransferProgress extends Equatable {
  final int fileIndex;
  final String fileName;
  final int transferred;
  final int size;
  final FileTransferStatus status;

  /// Why the file was not sent, when [status] is failed.
  final FileTransferFailure? failure;

  const FileTransferProgress({
    required this.fileIndex,
    required this.fileName,
    required this.transferred,
    required this.size,
    required this.status,
    this.failure,
  });

  @override
  List<Object?> get props => [
    fileIndex,
    fileName,
    transferred,
    size,
    status,
    failure,
  ];
}

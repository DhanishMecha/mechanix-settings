import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/features/bluetooth/blocs/bluetooth_send_event.dart';
import 'package:mechanix_settings/features/bluetooth/blocs/bluetooth_send_state.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/bluetooth_device.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/file_transfer.dart';
import 'package:mechanix_settings/features/bluetooth/data/repositories/bluetooth_transfer_repository.dart';

export 'bluetooth_send_event.dart';
export 'bluetooth_send_state.dart';

/// Sends the files another app shared, to the device the user chooses.
class BluetoothSendBloc extends Bloc<BluetoothSendEvent, BluetoothSendState> {
  final BluetoothTransferRepository _repository;

  BluetoothSendBloc(this._repository, {required List<String> files})
    : super(BluetoothSendState(files: files)) {
    on<SendFilesToDevice>(_onSendFilesToDevice);
    on<RetrySendingFiles>(_onRetrySendingFiles);
    on<CancelSendingFiles>((event, emit) => _repository.cancel());
  }

  Future<void> _onSendFilesToDevice(
    SendFilesToDevice event,
    Emitter<BluetoothSendState> emit,
  ) async {
    if (state.status != BluetoothSendStatus.choosingDevice) return;

    emit(
      state.copyWith(status: BluetoothSendStatus.sending, device: event.device),
    );
    await _send(event.device, emit);
  }

  Future<void> _onRetrySendingFiles(
    RetrySendingFiles event,
    Emitter<BluetoothSendState> emit,
  ) async {
    final device = state.device;
    if (state.status != BluetoothSendStatus.finished ||
        state.error == null ||
        device == null) {
      return;
    }

    // A new state rather than copyWith, which cannot clear the last error.
    emit(
      BluetoothSendState(
        files: state.files,
        status: BluetoothSendStatus.sending,
        device: device,
        sentCount: state.sentCount,
      ),
    );
    await _send(device, emit);
  }

  /// Sends the files that have not been sent yet.
  Future<void> _send(
    BluetoothDevice device,
    Emitter<BluetoothSendState> emit,
  ) async {
    await emit.onEach<FileTransferProgress>(
      _repository.sendFiles(
        device.macAddress,
        state.files,
        from: state.sentCount,
      ),
      onData: (progress) => emit(
        state.copyWith(
          progress: progress,
          sentCount: progress.status == FileTransferStatus.sent
              ? state.sentCount + 1
              : null,
          error: progress.status == FileTransferStatus.failed
              ? BluetoothSendError.fileFailed
              : null,
        ),
      ),
      // The repository has logged it.
      onError: (_, _) =>
          emit(state.copyWith(error: BluetoothSendError.connectFailed)),
    );

    emit(state.copyWith(status: BluetoothSendStatus.finished));
  }

  @override
  Future<void> close() async {
    await _repository.close();
    return super.close();
  }
}

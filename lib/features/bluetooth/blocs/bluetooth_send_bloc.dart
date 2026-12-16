import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/features/bluetooth/blocs/bluetooth_send_event.dart';
import 'package:mechanix_settings/features/bluetooth/blocs/bluetooth_send_state.dart';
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

    await emit.onEach<FileTransferProgress>(
      _repository.sendFiles(event.device.macAddress, state.files),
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

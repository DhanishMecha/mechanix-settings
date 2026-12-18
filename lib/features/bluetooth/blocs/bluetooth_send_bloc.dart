import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/features/bluetooth/blocs/bluetooth_send_event.dart';
import 'package:mechanix_settings/features/bluetooth/blocs/bluetooth_send_state.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/bluetooth_device.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/file_transfer.dart';
import 'package:mechanix_settings/features/bluetooth/data/repositories/bluetooth_transfer_repository.dart';

export 'bluetooth_send_event.dart';
export 'bluetooth_send_state.dart';

/// Sends the files another app shared, to the device the user chooses, and
/// those shared after them, in [moreFiles], to the same device.
class BluetoothSendBloc extends Bloc<BluetoothSendEvent, BluetoothSendState> {
  final BluetoothTransferRepository _repository;
  StreamSubscription<List<String>>? _moreFiles;

  BluetoothSendBloc(
    this._repository, {
    required List<String> files,
    Stream<List<String>>? moreFiles,
  }) : super(BluetoothSendState(files: files)) {
    on<SendFilesToDevice>(_onSendFilesToDevice);
    on<RetrySendingFiles>(_onRetrySendingFiles);
    on<AddFilesToSend>(_onAddFilesToSend);
    on<CancelSendingFiles>((event, emit) => _repository.cancel());
    _moreFiles = moreFiles?.listen((files) => add(AddFilesToSend(files)));
  }

  Future<void> _onSendFilesToDevice(
    SendFilesToDevice event,
    Emitter<BluetoothSendState> emit,
  ) async {
    if (state.status != BluetoothSendStatus.choosingDevice) return;

    emit(
      state.copyWith(
        status: BluetoothSendStatus.sending,
        device: event.device,
        adapterAddress: event.adapterAddress,
      ),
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
        adapterAddress: state.adapterAddress,
        sentCount: state.sentCount,
      ),
    );
    await _send(device, emit);
  }

  /// Queues the files: sent with the others if no device is chosen yet, in a
  /// session of their own after a send, and after a failed one on retry.
  Future<void> _onAddFilesToSend(
    AddFilesToSend event,
    Emitter<BluetoothSendState> emit,
  ) async {
    if (event.files.isEmpty) return;
    emit(state.copyWith(files: [...state.files, ...event.files]));

    // While sending, _send takes them when its session ends.
    final device = state.device;
    if (state.status == BluetoothSendStatus.finished &&
        state.error == null &&
        device != null) {
      emit(state.copyWith(status: BluetoothSendStatus.sending));
      await _send(device, emit);
    }
  }

  /// Sends the files that have not been sent yet, in one session, then the
  /// files added during it in another.
  Future<void> _send(
    BluetoothDevice device,
    Emitter<BluetoothSendState> emit,
  ) async {
    final files = state.files;
    await emit.onEach<FileTransferProgress>(
      _repository.sendFiles(
        device.macAddress,
        files,
        from: state.sentCount,
        source: state.adapterAddress,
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

    // Only once every file of the session went: not after a cancel, which
    // ends it early without an error.
    final added = state.files.length > files.length;
    if (added && state.error == null && state.sentCount == files.length) {
      return _send(device, emit);
    }
    emit(state.copyWith(status: BluetoothSendStatus.finished));
  }

  @override
  Future<void> close() async {
    await _moreFiles?.cancel();
    await _repository.close();
    return super.close();
  }
}

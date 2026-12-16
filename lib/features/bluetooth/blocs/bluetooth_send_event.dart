import 'package:equatable/equatable.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/bluetooth_device.dart';

abstract class BluetoothSendEvent extends Equatable {
  const BluetoothSendEvent();

  @override
  List<Object?> get props => [];
}

class SendFilesToDevice extends BluetoothSendEvent {
  final BluetoothDevice device;
  const SendFilesToDevice(this.device);

  @override
  List<Object?> get props => [device];
}

/// Sends again after a failure, from the file that failed.
class RetrySendingFiles extends BluetoothSendEvent {
  const RetrySendingFiles();
}

class CancelSendingFiles extends BluetoothSendEvent {
  const CancelSendingFiles();
}

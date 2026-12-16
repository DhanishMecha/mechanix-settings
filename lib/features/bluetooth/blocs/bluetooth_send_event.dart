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

class CancelSendingFiles extends BluetoothSendEvent {
  const CancelSendingFiles();
}

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mechanix_settings/features/bluetooth/blocs/bluetooth_send_bloc.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/bluetooth_device.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/enums.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/file_transfer.dart';
import 'package:mechanix_settings/features/bluetooth/data/repositories/bluetooth_transfer_repository.dart';
import 'package:mocktail/mocktail.dart';

class MockBluetoothTransferRepository extends Mock
    implements BluetoothTransferRepository {}

void main() {
  const files = ['/home/u/a.jpg', '/home/u/b.pdf'];
  const phone = BluetoothDevice(
    name: 'Phone',
    type: BluetoothDeviceType.mobile,
    macAddress: 'AA:BB:CC:DD:EE:FF',
    isSaved: true,
  );

  FileTransferProgress progress(int index, FileTransferStatus status) =>
      FileTransferProgress(
        fileIndex: index,
        fileName: files[index].split('/').last,
        transferred: status == FileTransferStatus.sent ? 10 : 0,
        size: 10,
        status: status,
      );

  late MockBluetoothTransferRepository repository;

  setUp(() {
    repository = MockBluetoothTransferRepository();
    when(() => repository.close()).thenAnswer((_) async {});
    when(() => repository.cancel()).thenAnswer((_) async {});
  });

  BluetoothSendBloc build() => BluetoothSendBloc(repository, files: files);

  const sending = BluetoothSendState(
    files: files,
    status: BluetoothSendStatus.sending,
    device: phone,
  );

  blocTest<BluetoothSendBloc, BluetoothSendState>(
    'sends every file to the chosen device and counts them',
    setUp: () {
      when(() => repository.sendFiles(phone.macAddress, files)).thenAnswer(
        (_) => Stream.fromIterable([
          progress(0, FileTransferStatus.sending),
          progress(0, FileTransferStatus.sent),
          progress(1, FileTransferStatus.sending),
          progress(1, FileTransferStatus.sent),
        ]),
      );
    },
    build: build,
    act: (bloc) => bloc.add(const SendFilesToDevice(phone)),
    expect: () => [
      sending,
      sending.copyWith(progress: progress(0, FileTransferStatus.sending)),
      sending.copyWith(
        progress: progress(0, FileTransferStatus.sent),
        sentCount: 1,
      ),
      sending.copyWith(
        progress: progress(1, FileTransferStatus.sending),
        sentCount: 1,
      ),
      sending.copyWith(
        progress: progress(1, FileTransferStatus.sent),
        sentCount: 2,
      ),
      sending.copyWith(
        status: BluetoothSendStatus.finished,
        progress: progress(1, FileTransferStatus.sent),
        sentCount: 2,
      ),
    ],
  );

  blocTest<BluetoothSendBloc, BluetoothSendState>(
    'reports the file that failed',
    setUp: () {
      when(() => repository.sendFiles(phone.macAddress, files)).thenAnswer(
        (_) => Stream.fromIterable([progress(0, FileTransferStatus.failed)]),
      );
    },
    build: build,
    act: (bloc) => bloc.add(const SendFilesToDevice(phone)),
    skip: 2,
    expect: () => [
      sending.copyWith(
        status: BluetoothSendStatus.finished,
        progress: progress(0, FileTransferStatus.failed),
        error: BluetoothSendError.fileFailed,
      ),
    ],
  );

  blocTest<BluetoothSendBloc, BluetoothSendState>(
    'reports a device that cannot be reached',
    setUp: () {
      when(
        () => repository.sendFiles(phone.macAddress, files),
      ).thenAnswer((_) => Stream.error(Exception('Unable to connect')));
    },
    build: build,
    act: (bloc) => bloc.add(const SendFilesToDevice(phone)),
    expect: () => [
      sending,
      sending.copyWith(error: BluetoothSendError.connectFailed),
      sending.copyWith(
        status: BluetoothSendStatus.finished,
        error: BluetoothSendError.connectFailed,
      ),
    ],
  );

  blocTest<BluetoothSendBloc, BluetoothSendState>(
    'retry sends from the file that failed and clears the error',
    setUp: () {
      when(
        () => repository.sendFiles(phone.macAddress, files, from: 1),
      ).thenAnswer(
        (_) => Stream.fromIterable([progress(1, FileTransferStatus.sent)]),
      );
    },
    build: build,
    seed: () => sending.copyWith(
      status: BluetoothSendStatus.finished,
      progress: progress(1, FileTransferStatus.failed),
      sentCount: 1,
      error: BluetoothSendError.fileFailed,
    ),
    act: (bloc) => bloc.add(const RetrySendingFiles()),
    expect: () => [
      sending.copyWith(sentCount: 1),
      sending.copyWith(
        progress: progress(1, FileTransferStatus.sent),
        sentCount: 2,
      ),
      sending.copyWith(
        status: BluetoothSendStatus.finished,
        progress: progress(1, FileTransferStatus.sent),
        sentCount: 2,
      ),
    ],
  );

  blocTest<BluetoothSendBloc, BluetoothSendState>(
    'retry does nothing when every file was sent',
    build: build,
    seed: () =>
        sending.copyWith(status: BluetoothSendStatus.finished, sentCount: 2),
    act: (bloc) => bloc.add(const RetrySendingFiles()),
    expect: () => <BluetoothSendState>[],
  );

  blocTest<BluetoothSendBloc, BluetoothSendState>(
    'ignores a second device once sending has started',
    setUp: () {
      when(
        () => repository.sendFiles(any(), any()),
      ).thenAnswer((_) => const Stream.empty());
    },
    build: build,
    seed: () => sending,
    act: (bloc) => bloc.add(
      const SendFilesToDevice(
        BluetoothDevice(name: 'Laptop', type: BluetoothDeviceType.computer),
      ),
    ),
    expect: () => <BluetoothSendState>[],
    verify: (_) => verifyNever(() => repository.sendFiles(any(), any())),
  );

  blocTest<BluetoothSendBloc, BluetoothSendState>(
    'cancel asks the repository to stop',
    build: build,
    act: (bloc) => bloc.add(const CancelSendingFiles()),
    verify: (_) => verify(() => repository.cancel()).called(1),
  );
}

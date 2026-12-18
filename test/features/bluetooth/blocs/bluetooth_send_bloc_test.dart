import 'dart:async';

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
  const added = '/home/u/c.txt';
  const allFiles = [...files, added];
  const phone = BluetoothDevice(
    name: 'Phone',
    type: BluetoothDeviceType.mobile,
    macAddress: 'AA:BB:CC:DD:EE:FF',
    isSaved: true,
  );

  FileTransferProgress progress(int index, FileTransferStatus status) =>
      FileTransferProgress(
        fileIndex: index,
        fileName: allFiles[index].split('/').last,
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

  group('from a chosen adapter', () {
    const adapter = '00:1A:7D:DA:71:13';

    setUp(() {
      when(
        () => repository.sendFiles(
          any(),
          any(),
          from: any(named: 'from'),
          source: any(named: 'source'),
        ),
      ).thenAnswer(
        (_) => Stream.fromIterable([progress(0, FileTransferStatus.failed)]),
      );
    });

    blocTest<BluetoothSendBloc, BluetoothSendState>(
      'sends through it, on retry too',
      build: build,
      act: (bloc) async {
        bloc.add(const SendFilesToDevice(phone, adapterAddress: adapter));
        await Future<void>.delayed(Duration.zero);
        bloc.add(const RetrySendingFiles());
      },
      wait: Duration.zero,
      verify: (_) {
        verify(
          () => repository.sendFiles(
            phone.macAddress,
            files,
            from: 0,
            source: adapter,
          ),
        ).called(2);
      },
    );
  });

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

  group('files shared while the window is open', () {
    blocTest<BluetoothSendBloc, BluetoothSendState>(
      'join the list before a device is chosen',
      build: () => BluetoothSendBloc(
        repository,
        files: files,
        moreFiles: Stream.value([added]),
      ),
      expect: () => [const BluetoothSendState(files: allFiles)],
    );

    late StreamController<FileTransferProgress> firstSession;
    blocTest<BluetoothSendBloc, BluetoothSendState>(
      'during a send go in another session, to the same device, after it',
      setUp: () {
        firstSession = StreamController();
        when(
          () => repository.sendFiles(phone.macAddress, files),
        ).thenAnswer((_) => firstSession.stream);
        when(
          () => repository.sendFiles(phone.macAddress, allFiles, from: 2),
        ).thenAnswer((_) => Stream.value(progress(2, FileTransferStatus.sent)));
      },
      build: build,
      act: (bloc) async {
        bloc.add(const SendFilesToDevice(phone));
        await pumpEventQueue();
        bloc.add(const AddFilesToSend([added]));
        await pumpEventQueue();
        firstSession
          ..add(progress(0, FileTransferStatus.sent))
          ..add(progress(1, FileTransferStatus.sent));
        await firstSession.close();
      },
      skip: 4,
      expect: () => [
        const BluetoothSendState(
          files: allFiles,
          status: BluetoothSendStatus.sending,
          device: phone,
        ).copyWith(
          progress: progress(2, FileTransferStatus.sent),
          sentCount: 3,
        ),
        const BluetoothSendState(
          files: allFiles,
          status: BluetoothSendStatus.finished,
          device: phone,
        ).copyWith(
          progress: progress(2, FileTransferStatus.sent),
          sentCount: 3,
        ),
      ],
    );

    blocTest<BluetoothSendBloc, BluetoothSendState>(
      'after a send that went through go to the same device',
      setUp: () {
        when(
          () => repository.sendFiles(phone.macAddress, allFiles, from: 2),
        ).thenAnswer((_) => Stream.value(progress(2, FileTransferStatus.sent)));
      },
      build: build,
      seed: () =>
          sending.copyWith(status: BluetoothSendStatus.finished, sentCount: 2),
      act: (bloc) => bloc.add(const AddFilesToSend([added])),
      expect: () {
        final sendingAll = sending.copyWith(files: allFiles, sentCount: 2);
        return [
          sendingAll.copyWith(status: BluetoothSendStatus.finished),
          sendingAll,
          sendingAll.copyWith(
            progress: progress(2, FileTransferStatus.sent),
            sentCount: 3,
          ),
          sendingAll.copyWith(
            status: BluetoothSendStatus.finished,
            progress: progress(2, FileTransferStatus.sent),
            sentCount: 3,
          ),
        ];
      },
    );

    blocTest<BluetoothSendBloc, BluetoothSendState>(
      'after a failed send wait for retry',
      build: build,
      seed: () => sending.copyWith(
        status: BluetoothSendStatus.finished,
        sentCount: 1,
        error: BluetoothSendError.fileFailed,
      ),
      act: (bloc) => bloc.add(const AddFilesToSend([added])),
      expect: () => [
        sending.copyWith(
          files: allFiles,
          status: BluetoothSendStatus.finished,
          sentCount: 1,
          error: BluetoothSendError.fileFailed,
        ),
      ],
      verify: (_) => verifyNever(() => repository.sendFiles(any(), any())),
    );

    blocTest<BluetoothSendBloc, BluetoothSendState>(
      'do not start a session after one a cancel ended early',
      setUp: () {
        firstSession = StreamController();
        when(
          () => repository.sendFiles(phone.macAddress, files),
        ).thenAnswer((_) => firstSession.stream);
      },
      build: build,
      act: (bloc) async {
        bloc.add(const SendFilesToDevice(phone));
        await pumpEventQueue();
        bloc.add(const AddFilesToSend([added]));
        await pumpEventQueue();
        firstSession.add(progress(0, FileTransferStatus.sent));
        await firstSession.close();
      },
      verify: (bloc) {
        expect(bloc.state.status, BluetoothSendStatus.finished);
        verifyNever(
          () => repository.sendFiles(any(), allFiles, from: any(named: 'from')),
        );
      },
    );
  });

  group('retry after a file shared during a send was declined', () {
    const first = '/home/u/a.jpg';
    late StreamController<FileTransferProgress> firstSession;

    blocTest<BluetoothSendBloc, BluetoothSendState>(
      'sends only the declined file again',
      setUp: () {
        firstSession = StreamController();
        when(
          () => repository.sendFiles(phone.macAddress, [first]),
        ).thenAnswer((_) => firstSession.stream);
        when(
          () => repository.sendFiles(phone.macAddress, [first, added], from: 1),
        ).thenAnswer(
          (_) => Stream.value(
            const FileTransferProgress(
              fileIndex: 1,
              fileName: 'c.txt',
              transferred: 0,
              size: 10,
              status: FileTransferStatus.failed,
            ),
          ),
        );
      },
      build: () => BluetoothSendBloc(repository, files: const [first]),
      act: (bloc) async {
        bloc.add(const SendFilesToDevice(phone));
        await pumpEventQueue();
        bloc.add(const AddFilesToSend([added]));
        await pumpEventQueue();
        firstSession.add(
          const FileTransferProgress(
            fileIndex: 0,
            fileName: 'a.jpg',
            transferred: 10,
            size: 10,
            status: FileTransferStatus.sent,
          ),
        );
        await firstSession.close();
        await pumpEventQueue();
        bloc.add(const RetrySendingFiles());
        await pumpEventQueue();
      },
      verify: (bloc) {
        final calls = verify(
          () => repository.sendFiles(phone.macAddress, [
            first,
            added,
          ], from: captureAny(named: 'from')),
        ).captured;
        // The session for the added file, then the retry: both from it.
        expect(calls, [1, 1]);
      },
    );
  });

  blocTest<BluetoothSendBloc, BluetoothSendState>(
    'cancel asks the repository to stop',
    build: build,
    act: (bloc) => bloc.add(const CancelSendingFiles()),
    verify: (_) => verify(() => repository.cancel()).called(1),
  );
}

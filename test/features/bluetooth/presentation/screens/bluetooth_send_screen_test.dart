import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:mechanix_settings/features/bluetooth/blocs/bluetooth_bloc.dart';
import 'package:mechanix_settings/features/bluetooth/blocs/bluetooth_send_bloc.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/bluetooth_adapter.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/file_transfer.dart';
import 'package:mechanix_settings/features/bluetooth/presentation/screens/bluetooth_send_screen.dart';
import '../helpers/bluetooth_test_helpers.dart';

class MockBluetoothSendBloc
    extends MockBloc<BluetoothSendEvent, BluetoothSendState>
    implements BluetoothSendBloc {}

void main() {
  const files = ['/home/u/a.jpg', '/home/u/b.pdf'];
  late MockBluetoothBloc bluetoothBloc;
  late MockBluetoothSendBloc sendBloc;
  late List<String> platformCalls;

  setUpAll(registerBluetoothFallbackValues);

  setUp(() {
    bluetoothBloc = MockBluetoothBloc();
    sendBloc = MockBluetoothSendBloc();
    when(() => bluetoothBloc.state).thenReturn(
      const BluetoothState(
        isBluetoothOn: true,
        isScanning: true,
        pairedDevices: [tPairedDevice],
        discoveredDevices: [tDiscoveredDevice],
      ),
    );
    when(
      () => sendBloc.state,
    ).thenReturn(const BluetoothSendState(files: files));
  });

  Future<void> pump(WidgetTester tester) async {
    platformCalls = [];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        platformCalls.add(call.method);
        return null;
      },
    );
    await tester.pumpWidget(
      createBluetoothTestWidget(
        bluetoothBloc: bluetoothBloc,
        child: BlocProvider<BluetoothSendBloc>.value(
          value: sendBloc,
          child: const BluetoothSendScreen(),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('lists devices and sends to the one tapped', (tester) async {
    await pump(tester);

    expect(find.text('Choose a device to send 2 files to'), findsOneWidget);
    expect(find.text(tPairedDevice.name), findsOneWidget);
    expect(find.text(tDiscoveredDevice.name), findsOneWidget);
    verify(() => bluetoothBloc.add(const ScanBluetoothDevices())).called(1);

    await tester.tap(find.text(tPairedDevice.name));

    verify(() => bluetoothBloc.add(const StopBluetoothDiscovery())).called(1);
    verify(
      () => sendBloc.add(const SendFilesToDevice(tPairedDevice)),
    ).called(1);
  });

  group('with two adapters', () {
    const hci0 = BluetoothAdapter(
      address: '80:A1:97:50:15:68',
      name: 'comet',
      isInUse: true,
    );
    const hci1 = BluetoothAdapter(address: '00:1A:7D:DA:71:13', name: 'comet');
    const state = BluetoothState(
      isBluetoothOn: true,
      adapters: [hci0, hci1],
      pairedDevices: [tPairedDevice],
    );

    setUp(() => when(() => bluetoothBloc.state).thenReturn(state));

    testWidgets('asks for the adapter first, then the device', (tester) async {
      await pump(tester);

      expect(find.text('Choose an adapter to send from'), findsOneWidget);
      expect(find.text(tPairedDevice.name), findsNothing);

      await tester.tap(find.text(hci1.address));
      await tester.pump();

      verify(
        () => bluetoothBloc.add(SelectBluetoothAdapter(hci1.address)),
      ).called(1);
      expect(find.text('Choose a device to send 2 files to'), findsOneWidget);
      // The adapter can still be changed from the device list.
      expect(find.text('Adapter'), findsOneWidget);
    });

    testWidgets('keeps the device list when a second adapter is plugged in', (
      tester,
    ) async {
      whenListen(
        bluetoothBloc,
        Stream.fromIterable([state]),
        initialState: state.copyWith(adapters: [hci0]),
      );
      await pump(tester);
      await tester.pump();

      expect(find.text('Choose a device to send 2 files to'), findsOneWidget);
      expect(find.text('Choose an adapter to send from'), findsNothing);
    });

    testWidgets('waits for Bluetooth to load before choosing a step', (
      tester,
    ) async {
      final states = StreamController<BluetoothState>();
      addTearDown(states.close);
      whenListen(
        bluetoothBloc,
        states.stream,
        initialState: const BluetoothState(isLoading: true),
      );
      await pump(tester);

      expect(find.text('Choose a device to send 2 files to'), findsNothing);
      expect(find.textContaining('Turn on'), findsNothing);

      states.add(state);
      await tester.pump();
      await tester.pump();

      expect(find.text('Choose an adapter to send from'), findsOneWidget);
    });

    testWidgets('sends from the adapter in use', (tester) async {
      await pump(tester);
      await tester.tap(find.text(hci0.address));
      await tester.pump();

      await tester.tap(find.text(tPairedDevice.name));

      verify(
        () => sendBloc.add(
          SendFilesToDevice(tPairedDevice, adapterAddress: hci0.address),
        ),
      ).called(1);
    });
  });

  testWidgets('skips the adapter step with a single adapter', (tester) async {
    when(() => bluetoothBloc.state).thenReturn(
      const BluetoothState(
        isBluetoothOn: true,
        adapters: [
          BluetoothAdapter(address: 'A0', name: 'comet', isInUse: true),
        ],
        pairedDevices: [tPairedDevice],
      ),
    );
    await pump(tester);

    expect(find.text('Choose a device to send 2 files to'), findsOneWidget);
    expect(find.text('Adapter'), findsNothing);
  });

  testWidgets('asks for Bluetooth when it is off', (tester) async {
    when(
      () => bluetoothBloc.state,
    ).thenReturn(const BluetoothState(isBluetoothOn: false));
    await pump(tester);

    expect(find.text('Turn on Bluetooth to send files'), findsOneWidget);
    expect(find.text(tPairedDevice.name), findsNothing);
  });

  testWidgets('shows the file being sent; cancel stops it and closes', (
    tester,
  ) async {
    when(() => sendBloc.state).thenReturn(
      const BluetoothSendState(
        files: files,
        status: BluetoothSendStatus.sending,
        device: tPairedDevice,
        progress: FileTransferProgress(
          fileIndex: 1,
          fileName: 'b.pdf',
          transferred: 25,
          size: 100,
          status: FileTransferStatus.sending,
        ),
        sentCount: 1,
      ),
    );
    await pump(tester);

    expect(find.text('Sending to ${tPairedDevice.name}'), findsOneWidget);
    expect(find.text('File 2 of 2'), findsOneWidget);
    expect(find.text('b.pdf'), findsOneWidget);
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      0.25,
    );

    await tester.tap(find.byKey(const Key('bluetooth_send_cancel')));

    verify(() => sendBloc.add(const CancelSendingFiles())).called(1);
    expect(platformCalls, contains('SystemNavigator.pop'));
  });

  testWidgets('sums up a send where a file failed', (tester) async {
    when(() => sendBloc.state).thenReturn(
      const BluetoothSendState(
        files: files,
        status: BluetoothSendStatus.finished,
        device: tPairedDevice,
        progress: FileTransferProgress(
          fileIndex: 1,
          fileName: 'b.pdf',
          transferred: 0,
          size: 100,
          status: FileTransferStatus.failed,
          failure: FileTransferFailure.declinedOrLost,
        ),
        sentCount: 1,
        error: BluetoothSendError.fileFailed,
      ),
    );
    await pump(tester);

    expect(find.text('Sent 1 of 2 to ${tPairedDevice.name}'), findsOneWidget);
    expect(find.textContaining("b.pdf wasn't sent: it was"), findsOneWidget);

    final done = tester.getRect(find.byKey(const Key('bluetooth_send_done')));
    final retry = tester.getRect(find.byKey(const Key('bluetooth_send_retry')));
    expect(done.top, retry.top);
    expect(done.right, lessThan(retry.left));

    await tester.tap(find.byKey(const Key('bluetooth_send_retry')));
    verify(() => sendBloc.add(const RetrySendingFiles())).called(1);
    expect(platformCalls, isNot(contains('SystemNavigator.pop')));

    await tester.tap(find.byKey(const Key('bluetooth_send_done')));
    expect(platformCalls, contains('SystemNavigator.pop'));
  });

  testWidgets('says when the Bluetooth service stopped', (tester) async {
    when(() => sendBloc.state).thenReturn(
      const BluetoothSendState(
        files: files,
        status: BluetoothSendStatus.finished,
        device: tPairedDevice,
        progress: FileTransferProgress(
          fileIndex: 0,
          fileName: 'a.jpg',
          transferred: 0,
          size: 100,
          status: FileTransferStatus.failed,
          failure: FileTransferFailure.serviceStopped,
        ),
        error: BluetoothSendError.fileFailed,
      ),
    );
    await pump(tester);

    expect(
      find.text("a.jpg wasn't sent: the Bluetooth service stopped"),
      findsOneWidget,
    );
  });

  testWidgets('offers no retry when every file was sent', (tester) async {
    when(() => sendBloc.state).thenReturn(
      const BluetoothSendState(
        files: files,
        status: BluetoothSendStatus.finished,
        device: tPairedDevice,
        sentCount: 2,
      ),
    );
    await pump(tester);

    expect(find.byKey(const Key('bluetooth_send_retry')), findsNothing);
    expect(find.byKey(const Key('bluetooth_send_done')), findsOneWidget);
  });

  testWidgets('says when the device cannot be reached', (tester) async {
    when(() => sendBloc.state).thenReturn(
      const BluetoothSendState(
        files: files,
        status: BluetoothSendStatus.finished,
        device: tPairedDevice,
        error: BluetoothSendError.connectFailed,
      ),
    );
    await pump(tester);

    expect(
      find.text("Couldn't connect to ${tPairedDevice.name}"),
      findsOneWidget,
    );
    expect(find.byKey(const Key('bluetooth_send_retry')), findsOneWidget);
  });

  testWidgets('says when there is nothing to send', (tester) async {
    when(() => sendBloc.state).thenReturn(const BluetoothSendState(files: []));
    await pump(tester);

    expect(find.text('There are no files to send'), findsOneWidget);
  });

  testWidgets('shows the devices once files come to an empty window', (
    tester,
  ) async {
    whenListen(
      sendBloc,
      Stream.fromIterable([const BluetoothSendState(files: files)]),
      initialState: const BluetoothSendState(files: []),
    );
    await pump(tester);
    await tester.pump();

    expect(find.text('There are no files to send'), findsNothing);
    expect(find.text('Choose a device to send 2 files to'), findsOneWidget);
  });
}

import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:widgets/widgets.dart';

import 'package:mechanix_settings/features/bluetooth/blocs/bluetooth_bloc.dart';
import 'package:mechanix_settings/features/bluetooth/blocs/bluetooth_send_bloc.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/bluetooth_adapter.dart';
import 'package:mechanix_settings/core/widgets/custom_loader.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/file_transfer.dart';
import 'package:mechanix_settings/features/bluetooth/presentation/screens/bluetooth_send_screen.dart';
import 'package:mechanix_settings/l10n/app_localizations_en.dart';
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

    expect(find.text('My Devices'), findsOneWidget);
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

    testWidgets('opens on the devices, with the Adapter row to switch', (
      tester,
    ) async {
      await pump(tester);

      expect(find.text('My Devices'), findsOneWidget);
      expect(find.text(tPairedDevice.name), findsOneWidget);
      expect(find.text('Choose an adapter to send from'), findsNothing);

      await tester.tap(find.text('Adapter'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(hci1.address));
      await tester.pumpAndSettle();

      verify(
        () => bluetoothBloc.add(SelectBluetoothAdapter(hci1.address)),
      ).called(1);
    });

    testWidgets('sends from the adapter in use', (tester) async {
      await pump(tester);

      await tester.tap(find.text(tPairedDevice.name));

      verify(
        () => sendBloc.add(
          SendFilesToDevice(tPairedDevice, adapterAddress: hci0.address),
        ),
      ).called(1);
    });
  });

  testWidgets('shows a loader while Bluetooth loads', (tester) async {
    when(
      () => bluetoothBloc.state,
    ).thenReturn(const BluetoothState(isLoading: true));
    await pump(tester);

    expect(find.byType(CustomLoader), findsOneWidget);
    expect(find.textContaining('Turn on'), findsNothing);
  });

  testWidgets('has no Adapter row with a single adapter', (tester) async {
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

    expect(find.text('My Devices'), findsOneWidget);
    expect(find.text('Adapter'), findsNothing);
  });

  testWidgets('sends to a connected device, with no settings buttons', (
    tester,
  ) async {
    when(() => bluetoothBloc.state).thenReturn(
      const BluetoothState(
        isBluetoothOn: true,
        pairedDevices: [tConnectedDevice, tPairedDevice],
      ),
    );
    await pump(tester);

    expect(find.byType(MechanixIconButton), findsNWidgets(2));

    await tester.tap(find.text(tConnectedDevice.name));

    verify(
      () => sendBloc.add(const SendFilesToDevice(tConnectedDevice)),
    ).called(1);
  });

  testWidgets('keeps the sections apart with no paired devices', (
    tester,
  ) async {
    when(() => bluetoothBloc.state).thenReturn(
      const BluetoothState(
        isBluetoothOn: true,
        discoveredDevices: [tDiscoveredDevice],
      ),
    );
    await pump(tester);

    final myDevices = tester.getRect(find.text('My Devices'));
    final otherDevices = tester.getRect(find.text('Other Devices'));
    // As on the Bluetooth page: 20 px between the two sections.
    expect(otherDevices.top - myDevices.bottom, greaterThanOrEqualTo(40));
    expect(find.textContaining('Choose a device'), findsNothing);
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
    // No speed yet: these are the first bytes timed.
    expect(find.text('25 B of 100 B'), findsOneWidget);
    // The last file: none waiting.
    expect(find.text('Up next'), findsNothing);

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
      find.text(
        "Couldn't connect to ${tPairedDevice.name}. "
        'Make sure its Bluetooth is on, or turn it off and on, then retry',
      ),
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
    expect(find.text('My Devices'), findsOneWidget);
  });

  testWidgets('lists the files waiting after the one being sent', (
    tester,
  ) async {
    when(() => sendBloc.state).thenReturn(
      const BluetoothSendState(
        files: ['/home/u/a.jpg', '/home/u/b.pdf', '/home/u/c.png'],
        status: BluetoothSendStatus.sending,
        device: tPairedDevice,
        progress: FileTransferProgress(
          fileIndex: 0,
          fileName: 'a.jpg',
          transferred: 0,
          size: 100,
          status: FileTransferStatus.sending,
        ),
      ),
    );
    await pump(tester);

    expect(find.text('Up next'), findsOneWidget);
    // Once, as the file being sent, not again in the list.
    expect(find.text('a.jpg'), findsOneWidget);
    expect(find.text('b.pdf'), findsOneWidget);
    expect(find.text('c.png'), findsOneWidget);
  });

  testWidgets('rebuilds only the progress for a progress update', (
    tester,
  ) async {
    FileTransferProgress sending(int transferred) => FileTransferProgress(
      fileIndex: 0,
      fileName: 'a.jpg',
      transferred: transferred,
      size: 100,
      status: FileTransferStatus.sending,
    );
    const state = BluetoothSendState(
      files: files,
      status: BluetoothSendStatus.sending,
      device: tPairedDevice,
    );
    final controller = StreamController<BluetoothSendState>();
    whenListen(
      sendBloc,
      controller.stream,
      initialState: state.copyWith(progress: sending(10)),
    );
    await pump(tester);
    final fileOf = tester.widget(find.text('File 1 of 2'));

    controller.add(state.copyWith(progress: sending(60)));
    // One frame for the mock's stream to deliver it, one to rebuild.
    await tester.pump();
    await tester.pump();

    // Followed by the speed: timing began with the first update.
    expect(find.textContaining('60 B of 100 B'), findsOneWidget);
    // The same widget: the part around the progress was not rebuilt.
    expect(identical(tester.widget(find.text('File 1 of 2')), fileOf), isTrue);
    await controller.close();
  });

  group('transferDetails', () {
    final l10n = AppLocalizationsEn();

    String details(int transferred, int size, int timedBytes, int seconds) =>
        transferDetails(
          l10n,
          transferred: transferred,
          size: size,
          timedBytes: timedBytes,
          elapsed: Duration(seconds: seconds),
        );

    test('shows only the bytes until some were timed', () {
      expect(details(512, 2048, 0, 0), '512 B of 2 KB');
    });

    test('adds the speed once some bytes were timed', () {
      // 200 KB in 2 s.
      expect(
        details(512 * 1024, 2 * 1024 * 1024, 200 * 1024, 2),
        '512 KB of 2.0 MB · 100 KB/s',
      );
    });
  });
}

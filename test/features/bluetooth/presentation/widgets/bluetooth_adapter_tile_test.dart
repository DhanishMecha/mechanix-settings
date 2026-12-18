import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mechanix_settings/features/bluetooth/blocs/bluetooth_bloc.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/bluetooth_adapter.dart';
import 'package:mechanix_settings/features/bluetooth/presentation/widgets/bluetooth_adapter_tile.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/bluetooth_test_helpers.dart';

void main() {
  late MockBluetoothBloc bloc;

  const hci0 = BluetoothAdapter(
    address: '80:A1:97:50:15:68',
    name: 'comet',
    isInUse: true,
  );
  const hci1 = BluetoothAdapter(address: '00:1A:7D:DA:71:13', name: 'comet');

  setUpAll(registerBluetoothFallbackValues);

  Future<void> pump(WidgetTester tester, BluetoothState state) async {
    bloc = MockBluetoothBloc();
    when(() => bloc.state).thenReturn(state);
    await tester.pumpWidget(
      createBluetoothTestWidget(
        bluetoothBloc: bloc,
        child: const Scaffold(
          body: Align(
            alignment: Alignment.topCenter,
            child: BluetoothAdapterTile(),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('hidden with a single adapter', (tester) async {
    await pump(tester, const BluetoothState(adapters: [hci0]));

    expect(find.text('Adapter'), findsNothing);
  });

  testWidgets('hidden while loading', (tester) async {
    await pump(
      tester,
      const BluetoothState(isLoading: true, adapters: [hci0, hci1]),
    );

    expect(find.text('Adapter'), findsNothing);
  });

  testWidgets('shows the adapter in use, with Bluetooth off too', (
    tester,
  ) async {
    await pump(tester, const BluetoothState(adapters: [hci0, hci1]));

    expect(find.text('Adapter'), findsOneWidget);
    expect(find.text(hci0.address), findsOneWidget);
  });

  testWidgets('switches to the adapter chosen in the sheet', (tester) async {
    await pump(tester, const BluetoothState(adapters: [hci0, hci1]));

    await tester.tap(find.text(hci0.address));
    await tester.pumpAndSettle();
    expect(find.text(hci1.address), findsOneWidget);

    await tester.tap(find.text(hci1.address));
    await tester.pumpAndSettle();

    verify(() => bloc.add(SelectBluetoothAdapter(hci1.address))).called(1);
    expect(find.byType(BluetoothAdapterSheet), findsNothing);
  });

  testWidgets('keeps the adapter while a device is connecting', (tester) async {
    await pump(
      tester,
      BluetoothState(
        adapters: const [hci0, hci1],
        pairedDevices: const [tPairedDevice],
        connectingDevices: {tPairedDevice.macAddress},
      ),
    );
    await tester.tap(find.text(hci0.address));
    await tester.pumpAndSettle();

    expect(
      find.text('Wait for ${tPairedDevice.name} to finish connecting'),
      findsOneWidget,
    );

    await tester.tap(find.text(hci1.address));
    await tester.pumpAndSettle();

    verifyNever(() => bloc.add(any()));
    expect(find.byType(BluetoothAdapterSheet), findsOneWidget);

    // The adapter in use still closes the sheet.
    await tester.tap(find.text(hci0.address).last);
    await tester.pumpAndSettle();

    verifyNever(() => bloc.add(any()));
    expect(find.byType(BluetoothAdapterSheet), findsNothing);
  });

  testWidgets('choosing the adapter in use only closes the sheet', (
    tester,
  ) async {
    await pump(tester, const BluetoothState(adapters: [hci0, hci1]));
    await tester.tap(find.text(hci0.address));
    await tester.pumpAndSettle();

    await tester.tap(find.text(hci0.address).last);
    await tester.pumpAndSettle();

    verifyNever(() => bloc.add(any()));
    expect(find.byType(BluetoothAdapterSheet), findsNothing);
  });
}

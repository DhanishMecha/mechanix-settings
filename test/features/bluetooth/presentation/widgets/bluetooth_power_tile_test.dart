import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mechanix_settings/features/bluetooth/blocs/bluetooth_bloc.dart';
import 'package:mechanix_settings/features/bluetooth/presentation/widgets/bluetooth_power_tile.dart';
import 'package:mocktail/mocktail.dart';
import 'package:widgets/widgets.dart';

import '../helpers/bluetooth_test_helpers.dart';

void main() {
  late MockBluetoothBloc bloc;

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
            child: BluetoothPowerTile(),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  for (final isOn in [false, true]) {
    testWidgets('a tap anywhere on the row toggles once, on=$isOn', (
      tester,
    ) async {
      await pump(tester, BluetoothState(isBluetoothOn: isOn));
      final row = tester.getRect(find.byType(BluetoothPowerTile));

      for (final position in [
        tester.getCenter(find.text('Bluetooth')),
        row.center,
        row.topLeft + const Offset(4, 4),
        row.bottomRight - const Offset(4, 4),
        tester.getCenter(find.byType(MechanixSwitch)),
      ]) {
        await tester.tapAt(position);
        await tester.pump();
        verify(() => bloc.add(ToggleBluetoothPower(!isOn))).called(1);
      }
    });
  }

  testWidgets('ignores taps while the power state is loading', (tester) async {
    await pump(tester, const BluetoothState(isLoading: true));

    await tester.tap(find.text('Bluetooth'));
    await tester.tap(find.byType(MechanixSwitch));
    await tester.pump();

    verifyNever(() => bloc.add(any()));
  });
}

import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:widgets/widgets.dart';

import 'package:mechanix_settings/core/constants/icons.dart';
import 'package:mechanix_settings/features/bluetooth/blocs/bluetooth_bloc.dart';
import 'package:mechanix_settings/features/bluetooth/presentation/screens/bluetooth.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';
import '../helpers/bluetooth_test_helpers.dart';

void main() {
  late MockBluetoothBloc mockBluetoothBloc;

  setUpAll(() {
    registerBluetoothFallbackValues();
  });

  setUp(() {
    mockBluetoothBloc = MockBluetoothBloc();
  });

  group('BluetoothScreen Widget Tests', () {
    testWidgets(
      'renders app bar with title and back button, fires initial scan',
      (WidgetTester tester) async {
        when(
          () => mockBluetoothBloc.state,
        ).thenReturn(const BluetoothState(isBluetoothOn: false));

        await tester.pumpWidget(
          createBluetoothTestWidget(
            bluetoothBloc: mockBluetoothBloc,
            child: const BluetoothScreen(),
          ),
        );
        await tester.pumpAndSettle();

        final context = tester.element(find.byType(BluetoothScreen));
        final l10n = AppLocalizations.of(context)!;

        // Verify app bar title
        expect(
          find.descendant(
            of: find.byType(MechanixAppBar),
            matching: find.text(l10n.bluetooth.toUpperCase()),
          ),
          findsOneWidget,
        );

        // Verify back button is present
        final backButton = find.byWidgetPredicate(
          (widget) =>
              widget is MechanixIconButton &&
              widget.icon is ImageIcon &&
              ((widget.icon as ImageIcon).image as AssetImage).assetName ==
                  SettingIcons.back,
        );
        expect(backButton, findsOneWidget);

        // Verify ScanBluetoothDevices was dispatched on post-frame callback
        verify(
          () => mockBluetoothBloc.add(const ScanBluetoothDevices()),
        ).called(1);
      },
    );

    testWidgets(
      'tapping back button dispatches StopBluetoothDiscovery and pops route',
      (WidgetTester tester) async {
        when(
          () => mockBluetoothBloc.state,
        ).thenReturn(const BluetoothState(isBluetoothOn: false));

        final navigatorObserver = MockNavigatorObserver();

        await tester.pumpWidget(
          createBluetoothTestWidget(
            bluetoothBloc: mockBluetoothBloc,
            navigatorObserver: navigatorObserver,
            child: const BluetoothScreen(),
          ),
        );
        await tester.pumpAndSettle();

        final backButton = find.byWidgetPredicate(
          (widget) =>
              widget is MechanixIconButton &&
              widget.icon is ImageIcon &&
              ((widget.icon as ImageIcon).image as AssetImage).assetName ==
                  SettingIcons.back,
        );

        await tester.tap(backButton);
        await tester.pumpAndSettle();

        verify(
          () => mockBluetoothBloc.add(const StopBluetoothDiscovery()),
        ).called(1);
        verify(() => navigatorObserver.didPop(any(), any())).called(1);
      },
    );

    testWidgets('disposing BluetoothScreen dispatches StopBluetoothDiscovery', (
      WidgetTester tester,
    ) async {
      when(
        () => mockBluetoothBloc.state,
      ).thenReturn(const BluetoothState(isBluetoothOn: false));

      await tester.pumpWidget(
        createBluetoothTestWidget(
          bluetoothBloc: mockBluetoothBloc,
          child: const BluetoothScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Replace with a different widget to trigger dispose()
      await tester.pumpWidget(
        createBluetoothTestWidget(
          bluetoothBloc: mockBluetoothBloc,
          child: const SizedBox.shrink(),
        ),
      );
      await tester.pumpAndSettle();

      verify(
        () => mockBluetoothBloc.add(const StopBluetoothDiscovery()),
      ).called(1);
    });

    testWidgets('shows snackbar on connectionFailed error with device name', (
      WidgetTester tester,
    ) async {
      const initial = BluetoothState(isBluetoothOn: true);
      const withError = BluetoothState(
        isBluetoothOn: true,
        error: BluetoothFailure(
          type: BluetoothErrorType.connectionFailed,
          data: {'deviceName': 'Headphones Pro'},
        ),
      );

      whenListen(
        mockBluetoothBloc,
        Stream.fromIterable([withError]),
        initialState: initial,
      );

      await tester.pumpWidget(
        createBluetoothTestWidget(
          bluetoothBloc: mockBluetoothBloc,
          child: const BluetoothScreen(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final context = tester.element(find.byType(BluetoothScreen));
      final l10n = AppLocalizations.of(context)!;
      final expectedMsg = l10n.bluetoothConnectionFailedWithName(
        'Headphones Pro',
      );

      expect(find.text(expectedMsg), findsOneWidget);
    });

    group('on pairingLost error', () {
      Future<void> showPairingLost(WidgetTester tester) async {
        const initial = BluetoothState(
          isBluetoothOn: true,
          pairedDevices: [tPairedDevice],
        );
        final withError = initial.copyWith(
          error: BluetoothFailure(
            type: BluetoothErrorType.pairingLost,
            data: {
              'deviceName': tPairedDevice.name,
              'macAddress': tPairedDevice.macAddress,
            },
          ),
        );
        whenListen(
          mockBluetoothBloc,
          Stream.fromIterable([withError]),
          initialState: initial,
        );

        await tester.pumpWidget(
          createBluetoothTestWidget(
            bluetoothBloc: mockBluetoothBloc,
            child: const BluetoothScreen(),
          ),
        );
        await tester.pumpAndSettle();
      }

      testWidgets('asks to forget the device', (tester) async {
        await showPairingLost(tester);

        final context = tester.element(find.byType(BluetoothScreen));
        final l10n = AppLocalizations.of(context)!;
        expect(
          find.text(l10n.bluetoothPairingLostPrompt(tPairedDevice.name)),
          findsOneWidget,
        );
        expect(find.text(l10n.bluetoothPairingLostDescription), findsOneWidget);
      });

      testWidgets('forgets the device when confirmed', (tester) async {
        await showPairingLost(tester);

        await tester.tap(find.byKey(const Key('forget_device_confirm_button')));
        await tester.pumpAndSettle();

        verify(
          () => mockBluetoothBloc.add(const ForgetDeviceEvent(tPairedDevice)),
        ).called(1);
      });

      testWidgets('keeps the device when cancelled', (tester) async {
        await showPairingLost(tester);

        await tester.tap(find.byKey(const Key('forget_device_cancel_button')));
        await tester.pumpAndSettle();

        verifyNever(
          () => mockBluetoothBloc.add(const ForgetDeviceEvent(tPairedDevice)),
        );
      });
    });

    testWidgets(
      'shows snackbar on connectionFailed error without device name',
      (WidgetTester tester) async {
        const initial = BluetoothState(isBluetoothOn: true);
        const withError = BluetoothState(
          isBluetoothOn: true,
          error: BluetoothFailure(type: BluetoothErrorType.connectionFailed),
        );

        whenListen(
          mockBluetoothBloc,
          Stream.fromIterable([withError]),
          initialState: initial,
        );

        await tester.pumpWidget(
          createBluetoothTestWidget(
            bluetoothBloc: mockBluetoothBloc,
            child: const BluetoothScreen(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        final context = tester.element(find.byType(BluetoothScreen));
        final l10n = AppLocalizations.of(context)!;
        final expectedMsg = l10n.bluetoothConnectionFailed;

        expect(find.text(expectedMsg), findsOneWidget);
      },
    );

    testWidgets('shows snackbar on pairingFailed error with device name', (
      WidgetTester tester,
    ) async {
      const initial = BluetoothState(isBluetoothOn: true);
      const withError = BluetoothState(
        isBluetoothOn: true,
        error: BluetoothFailure(
          type: BluetoothErrorType.pairingFailed,
          data: {'deviceName': 'Smart Watch'},
        ),
      );

      whenListen(
        mockBluetoothBloc,
        Stream.fromIterable([withError]),
        initialState: initial,
      );

      await tester.pumpWidget(
        createBluetoothTestWidget(
          bluetoothBloc: mockBluetoothBloc,
          child: const BluetoothScreen(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final context = tester.element(find.byType(BluetoothScreen));
      final l10n = AppLocalizations.of(context)!;
      final expectedMsg = l10n.bluetoothPairingFailedWithName('Smart Watch');

      expect(find.text(expectedMsg), findsOneWidget);
    });

    testWidgets('shows snackbar on pairingFailed error without device name', (
      WidgetTester tester,
    ) async {
      const initial = BluetoothState(isBluetoothOn: true);
      const withError = BluetoothState(
        isBluetoothOn: true,
        error: BluetoothFailure(type: BluetoothErrorType.pairingFailed),
      );

      whenListen(
        mockBluetoothBloc,
        Stream.fromIterable([withError]),
        initialState: initial,
      );

      await tester.pumpWidget(
        createBluetoothTestWidget(
          bluetoothBloc: mockBluetoothBloc,
          child: const BluetoothScreen(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final context = tester.element(find.byType(BluetoothScreen));
      final l10n = AppLocalizations.of(context)!;
      final expectedMsg = l10n.bluetoothPairingFailed;

      expect(find.text(expectedMsg), findsOneWidget);
    });

    final newFailureCases =
        <
          ({
            String label,
            BluetoothFailure failure,
            String Function(AppLocalizations l10n) message,
          })
        >[
          (
            label: 'disconnectFailed',
            failure: const BluetoothFailure(
              type: BluetoothErrorType.disconnectFailed,
              data: {'deviceName': 'Headphones Pro'},
            ),
            message: (l10n) =>
                l10n.bluetoothDisconnectFailedWithName('Headphones Pro'),
          ),
          (
            label: 'forgetFailed',
            failure: const BluetoothFailure(
              type: BluetoothErrorType.forgetFailed,
              data: {'deviceName': 'Headphones Pro'},
            ),
            message: (l10n) =>
                l10n.bluetoothForgetFailedWithName('Headphones Pro'),
          ),
          (
            label: 'powerToggleFailed (turning on)',
            failure: const BluetoothFailure(
              type: BluetoothErrorType.powerToggleFailed,
              data: {'isOn': true},
            ),
            message: (l10n) => l10n.bluetoothTurnOnFailed,
          ),
          (
            label: 'powerToggleFailed (turning off)',
            failure: const BluetoothFailure(
              type: BluetoothErrorType.powerToggleFailed,
              data: {'isOn': false},
            ),
            message: (l10n) => l10n.bluetoothTurnOffFailed,
          ),
          (
            label: 'discoverableFailed',
            failure: const BluetoothFailure(
              type: BluetoothErrorType.discoverableFailed,
            ),
            message: (l10n) => l10n.bluetoothVisibilityFailed,
          ),
          (
            label: 'renameFailed',
            failure: const BluetoothFailure(
              type: BluetoothErrorType.renameFailed,
            ),
            message: (l10n) => l10n.bluetoothRenameFailed,
          ),
        ];

    for (final c in newFailureCases) {
      testWidgets('shows snackbar on ${c.label} error', (
        WidgetTester tester,
      ) async {
        whenListen(
          mockBluetoothBloc,
          Stream.fromIterable([
            BluetoothState(isBluetoothOn: true, error: c.failure),
          ]),
          initialState: const BluetoothState(isBluetoothOn: true),
        );

        await tester.pumpWidget(
          createBluetoothTestWidget(
            bluetoothBloc: mockBluetoothBloc,
            child: const BluetoothScreen(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        final context = tester.element(find.byType(BluetoothScreen));
        final l10n = AppLocalizations.of(context)!;

        expect(find.text(c.message(l10n)), findsOneWidget);
      });
    }
  });
}

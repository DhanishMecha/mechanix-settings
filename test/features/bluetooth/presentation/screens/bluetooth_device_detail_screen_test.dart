import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:widgets/widgets.dart';

import 'package:mechanix_settings/core/constants/icons.dart';
import 'package:mechanix_settings/features/bluetooth/blocs/bluetooth_bloc.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/enums.dart';
import 'package:mechanix_settings/features/bluetooth/presentation/screens/bluetooth_device_detail.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';
import '../helpers/bluetooth_test_helpers.dart';

Finder findIconButton(String assetPath) => find.byWidgetPredicate(
  (widget) =>
      widget is MechanixIconButton &&
      widget.icon is ImageIcon &&
      (widget.icon as ImageIcon).image is AssetImage &&
      ((widget.icon as ImageIcon).image as AssetImage).assetName == assetPath,
);

void main() {
  late MockBluetoothBloc mockBluetoothBloc;

  setUpAll(() {
    registerBluetoothFallbackValues();
  });

  setUp(() {
    mockBluetoothBloc = MockBluetoothBloc();
  });

  group('BluetoothDeviceDetailScreen Widget Tests', () {
    testWidgets('renders device details for connected headphones', (
      WidgetTester tester,
    ) async {
      when(() => mockBluetoothBloc.state).thenReturn(
        const BluetoothState(
          isBluetoothOn: true,
          pairedDevices: [tConnectedDevice],
        ),
      );

      await tester.pumpWidget(
        createBluetoothTestWidget(
          bluetoothBloc: mockBluetoothBloc,
          child: BluetoothDeviceDetailScreen(
            macAddress: tConnectedDevice.macAddress,
            title: tConnectedDevice.name,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final context = tester.element(find.byType(BluetoothDeviceDetailScreen));
      final l10n = AppLocalizations.of(context)!;

      // Title shows the device name as-is
      expect(find.text(tConnectedDevice.name), findsOneWidget);

      // Device Type and localized text
      expect(find.text(l10n.deviceType), findsOneWidget);
      expect(find.text(l10n.headphones.toUpperCase()), findsOneWidget);

      // Device Status and localized connected text
      expect(find.text(l10n.deviceStatus), findsOneWidget);
      expect(find.text(l10n.connected), findsOneWidget);

      // Connected green ellipse indicator
      final ellipseFinder = find.byWidgetPredicate(
        (widget) =>
            widget is ImageIcon &&
            widget.image is AssetImage &&
            (widget.image as AssetImage).assetName == SettingIcons.ellipse,
      );
      expect(ellipseFinder, findsOneWidget);
    });

    testWidgets('renders device details for disconnected phone', (
      WidgetTester tester,
    ) async {
      when(() => mockBluetoothBloc.state).thenReturn(
        const BluetoothState(
          isBluetoothOn: true,
          pairedDevices: [tPairedDevice],
        ),
      );

      await tester.pumpWidget(
        createBluetoothTestWidget(
          bluetoothBloc: mockBluetoothBloc,
          child: BluetoothDeviceDetailScreen(
            macAddress: tPairedDevice.macAddress,
            title: tPairedDevice.name,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final context = tester.element(find.byType(BluetoothDeviceDetailScreen));
      final l10n = AppLocalizations.of(context)!;

      expect(find.text(tPairedDevice.name), findsOneWidget);
      expect(find.text(l10n.mobileType.toUpperCase()), findsOneWidget);
      expect(find.text(l10n.disonnected), findsOneWidget);

      // No connected ellipse indicator
      final ellipseFinder = find.byWidgetPredicate(
        (widget) =>
            widget is ImageIcon &&
            widget.image is AssetImage &&
            (widget.image as AssetImage).assetName == SettingIcons.ellipse,
      );
      expect(ellipseFinder, findsNothing);
    });

    testWidgets('tapping back button pops the screen', (
      WidgetTester tester,
    ) async {
      when(() => mockBluetoothBloc.state).thenReturn(
        const BluetoothState(
          isBluetoothOn: true,
          pairedDevices: [tConnectedDevice],
        ),
      );

      final navigatorObserver = MockNavigatorObserver();

      await tester.pumpWidget(
        createBluetoothTestWidget(
          bluetoothBloc: mockBluetoothBloc,
          navigatorObserver: navigatorObserver,
          child: BluetoothDeviceDetailScreen(
            macAddress: tConnectedDevice.macAddress,
            title: tConnectedDevice.name,
          ),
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

      verify(() => navigatorObserver.didPop(any(), any())).called(1);
    });

    testWidgets('connected device shows Disconnect and Delete actions only', (
      WidgetTester tester,
    ) async {
      when(() => mockBluetoothBloc.state).thenReturn(
        const BluetoothState(
          isBluetoothOn: true,
          pairedDevices: [tConnectedDevice],
        ),
      );

      await tester.pumpWidget(
        createBluetoothTestWidget(
          bluetoothBloc: mockBluetoothBloc,
          child: BluetoothDeviceDetailScreen(
            macAddress: tConnectedDevice.macAddress,
            title: tConnectedDevice.name,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(findIconButton(SettingIcons.disconnect), findsOneWidget);
      expect(findIconButton(SettingIcons.delete), findsOneWidget);
      expect(findIconButton(SettingIcons.bluetooth), findsNothing);
      expect(findIconButton(SettingIcons.moreVert), findsNothing);
    });

    testWidgets('disconnected device shows Connect and Delete actions only', (
      WidgetTester tester,
    ) async {
      when(() => mockBluetoothBloc.state).thenReturn(
        const BluetoothState(
          isBluetoothOn: true,
          pairedDevices: [tPairedDevice],
        ),
      );

      await tester.pumpWidget(
        createBluetoothTestWidget(
          bluetoothBloc: mockBluetoothBloc,
          child: BluetoothDeviceDetailScreen(
            macAddress: tPairedDevice.macAddress,
            title: tPairedDevice.name,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(findIconButton(SettingIcons.bluetooth), findsOneWidget);
      expect(findIconButton(SettingIcons.delete), findsOneWidget);
      expect(findIconButton(SettingIcons.disconnect), findsNothing);
      expect(findIconButton(SettingIcons.moreVert), findsNothing);
    });

    testWidgets(
      'disconnect action dispatches DisconnectFromDeviceEvent and pops',
      (WidgetTester tester) async {
        when(() => mockBluetoothBloc.state).thenReturn(
          const BluetoothState(
            isBluetoothOn: true,
            pairedDevices: [tConnectedDevice],
          ),
        );

        final navigatorObserver = MockNavigatorObserver();

        await tester.pumpWidget(
          createBluetoothTestWidget(
            bluetoothBloc: mockBluetoothBloc,
            navigatorObserver: navigatorObserver,
            child: BluetoothDeviceDetailScreen(
              macAddress: tConnectedDevice.macAddress,
              title: tConnectedDevice.name,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(findIconButton(SettingIcons.disconnect));
        await tester.pumpAndSettle();

        verify(
          () => mockBluetoothBloc.add(
            const DisconnectFromDeviceEvent(tConnectedDevice),
          ),
        ).called(1);
        verify(() => navigatorObserver.didPop(any(), any())).called(1);
      },
    );

    testWidgets('connect action dispatches ConnectToDeviceEvent and pops', (
      WidgetTester tester,
    ) async {
      when(() => mockBluetoothBloc.state).thenReturn(
        const BluetoothState(
          isBluetoothOn: true,
          pairedDevices: [tPairedDevice],
        ),
      );

      final navigatorObserver = MockNavigatorObserver();

      await tester.pumpWidget(
        createBluetoothTestWidget(
          bluetoothBloc: mockBluetoothBloc,
          navigatorObserver: navigatorObserver,
          child: BluetoothDeviceDetailScreen(
            macAddress: tPairedDevice.macAddress,
            title: tPairedDevice.name,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(findIconButton(SettingIcons.bluetooth));
      await tester.pumpAndSettle();

      verify(
        () => mockBluetoothBloc.add(const ConnectToDeviceEvent(tPairedDevice)),
      ).called(1);
      verify(() => navigatorObserver.didPop(any(), any())).called(1);
    });

    testWidgets('confirming forget dispatches ForgetDeviceEvent and pops', (
      WidgetTester tester,
    ) async {
      when(() => mockBluetoothBloc.state).thenReturn(
        const BluetoothState(
          isBluetoothOn: true,
          pairedDevices: [tConnectedDevice],
        ),
      );

      final navigatorObserver = MockNavigatorObserver();

      await tester.pumpWidget(
        createBluetoothTestWidget(
          bluetoothBloc: mockBluetoothBloc,
          navigatorObserver: navigatorObserver,
          child: BluetoothDeviceDetailScreen(
            macAddress: tConnectedDevice.macAddress,
            title: tConnectedDevice.name,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(findIconButton(SettingIcons.delete));
      await tester.pumpAndSettle();

      final context = tester.element(find.byType(BluetoothDeviceDetailScreen));
      final l10n = AppLocalizations.of(context)!;

      // Confirmation is shown and nothing is dispatched yet.
      expect(
        find.text(l10n.forgetDevicePrompt(tConnectedDevice.name)),
        findsOneWidget,
      );
      expect(find.text(l10n.forgetDeviceDescription), findsOneWidget);
      verifyNever(() => mockBluetoothBloc.add(any()));

      await tester.tap(find.byKey(const Key('forget_device_confirm_button')));
      await tester.pumpAndSettle();

      verify(
        () => mockBluetoothBloc.add(const ForgetDeviceEvent(tConnectedDevice)),
      ).called(1);
      // Bottom sheet pop + detail screen pop.
      verify(() => navigatorObserver.didPop(any(), any())).called(2);
      expect(find.byType(BluetoothDeviceDetailScreen), findsNothing);
    });

    group('when the device leaves the list', () {
      late StreamController<BluetoothState> states;

      // A previous page that opens the detail screen, like the Bluetooth list.
      Future<void> openDetailScreen(WidgetTester tester) async {
        await tester.pumpWidget(
          createBluetoothTestWidget(
            bluetoothBloc: mockBluetoothBloc,
            child: Builder(
              builder: (context) => TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => BluetoothDeviceDetailScreen(
                      macAddress: tConnectedDevice.macAddress,
                      title: tConnectedDevice.name,
                    ),
                  ),
                ),
                child: const Text('previous page'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('previous page'));
        await tester.pumpAndSettle();
        expect(find.byType(BluetoothDeviceDetailScreen), findsOneWidget);
      }

      setUp(() {
        states = StreamController<BluetoothState>();
        whenListen(
          mockBluetoothBloc,
          states.stream,
          initialState: const BluetoothState(
            isBluetoothOn: true,
            pairedDevices: [tConnectedDevice],
          ),
        );
      });

      tearDown(() => states.close());

      testWidgets('goes back to the previous page', (tester) async {
        await openDetailScreen(tester);

        // Bluetooth turned off elsewhere, e.g. from quick settings.
        states.add(const BluetoothState());
        await tester.pumpAndSettle();

        expect(find.byType(BluetoothDeviceDetailScreen), findsNothing);
        expect(find.text('previous page'), findsOneWidget);
      });

      testWidgets('closes the forget sheet too and goes back', (tester) async {
        await openDetailScreen(tester);

        await tester.tap(findIconButton(SettingIcons.delete));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('forget_device_confirm_button')),
          findsOneWidget,
        );

        states.add(const BluetoothState());
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('forget_device_confirm_button')),
          findsNothing,
        );
        expect(find.byType(BluetoothDeviceDetailScreen), findsNothing);
        expect(find.text('previous page'), findsOneWidget);
        verifyNever(() => mockBluetoothBloc.add(any()));
      });

      testWidgets('does not go back twice after forgetting it', (tester) async {
        await openDetailScreen(tester);

        await tester.tap(findIconButton(SettingIcons.delete));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('forget_device_confirm_button')));
        await tester.pump();

        // BlueZ removes the device while the screen is still closing.
        states.add(const BluetoothState(isBluetoothOn: true));
        await tester.pumpAndSettle();

        expect(find.byType(BluetoothDeviceDetailScreen), findsNothing);
        expect(find.text('previous page'), findsOneWidget);
      });
    });

    testWidgets('cancelling forget keeps the device and the screen', (
      WidgetTester tester,
    ) async {
      when(() => mockBluetoothBloc.state).thenReturn(
        const BluetoothState(
          isBluetoothOn: true,
          pairedDevices: [tConnectedDevice],
        ),
      );

      await tester.pumpWidget(
        createBluetoothTestWidget(
          bluetoothBloc: mockBluetoothBloc,
          child: BluetoothDeviceDetailScreen(
            macAddress: tConnectedDevice.macAddress,
            title: tConnectedDevice.name,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(findIconButton(SettingIcons.delete));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('forget_device_cancel_button')));
      await tester.pumpAndSettle();

      final context = tester.element(find.byType(BluetoothDeviceDetailScreen));
      final l10n = AppLocalizations.of(context)!;

      verifyNever(() => mockBluetoothBloc.add(any()));
      expect(find.text(l10n.forgetDeviceDescription), findsNothing);
      expect(find.byType(BluetoothDeviceDetailScreen), findsOneWidget);
    });

    testWidgets('shows battery row when battery level is reported', (
      WidgetTester tester,
    ) async {
      final device = tConnectedDevice.copyWith(batteryPercentage: 45);
      when(() => mockBluetoothBloc.state).thenReturn(
        BluetoothState(isBluetoothOn: true, pairedDevices: [device]),
      );

      await tester.pumpWidget(
        createBluetoothTestWidget(
          bluetoothBloc: mockBluetoothBloc,
          child: BluetoothDeviceDetailScreen(
            macAddress: device.macAddress,
            title: device.name,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final context = tester.element(find.byType(BluetoothDeviceDetailScreen));
      final l10n = AppLocalizations.of(context)!;

      expect(find.text(l10n.battery), findsOneWidget);
      expect(find.text(l10n.batteryPercentage(45)), findsOneWidget);
    });

    testWidgets('hides battery row when battery level is not reported', (
      WidgetTester tester,
    ) async {
      when(() => mockBluetoothBloc.state).thenReturn(
        const BluetoothState(
          isBluetoothOn: true,
          pairedDevices: [tConnectedDevice],
        ),
      );

      await tester.pumpWidget(
        createBluetoothTestWidget(
          bluetoothBloc: mockBluetoothBloc,
          child: BluetoothDeviceDetailScreen(
            macAddress: tConnectedDevice.macAddress,
            title: tConnectedDevice.name,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final context = tester.element(find.byType(BluetoothDeviceDetailScreen));
      final l10n = AppLocalizations.of(context)!;

      expect(find.text(l10n.battery), findsNothing);
    });

    for (final type in [
      BluetoothDeviceType.mobile,
      BluetoothDeviceType.computer,
    ]) {
      testWidgets('hides battery row for ${type.name} devices', (
        WidgetTester tester,
      ) async {
        final device = tConnectedDevice.copyWith(
          type: type,
          batteryPercentage: 40,
        );
        when(() => mockBluetoothBloc.state).thenReturn(
          BluetoothState(isBluetoothOn: true, pairedDevices: [device]),
        );

        await tester.pumpWidget(
          createBluetoothTestWidget(
            bluetoothBloc: mockBluetoothBloc,
            child: BluetoothDeviceDetailScreen(
              macAddress: device.macAddress,
              title: device.name,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final context = tester.element(
          find.byType(BluetoothDeviceDetailScreen),
        );
        final l10n = AppLocalizations.of(context)!;

        expect(find.text(l10n.battery), findsNothing);
        expect(find.textContaining('%'), findsNothing);
      });
    }

    testWidgets('shows MAC address row', (WidgetTester tester) async {
      when(() => mockBluetoothBloc.state).thenReturn(
        const BluetoothState(
          isBluetoothOn: true,
          pairedDevices: [tConnectedDevice],
        ),
      );

      await tester.pumpWidget(
        createBluetoothTestWidget(
          bluetoothBloc: mockBluetoothBloc,
          child: BluetoothDeviceDetailScreen(
            macAddress: tConnectedDevice.macAddress,
            title: tConnectedDevice.name,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final context = tester.element(find.byType(BluetoothDeviceDetailScreen));
      final l10n = AppLocalizations.of(context)!;

      expect(find.text(l10n.macAddress), findsOneWidget);
      expect(find.text(tConnectedDevice.macAddress), findsOneWidget);
    });

    testWidgets('hides MAC address row when address is empty', (
      WidgetTester tester,
    ) async {
      final device = tConnectedDevice.copyWith(macAddress: '');
      when(() => mockBluetoothBloc.state).thenReturn(
        BluetoothState(isBluetoothOn: true, pairedDevices: [device]),
      );

      await tester.pumpWidget(
        createBluetoothTestWidget(
          bluetoothBloc: mockBluetoothBloc,
          child: const BluetoothDeviceDetailScreen(
            macAddress: '',
            title: 'Headphones Pro',
          ),
        ),
      );
      await tester.pumpAndSettle();

      final context = tester.element(find.byType(BluetoothDeviceDetailScreen));
      final l10n = AppLocalizations.of(context)!;

      expect(find.text(l10n.macAddress), findsNothing);
    });

    testWidgets('shows localized type for new device types', (
      WidgetTester tester,
    ) async {
      final labels = <BluetoothDeviceType, String Function(AppLocalizations)>{
        BluetoothDeviceType.keyboard: (l10n) => l10n.keyboardType,
        BluetoothDeviceType.mouse: (l10n) => l10n.mouseType,
        BluetoothDeviceType.gamepad: (l10n) => l10n.gamepadType,
        BluetoothDeviceType.pen: (l10n) => l10n.penType,
        BluetoothDeviceType.camera: (l10n) => l10n.cameraType,
        BluetoothDeviceType.printer: (l10n) => l10n.printerType,
      };

      for (final entry in labels.entries) {
        final device = tConnectedDevice.copyWith(type: entry.key);
        when(() => mockBluetoothBloc.state).thenReturn(
          BluetoothState(isBluetoothOn: true, pairedDevices: [device]),
        );

        await tester.pumpWidget(
          createBluetoothTestWidget(
            bluetoothBloc: mockBluetoothBloc,
            child: BluetoothDeviceDetailScreen(
              key: ValueKey(entry.key),
              macAddress: device.macAddress,
              title: device.name,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final context = tester.element(
          find.byType(BluetoothDeviceDetailScreen),
        );
        final l10n = AppLocalizations.of(context)!;

        expect(find.text(entry.value(l10n).toUpperCase()), findsOneWidget);
      }
    });
  });
}

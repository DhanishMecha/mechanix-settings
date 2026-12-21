import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nm/nm.dart';
import 'package:widgets/widgets.dart';

import 'package:mechanix_settings/core/constants/icons.dart';
import 'package:mechanix_settings/features/wireless/blocs/wireless_bloc.dart';
import 'package:mechanix_settings/features/wireless/data/models/enums.dart';
import 'package:mechanix_settings/features/wireless/presentation/screens/add_network.dart';
import 'package:mechanix_settings/features/wireless/presentation/screens/manage_network.dart';
import 'package:mechanix_settings/features/wireless/presentation/screens/network_detail.dart';
import 'package:mechanix_settings/features/wireless/presentation/widgets/network_list_item.dart';
import 'package:mechanix_settings/features/wireless/presentation/widgets/wireless/wireless_body.dart';
import '../helpers/wireless_test_helpers.dart';

void main() {
  late MockWirelessBloc mockWirelessBloc;

  setUpAll(() {
    registerWirelessFallbackValues();
  });

  setUp(() {
    mockWirelessBloc = MockWirelessBloc();
  });

  Future<void> pumpBody(
    WidgetTester tester,
    WirelessState state, {
    bool settle = true,
  }) async {
    when(() => mockWirelessBloc.state).thenReturn(state);

    await tester.pumpWidget(
      createWirelessTestWidget(
        wirelessBloc: mockWirelessBloc,
        child: const Scaffold(body: WirelessBody()),
      ),
    );
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
  }

  group('WirelessBody Widget Tests', () {
    group('Wi-Fi toggle', () {
      testWidgets('renders switch OFF and toggles to ON', (
        WidgetTester tester,
      ) async {
        await pumpBody(tester, const WirelessState(isWirelessOn: false));
        final l10n = l10nOf(tester, find.byType(WirelessBody));

        expect(find.text(l10n.wifi.toUpperCase()), findsOneWidget);

        final switchFinder = find.byType(MechanixSwitch);
        expect(switchFinder, findsOneWidget);
        expect(tester.widget<MechanixSwitch>(switchFinder).value, isFalse);

        await tester.tap(switchFinder);
        await tester.pump();

        verify(
          () => mockWirelessBloc.add(const ToggleWirelessPower(true)),
        ).called(1);
      });

      testWidgets('renders switch ON and toggles to OFF', (
        WidgetTester tester,
      ) async {
        await pumpBody(tester, const WirelessState(isWirelessOn: true));

        final switchFinder = find.byType(MechanixSwitch);
        expect(tester.widget<MechanixSwitch>(switchFinder).value, isTrue);

        await tester.tap(switchFinder);
        await tester.pump();

        verify(
          () => mockWirelessBloc.add(const ToggleWirelessPower(false)),
        ).called(1);
      });

      testWidgets('hides network sections when Wi-Fi is OFF', (
        WidgetTester tester,
      ) async {
        await pumpBody(
          tester,
          const WirelessState(
            isWirelessOn: false,
            myNetworks: [tConnectedNetwork, tSavedNetwork],
            availableNetworks: [tSecuredAvailableNetwork],
            connectedNetworkName: 'OfficeWifi 1',
          ),
        );

        expect(
          find.byKey(const ValueKey('connected_OfficeWifi 1')),
          findsNothing,
        );
        expect(find.byKey(const ValueKey('my_networks')), findsNothing);
        expect(find.byKey(const ValueKey('available_networks')), findsNothing);
        expect(find.byKey(const ValueKey('join_network_tile')), findsNothing);
        expect(find.byKey(const ValueKey('manage_network_tile')), findsNothing);
      });
    });

    group('Connected network', () {
      testWidgets('displays connected network and opens details on gear', (
        WidgetTester tester,
      ) async {
        await pumpBody(
          tester,
          const WirelessState(
            isWirelessOn: true,
            connectedNetworkName: 'OfficeWifi 1',
            myNetworks: [tConnectedNetwork, tSavedNetwork],
            savedNetworks: [tConnectedNetwork, tSavedNetwork],
          ),
        );

        final connectedTile = find.byKey(
          const ValueKey('connected_OfficeWifi 1'),
        );
        expect(connectedTile, findsOneWidget);
        expect(find.text('OfficeWifi 1'), findsOneWidget);
        expect(
          find.descendant(
            of: connectedTile,
            matching: findImageIconWithAsset(SettingIcons.ellipse),
          ),
          findsOneWidget,
        );

        final settingsButton = find.descendant(
          of: connectedTile,
          matching: find.byType(MechanixIconButton),
        );
        expect(settingsButton, findsOneWidget);

        await tester.tap(settingsButton);
        await tester.pumpAndSettle();

        expect(find.byType(NetworkDetailScreen), findsOneWidget);
      });

      testWidgets('connected network is not repeated in My networks', (
        WidgetTester tester,
      ) async {
        await pumpBody(
          tester,
          const WirelessState(
            isWirelessOn: true,
            connectedNetworkName: 'OfficeWifi 1',
            myNetworks: [tConnectedNetwork, tSavedNetwork],
          ),
        );

        expect(
          find.descendant(
            of: find.byKey(const ValueKey('my_networks')),
            matching: find.text('OfficeWifi 1'),
          ),
          findsNothing,
        );
      });

      testWidgets('tapping the connected network does not reconnect', (
        WidgetTester tester,
      ) async {
        await pumpBody(
          tester,
          const WirelessState(
            isWirelessOn: true,
            connectedNetworkName: 'OfficeWifi 1',
            myNetworks: [tConnectedNetwork],
          ),
        );

        await tester.tap(find.text('OfficeWifi 1'));
        await tester.pump();

        verifyNever(
          () => mockWirelessBloc.add(any(that: isA<ConnectToNetworkEvent>())),
        );
      });

      testWidgets('shows No Internet subtitle when connectivity is none', (
        WidgetTester tester,
      ) async {
        await pumpBody(
          tester,
          const WirelessState(
            isWirelessOn: true,
            connectedNetworkName: 'OfficeWifi 1',
            connectivityState: NetworkManagerConnectivityState.none,
            myNetworks: [tConnectedNetwork],
          ),
        );
        final l10n = l10nOf(tester, find.byType(WirelessBody));

        expect(
          find.descendant(
            of: find.byKey(const ValueKey('connected_OfficeWifi 1')),
            matching: find.text(l10n.noInternetConnection),
          ),
          findsOneWidget,
        );
      });

      testWidgets('hides No Internet subtitle when connectivity is full', (
        WidgetTester tester,
      ) async {
        await pumpBody(
          tester,
          const WirelessState(
            isWirelessOn: true,
            connectedNetworkName: 'OfficeWifi 1',
            connectivityState: NetworkManagerConnectivityState.full,
            myNetworks: [tConnectedNetwork],
          ),
        );
        final l10n = l10nOf(tester, find.byType(WirelessBody));

        expect(find.text(l10n.noInternetConnection), findsNothing);
      });
    });

    group('Connecting network', () {
      testWidgets('shows a separate connecting tile for a hidden network', (
        WidgetTester tester,
      ) async {
        await pumpBody(
          tester,
          const WirelessState(
            isWirelessOn: true,
            connectingNetworkName: 'HiddenWifi',
          ),
          settle: false,
        );

        final connectingTile = find.byKey(
          const ValueKey('connecting_HiddenWifi'),
        );
        expect(connectingTile, findsOneWidget);
        expect(
          find.descendant(
            of: connectingTile,
            matching: find.byType(CircularProgressIndicator),
          ),
          findsOneWidget,
        );
      });

      testWidgets(
        'does not add a connecting tile for a network already listed',
        (WidgetTester tester) async {
          await pumpBody(
            tester,
            const WirelessState(
              isWirelessOn: true,
              connectingNetworkName: 'OfficeWifi 3',
              availableNetworks: [tSecuredAvailableNetwork],
            ),
            settle: false,
          );

          expect(
            find.byKey(const ValueKey('connecting_OfficeWifi 3')),
            findsNothing,
          );
          // The list item itself shows the progress instead.
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('OfficeWifi 3')),
              matching: find.byType(CircularProgressIndicator),
            ),
            findsOneWidget,
          );
        },
      );
    });

    group('My networks', () {
      testWidgets(
        'shows count [01], connects saved network without password and opens details on gear',
        (WidgetTester tester) async {
          await pumpBody(
            tester,
            const WirelessState(
              isWirelessOn: true,
              connectedNetworkName: 'OfficeWifi 1',
              myNetworks: [tConnectedNetwork, tSavedNetwork],
              savedNetworks: [tConnectedNetwork, tSavedNetwork],
            ),
          );
          final l10n = l10nOf(tester, find.byType(WirelessBody));

          final myNetworks = find.byKey(const ValueKey('my_networks'));
          expect(myNetworks, findsOneWidget);
          expect(find.text(l10n.myNetworks), findsOneWidget);
          expect(find.text('[01]'), findsOneWidget);
          expect(find.text('OfficeWifi 2'), findsOneWidget);

          await tester.tap(find.text('OfficeWifi 2'));
          await tester.pump();

          verify(
            () => mockWirelessBloc.add(
              const ConnectToNetworkEvent('OfficeWifi 2'),
            ),
          ).called(1);

          final settingsButton = find.descendant(
            of: myNetworks,
            matching: findIconButtonWithAsset(SettingIcons.setting),
          );
          expect(settingsButton, findsOneWidget);

          await tester.tap(settingsButton);
          await tester.pumpAndSettle();

          expect(find.byType(NetworkDetailScreen), findsOneWidget);
        },
      );

      testWidgets('shows count [00] when there are no other saved networks', (
        WidgetTester tester,
      ) async {
        await pumpBody(tester, const WirelessState(isWirelessOn: true));

        expect(
          find.descendant(
            of: find.byKey(const ValueKey('my_networks')),
            matching: find.text('[00]'),
          ),
          findsOneWidget,
        );
      });
    });

    group('Available networks', () {
      testWidgets('shows count [02] and no gear icons', (
        WidgetTester tester,
      ) async {
        await pumpBody(
          tester,
          const WirelessState(
            isWirelessOn: true,
            connectedNetworkName: 'OfficeWifi 1',
            myNetworks: [tConnectedNetwork],
            availableNetworks: [
              tSecuredAvailableNetwork,
              tOpenAvailableNetwork,
            ],
          ),
        );
        final l10n = l10nOf(tester, find.byType(WirelessBody));

        final available = find.byKey(const ValueKey('available_networks'));
        expect(available, findsOneWidget);
        expect(find.text(l10n.avaialableNetworks), findsOneWidget);
        expect(find.text('[02]'), findsOneWidget);
        expect(find.text('OfficeWifi 3'), findsOneWidget);
        expect(find.text('OfficeWifi 4'), findsOneWidget);

        expect(
          find.descendant(
            of: available,
            matching: findIconButtonWithAsset(SettingIcons.setting),
          ),
          findsNothing,
        );
      });

      testWidgets('tapping an open network connects directly', (
        WidgetTester tester,
      ) async {
        await pumpBody(
          tester,
          const WirelessState(
            isWirelessOn: true,
            availableNetworks: [tOpenAvailableNetwork],
          ),
        );

        await tester.tap(find.text('OfficeWifi 4'));
        await tester.pumpAndSettle();

        verify(
          () =>
              mockWirelessBloc.add(const ConnectToNetworkEvent('OfficeWifi 4')),
        ).called(1);
      });

      testWidgets(
        'shows progress indicator instead of refresh while scanning',
        (WidgetTester tester) async {
          await pumpBody(
            tester,
            const WirelessState(
              isWirelessOn: true,
              isScanning: true,
              availableNetworks: [tSecuredAvailableNetwork],
            ),
            settle: false,
          );

          final available = find.byKey(const ValueKey('available_networks'));
          expect(
            find.descendant(
              of: available,
              matching: find.byType(CircularProgressIndicator),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: available,
              matching: findIconButtonWithAsset(SettingIcons.refresh),
            ),
            findsNothing,
          );
        },
      );

      testWidgets('tapping refresh restarts Wi-Fi scanning', (
        WidgetTester tester,
      ) async {
        await pumpBody(
          tester,
          const WirelessState(
            isWirelessOn: true,
            availableNetworks: [tSecuredAvailableNetwork],
          ),
        );

        final refresh = find.descendant(
          of: find.byKey(const ValueKey('available_networks')),
          matching: findIconButtonWithAsset(SettingIcons.refresh),
        );
        expect(refresh, findsOneWidget);

        await tester.tap(refresh);
        await tester.pump();

        verify(() => mockWirelessBloc.add(const ScanNetworks())).called(1);
        verifyNever(
          () => mockWirelessBloc.add(any(that: isA<ToggleWirelessPower>())),
        );
      });

      testWidgets(
        'tapping a secured network connects without a password: the secret '
        'agent asks for it',
        (WidgetTester tester) async {
          await pumpBody(
            tester,
            const WirelessState(
              isWirelessOn: true,
              availableNetworks: [tSecuredAvailableNetwork],
            ),
          );

          await tester.tap(find.text('OfficeWifi 3'));
          await tester.pumpAndSettle();

          verify(
            () => mockWirelessBloc.add(
              const ConnectToNetworkEvent('OfficeWifi 3'),
            ),
          ).called(1);
        },
      );
    });

    group('Join and manage tiles', () {
      testWidgets('tapping Join Network opens AddNetworkPage', (
        WidgetTester tester,
      ) async {
        await pumpBody(tester, const WirelessState(isWirelessOn: true));
        final l10n = l10nOf(tester, find.byType(WirelessBody));

        final joinTile = find.byKey(const ValueKey('join_network_tile'));
        expect(joinTile, findsOneWidget);
        expect(find.text(l10n.joinNetworkTitle), findsOneWidget);

        await tester.ensureVisible(joinTile);
        await tester.tap(joinTile);
        await tester.pumpAndSettle();

        expect(find.byType(AddNetworkPage), findsOneWidget);
      });

      testWidgets('tapping Manage Networks opens ManageNetworksScreen', (
        WidgetTester tester,
      ) async {
        await pumpBody(tester, const WirelessState(isWirelessOn: true));
        final l10n = l10nOf(tester, find.byType(WirelessBody));

        final manageTile = find.byKey(const ValueKey('manage_network_tile'));
        expect(manageTile, findsOneWidget);
        expect(find.text(l10n.manageNetworks), findsOneWidget);

        await tester.ensureVisible(manageTile);
        await tester.tap(manageTile);
        await tester.pumpAndSettle();

        expect(find.byType(ManageNetworksScreen), findsOneWidget);
      });
    });

    group('Captive portal', () {
      testWidgets(
        'dispatches OpenCaptivePortal once a connected network enters portal state',
        (WidgetTester tester) async {
          const initial = WirelessState(
            isWirelessOn: true,
            connectedNetworkName: 'OfficeWifi 1',
            myNetworks: [tConnectedNetwork],
          );

          whenListen(
            mockWirelessBloc,
            Stream.fromIterable([
              initial.copyWith(isCaptivePortal: true),
              // Further updates while still in portal state must not re-open.
              initial.copyWith(isCaptivePortal: true, isScanning: true),
            ]),
            initialState: initial,
          );

          await tester.pumpWidget(
            createWirelessTestWidget(
              wirelessBloc: mockWirelessBloc,
              child: const Scaffold(body: WirelessBody()),
            ),
          );
          await tester.pump();
          await tester.pump();

          verify(
            () => mockWirelessBloc.add(const OpenCaptivePortal()),
          ).called(1);
        },
      );

      testWidgets('does not open captive portal without a connected network', (
        WidgetTester tester,
      ) async {
        const initial = WirelessState(isWirelessOn: true);

        whenListen(
          mockWirelessBloc,
          Stream.fromIterable([initial.copyWith(isCaptivePortal: true)]),
          initialState: initial,
        );

        await tester.pumpWidget(
          createWirelessTestWidget(
            wirelessBloc: mockWirelessBloc,
            child: const Scaffold(body: WirelessBody()),
          ),
        );
        await tester.pump();
        await tester.pump();

        verifyNever(() => mockWirelessBloc.add(const OpenCaptivePortal()));
      });
    });

    testWidgets(
      'connected network settings opens NetworkDetailScreen with a forget '
      'button and no overflow menu',
      (WidgetTester tester) async {
        await pumpBody(
          tester,
          const WirelessState(
            isWirelessOn: true,
            connectedNetworkName: 'OfficeWifi 1',
            savedNetworks: [tConnectedNetwork],
            myNetworks: [tConnectedNetwork],
          ),
        );

        await tester.tap(
          find.descendant(
            of: find.byKey(const ValueKey('connected_OfficeWifi 1')),
            matching: find.byType(MechanixIconButton),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(NetworkDetailScreen), findsOneWidget);

        expect(
          find.byKey(const Key('network_detail_forget_button')),
          findsOneWidget,
        );
        expect(findIconButtonWithAsset(SettingIcons.moreVert), findsNothing);
      },
    );

    group('Rebuilds', () {
      testWidgets('rows are not rebuilt when only live signal data changes', (
        WidgetTester tester,
      ) async {
        const initial = WirelessState(
          isWirelessOn: true,
          connectedNetworkName: 'OfficeWifi 1',
          savedNetworks: [tConnectedNetwork, tSavedNetwork],
          myNetworks: [tConnectedNetwork, tSavedNetwork],
          availableNetworks: [tSecuredAvailableNetwork],
        );
        final controller = StreamController<WirelessState>();
        addTearDown(controller.close);
        whenListen(mockWirelessBloc, controller.stream, initialState: initial);

        await tester.pumpWidget(
          createWirelessTestWidget(
            wirelessBloc: mockWirelessBloc,
            child: const Scaffold(body: WirelessBody()),
          ),
        );
        await tester.pump();

        NetworkListItem row(String name) =>
            tester.widget<NetworkListItem>(find.byKey(ValueKey(name)));
        final savedBefore = row(tSavedNetwork.name);
        final availableBefore = row(tSecuredAvailableNetwork.name);

        // Same signal bucket, different raw strength / speed / frequency.
        controller.add(
          initial.copyWith(
            savedNetworks: [
              tConnectedNetwork.copyWith(speedMbps: 433),
              tSavedNetwork.copyWith(rawSignalStrength: 55, frequency: 2412),
            ],
            myNetworks: [
              tConnectedNetwork.copyWith(speedMbps: 433),
              tSavedNetwork.copyWith(rawSignalStrength: 55, frequency: 2412),
            ],
            availableNetworks: [
              tSecuredAvailableNetwork.copyWith(rawSignalStrength: 61),
            ],
          ),
        );
        await tester.pump();

        expect(identical(row(tSavedNetwork.name), savedBefore), isTrue);
        expect(
          identical(row(tSecuredAvailableNetwork.name), availableBefore),
          isTrue,
        );

        // Crossing a signal bucket changes the icon, so the row rebuilds.
        controller.add(
          initial.copyWith(
            availableNetworks: [
              tSecuredAvailableNetwork.copyWith(signalLevel: 3),
            ],
          ),
        );
        await tester.pump();

        expect(
          row(tSecuredAvailableNetwork.name).signalType,
          WifiSignalType.highLocked,
        );
      });
    });
  });
}

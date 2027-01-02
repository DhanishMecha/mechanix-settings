import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mechanix_settings/features/wireless/blocs/wireless_bloc.dart';
import 'package:mechanix_settings/features/wireless/data/models/wifi_adapter.dart';
import 'package:mechanix_settings/features/wireless/presentation/widgets/wireless/wifi_adapter_tile.dart';
import 'package:mechanix_settings/features/wireless/presentation/widgets/wireless/wireless_body.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/wireless_test_helpers.dart';

void main() {
  late MockWirelessBloc bloc;

  const wlan0 = WifiAdapter(
    interface: 'wlan0',
    address: '80:A1:97:50:15:68',
    isInUse: true,
  );
  const wlan1 = WifiAdapter(interface: 'wlan1', address: '00:1A:7D:DA:71:13');

  setUpAll(registerWirelessFallbackValues);

  Future<void> pump(WidgetTester tester, WirelessState state) async {
    bloc = MockWirelessBloc();
    when(() => bloc.state).thenReturn(state);
    await tester.pumpWidget(
      createWirelessTestWidget(
        wirelessBloc: bloc,
        child: const Scaffold(body: WirelessBody()),
      ),
    );
    await tester.pump();
  }

  testWidgets('hidden with a single adapter', (tester) async {
    await pump(
      tester,
      const WirelessState(isWirelessOn: true, adapters: [wlan0]),
    );

    expect(find.text('Adapter'), findsNothing);
  });

  testWidgets('hidden while Wi-Fi is off', (tester) async {
    await pump(tester, const WirelessState(adapters: [wlan0, wlan1]));

    expect(find.text('Adapter'), findsNothing);
  });

  testWidgets('switches to the adapter chosen in the sheet', (tester) async {
    await pump(
      tester,
      const WirelessState(isWirelessOn: true, adapters: [wlan0, wlan1]),
    );
    expect(find.text('Adapter'), findsOneWidget);

    await tester.tap(find.text('wlan0'));
    await tester.pumpAndSettle();
    expect(find.text(wlan0.address), findsOneWidget);

    await tester.tap(find.text(wlan1.address));
    await tester.pumpAndSettle();

    verify(() => bloc.add(const SelectWifiAdapter('wlan1'))).called(1);
    expect(find.byType(WifiAdapterSheet), findsNothing);
  });

  testWidgets('keeps the adapter while connecting', (tester) async {
    await pump(
      tester,
      const WirelessState(
        isWirelessOn: true,
        adapters: [wlan0, wlan1],
        connectingNetworkName: 'Home',
      ),
    );
    await tester.tap(find.text('wlan0'));
    // The connecting network's loader never settles.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Wait for Home to finish connecting'), findsOneWidget);

    await tester.tap(find.text('wlan1'));
    await tester.pump(const Duration(seconds: 1));

    verifyNever(() => bloc.add(any()));
    expect(find.byType(WifiAdapterSheet), findsOneWidget);
  });
}

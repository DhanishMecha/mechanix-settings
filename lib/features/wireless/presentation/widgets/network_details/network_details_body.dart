import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:mechanix_settings/features/wireless/presentation/widgets/network_details/dns_section.dart';
import 'package:mechanix_settings/features/wireless/presentation/widgets/network_details/ip_sections.dart';
import 'package:mechanix_settings/features/wireless/presentation/widgets/network_details/network_info_tiles.dart';
import 'package:mechanix_settings/features/wireless/presentation/widgets/network_details/network_switch_tiles.dart';
import 'package:mechanix_settings/features/wireless/presentation/widgets/network_details/password_tile.dart';
import 'package:mechanix_settings/features/wireless/presentation/widgets/network_details/wireless_address_tile.dart';
import 'package:widgets/widgets.dart';

/// Body of the network details page.
///
/// Each row/section is its own widget that selects only the [WifiNetwork]
/// fields it renders from [WirelessBloc]. Periodic scans that change e.g. the
/// signal strength rebuild just the signal row instead of the whole page.
class NetworkDetailsBody extends StatelessWidget {
  final String networkName;

  const NetworkDetailsBody({super.key, required this.networkName});

  @override
  Widget build(BuildContext context) {
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(
        dragDevices: {PointerDeviceKind.touch, PointerDeviceKind.mouse},
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Password
            PasswordTile(networkName: networkName),
            // 2. Wireless address
            WirelessAddressTile(networkName: networkName),
            const MechanixDivider(indent: 24, endIndent: 24),
            // 3. Signal strength
            SignalStrengthTile(networkName: networkName),
            // 4. Link speed
            LinkSpeedTile(networkName: networkName),
            // 5. Security
            SecurityTile(networkName: networkName),
            const MechanixDivider(indent: 24, endIndent: 24),
            // 6. Connect automatically
            AutoJoinTile(networkName: networkName),
            const MechanixDivider(indent: 24, endIndent: 24),
            // 7. Low Data Mode
            LowDataModeTile(networkName: networkName),
            const SizedBox(height: 8),
            DisconnectedNotice(networkName: networkName),
            // 8. IPv4 Address (Expandable)
            IPv4Section(networkName: networkName),
            // 9. IPv6 Address (Expandable)
            IPv6Section(networkName: networkName),
            // 10. DNS (Expandable)
            DnsSection(networkName: networkName),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

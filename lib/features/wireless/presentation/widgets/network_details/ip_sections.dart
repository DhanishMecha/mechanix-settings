import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/features/wireless/blocs/wireless_bloc.dart';
import 'package:mechanix_settings/features/wireless/data/models/enums.dart';
import 'package:mechanix_settings/features/wireless/presentation/widgets/network_details/detail_rows.dart';
import 'package:mechanix_settings/features/wireless/presentation/widgets/network_details/ipv4_address.dart';
import 'package:mechanix_settings/features/wireless/presentation/widgets/network_details/ipv6_address.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';

class IPv4Section extends StatelessWidget {
  final String networkName;

  const IPv4Section({super.key, required this.networkName});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return NetworkSelector<
      ({
        bool isConnected,
        IPv4ConfigType configType,
        String ipAddress,
        String subnetMask,
        String router,
      })
    >(
      networkName: networkName,
      select: (network) => (
        isConnected: network.isConnected,
        configType: network.ipConfigType,
        ipAddress: network.ipAddress,
        subnetMask: network.subnetMask,
        router: network.router,
      ),
      builder: (context, data) {
        String orDash(String value) => value.isNotEmpty ? value : '-';

        return ExpandableSection(
          tileKey: const ValueKey('ipv4_address_tile'),
          label: l10n.ipv4Address,
          isConnected: data.isConnected,
          childrenBuilder: () => [
            ConfigureRow(
              label: l10n.configureIp,
              value: data.configType.label(l10n),
              onTap: () {
                final bloc = context.read<WirelessBloc>();
                final network = currentNetwork(context, networkName);

                IPv4AddressBottomSheet.show(
                  context: context,
                  network: network,
                  currentConfig: network.ipConfigType,
                  ipAddress: network.ipAddress,
                  gateway: network.router,
                  subnetMask: network.subnetMask,
                  onSaved: (result) {
                    bloc.add(
                      UpdateIPSettingsEvent(
                        network: network,
                        ipConfigType: result.configType,
                        ipAddress: result.ipAddress,
                        subnetMask: result.subnetMask,
                        router: result.gateway,
                      ),
                    );
                  },
                );
              },
            ),
            // Shown for both manual and automatic (DHCP-assigned values).
            // Sections are only populated while connected, so every row is
            // shown, with '-' for missing values.
            ValueRow(label: l10n.ipAddressLabel, value: orDash(data.ipAddress)),
            ValueRow(
              label: l10n.subnetMaskLabel,
              value: orDash(data.subnetMask),
            ),
            ValueRow(label: l10n.routerLabel, value: orDash(data.router)),
          ],
        );
      },
    );
  }
}

class IPv6Section extends StatelessWidget {
  final String networkName;

  const IPv6Section({super.key, required this.networkName});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return NetworkSelector<
      ({
        bool isConnected,
        IPv6ConfigType configType,
        String address,
        int prefix,
        String gateway,
      })
    >(
      networkName: networkName,
      select: (network) => (
        isConnected: network.isConnected,
        configType: network.ipv6ConfigType,
        address: network.ipv6Address,
        prefix: network.ipv6Prefix,
        gateway: network.ipv6Gateway,
      ),
      builder: (context, data) {
        return ExpandableSection(
          tileKey: const ValueKey('ipv6_address_tile'),
          label: l10n.ipv6Address,
          isConnected: data.isConnected,
          childrenBuilder: () => [
            ConfigureRow(
              label: l10n.configureIpv6,
              value: data.configType.label(l10n),
              onTap: () {
                final bloc = context.read<WirelessBloc>();
                final network = currentNetwork(context, networkName);

                IPv6AddressBottomSheet.show(
                  context: context,
                  network: network,
                  currentConfig: network.ipv6ConfigType,
                  ipAddress: network.ipv6Address,
                  prefix: network.ipv6Prefix,
                  gateway: network.ipv6Gateway,
                  onSaved: (result) {
                    bloc.add(
                      UpdateIPv6SettingsEvent(
                        network: network,
                        ipv6ConfigType: result.configType,
                        ipv6Address: result.ipAddress,
                        ipv6Prefix: result.prefix,
                        ipv6Gateway: result.gateway,
                      ),
                    );
                  },
                );
              },
            ),
            // Shown for both manual and automatic (SLAAC/DHCPv6-assigned
            // values); rows without a value are hidden.
            if (data.address.isNotEmpty) ...[
              ScrollableValueRow(
                label: l10n.ipv6AddressLabel,
                value: data.address,
              ),
              if (data.prefix != 0)
                ValueRow(
                  label: l10n.ipv6PrefixLabel,
                  value: data.prefix.toString(),
                ),
            ],
            if (data.gateway.isNotEmpty)
              ScrollableValueRow(
                label: l10n.ipv6GatewayLabel,
                value: data.gateway,
              ),
          ],
        );
      },
    );
  }
}

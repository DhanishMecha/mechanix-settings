import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/features/wireless/blocs/wireless_bloc.dart';
import 'package:mechanix_settings/features/wireless/data/models/enums.dart';
import 'package:mechanix_settings/features/wireless/presentation/widgets/network_details/detail_rows.dart';
import 'package:mechanix_settings/features/wireless/presentation/widgets/network_details/dns.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';

/// Selected DNS data. Equatable so a new-but-equal server list coming from
/// a reload does not trigger a rebuild.
class _DnsData extends Equatable {
  final bool isConnected;
  final DNSConfigType configType;
  final List<String> servers;

  /// Servers in use right now (DHCP-assigned when automatic).
  final List<String> activeServers;

  const _DnsData({
    required this.isConnected,
    required this.configType,
    required this.servers,
    required this.activeServers,
  });

  List<String> get shownServers =>
      configType == DNSConfigType.manual ? servers : activeServers;

  @override
  List<Object?> get props => [isConnected, configType, servers, activeServers];
}

class DnsSection extends StatelessWidget {
  final String networkName;

  const DnsSection({super.key, required this.networkName});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return NetworkSelector<_DnsData>(
      networkName: networkName,
      select: (network) => _DnsData(
        isConnected: network.isConnected,
        configType: network.dnsConfigType,
        servers: network.dnsServers,
        activeServers: network.activeDnsServers,
      ),
      builder: (context, data) {
        return ExpandableSection(
          tileKey: const ValueKey('dns_tile'),
          label: l10n.dns,
          isConnected: data.isConnected,
          childrenBuilder: () => [
            ConfigureRow(
              label: l10n.configureDns,
              value: data.configType.label(l10n),
              onTap: () {
                final bloc = context.read<WirelessBloc>();
                final network = currentNetwork(context, networkName);

                DNSBottomSheet.show(
                  context: context,
                  network: network,
                  currentConfig: network.dnsConfigType,
                  servers: network.dnsServers,
                  onSaved: (result) {
                    bloc.add(
                      UpdateDNSSettingsEvent(
                        network: network,
                        dnsConfigType: result.configType,
                        dnsServers: result.servers,
                        dnsSearchDomains: result.searchDomains,
                      ),
                    );
                  },
                );
              },
            ),
            for (var i = 0; i < data.shownServers.length; i++)
              ValueRow(
                label: l10n.serverNumber(i + 1),
                value: data.shownServers[i],
              ),
          ],
        );
      },
    );
  }
}

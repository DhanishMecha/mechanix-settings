import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/features/wireless/blocs/wireless_bloc.dart';
import 'package:mechanix_settings/features/wireless/presentation/widgets/network_details/detail_rows.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';
import 'package:widgets/widgets.dart';

/// Switch row that is only interactive while the network is connected.
class _ConnectedSwitchTile extends StatelessWidget {
  final String label;
  final bool isConnected;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _ConnectedSwitchTile({
    required this.label,
    required this.isConnected,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final styles = DetailStyles.of(context);

    return MechanixListTile(
      contentPadding: detailRowPadding,
      label: Text(
        label,
        style: isConnected ? styles.title : styles.disabledTitle,
      ),
      trailingWidgets: [
        IgnorePointer(
          ignoring: !isConnected,
          child: MechanixSwitch(value: value, onChanged: onChanged),
        ),
      ],
      enabled: isConnected,
    );
  }
}

class AutoJoinTile extends StatelessWidget {
  final String networkName;

  const AutoJoinTile({super.key, required this.networkName});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return NetworkSelector<({bool isConnected, bool autoJoin})>(
      networkName: networkName,
      select: (network) =>
          (isConnected: network.isConnected, autoJoin: network.autoJoin),
      builder: (context, data) {
        return _ConnectedSwitchTile(
          label: l10n.connectAutomatically,
          isConnected: data.isConnected,
          value: data.autoJoin,
          onChanged: (val) {
            final network = currentNetwork(context, networkName);
            context.read<WirelessBloc>().add(
              UpdateNetworkSettingsEvent(network.copyWith(autoJoin: val)),
            );
          },
        );
      },
    );
  }
}

class LowDataModeTile extends StatelessWidget {
  final String networkName;

  const LowDataModeTile({super.key, required this.networkName});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return NetworkSelector<({bool isConnected, bool lowDataMode})>(
      networkName: networkName,
      select: (network) =>
          (isConnected: network.isConnected, lowDataMode: network.lowDataMode),
      builder: (context, data) {
        return _ConnectedSwitchTile(
          label: l10n.lowDataMode,
          isConnected: data.isConnected,
          value: data.lowDataMode,
          onChanged: (val) {
            final network = currentNetwork(context, networkName);
            context.read<WirelessBloc>().add(
              UpdateNetworkSettingsEvent(network.copyWith(lowDataMode: val)),
            );
          },
        );
      },
    );
  }
}

class DisconnectedNotice extends StatelessWidget {
  final String networkName;

  const DisconnectedNotice({super.key, required this.networkName});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;

    return NetworkSelector<bool>(
      networkName: networkName,
      select: (network) => network.isConnected,
      builder: (context, isConnected) {
        if (isConnected) return const SizedBox.shrink();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const MechanixDivider(indent: 24, endIndent: 24, space: 0),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: Text(
                l10n.advanceSettingsNotice,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: theme.colorScheme.onSecondaryContainer,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

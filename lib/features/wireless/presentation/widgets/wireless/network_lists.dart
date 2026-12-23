import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/core/constants/icons.dart';
import 'package:mechanix_settings/features/wireless/blocs/wireless_bloc.dart';
import 'package:mechanix_settings/features/wireless/presentation/screens/network_detail.dart';
import 'package:mechanix_settings/features/wireless/presentation/widgets/network_list_item.dart';
import 'package:mechanix_settings/features/wireless/presentation/widgets/wireless/network_row.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';
import 'package:widgets/widgets.dart';

/// Connects to the listed network named [name].
///
/// No password is asked for here: when NetworkManager needs one, it asks the
/// secret agent, which shows the password dialog.
void _connectToNetwork(BuildContext context, String name) {
  final bloc = context.read<WirelessBloc>();
  final state = bloc.state;

  if (state.connectedNetworkName == name) {
    return;
  }

  final isListed =
      state.myNetworks.any((n) => n.name == name) ||
      state.availableNetworks.any((n) => n.name == name);
  if (!isListed) {
    // The network disappeared from the lists since the row was built.
    return;
  }

  bloc.add(ConnectToNetworkEvent(name));
}

/// Section title with its network count, e.g. "My networks [03]".
class _SectionLabel extends StatelessWidget {
  final String title;
  final int count;

  const _SectionLabel({required this.title, required this.count});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final countStr = count.toString().padLeft(2, '0');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: context.textTheme.titleLarge?.copyWith(
              color: context.colorScheme.onSecondaryFixed,
              fontWeight: FontWeight.w400,
            ),
          ),
          const SizedBox(width: 4),
          Transform.translate(
            offset: const Offset(0, -4),
            child: Text(
              '[$countStr]',
              style: theme.textTheme.bodySmall?.copyWith(
                color: context.colorScheme.onSecondaryFixed,
                fontWeight: FontWeight.w400,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class MyNetworksList extends StatelessWidget {
  const MyNetworksList({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return BlocSelector<
      WirelessBloc,
      WirelessState,
      ({NetworkRows networks, String? connected, String? connecting})
    >(
      selector: (state) => (
        networks: NetworkRows.of(
          state.myNetworks.where((e) => e.name != state.connectedNetworkName),
        ),
        connected: state.connectedNetworkName,
        connecting: state.connectingNetworkName,
      ),
      builder: (context, state) {
        final myNetworks = state.networks.items;

        return MechanixExpandableListTile(
          key: const ValueKey('my_networks'),
          contentPadding: const EdgeInsets.symmetric(
            vertical: 0,
            horizontal: 24,
          ),
          label: _SectionLabel(
            title: l10n.myNetworks,
            count: myNetworks.length,
          ),
          showTopBorder: true,
          showBottomBorder: true,
          showAccordionButton: false,
          backgroundColor: context.colorScheme.surfaceContainerLowest,
          initiallyExpanded: true,
          children: myNetworks.map((network) {
            return NetworkListItem(
              key: ValueKey(network.name),
              name: network.name,
              signalType: network.signalType,
              isConnected: network.name == state.connected,
              isConnecting: network.name == state.connecting,
              isSelected: network.name == state.connecting,
              onTap: () => _connectToNetwork(context, network.name),
              onSettingsTap: () =>
                  NetworkDetailScreen.open(context, network.name),
            );
          }).toList(),
        );
      },
    );
  }
}

class AvailableNetworksList extends StatelessWidget {
  const AvailableNetworksList({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return BlocSelector<
      WirelessBloc,
      WirelessState,
      ({NetworkRows networks, String? connecting, bool isScanning})
    >(
      selector: (state) => (
        networks: NetworkRows.of(state.availableNetworks),
        connecting: state.connectingNetworkName,
        isScanning: state.isScanning,
      ),
      builder: (context, state) {
        final networks = state.networks.items;

        return MechanixExpandableListTile(
          key: const ValueKey('available_networks'),
          contentPadding: const EdgeInsets.symmetric(
            vertical: 0,
            horizontal: 24,
          ),
          label: _SectionLabel(
            title: l10n.availableNetworks,
            count: networks.length,
          ),
          showTopBorder: true,
          showBottomBorder: true,
          trailingWidgets: [
            state.isScanning
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        theme.colorScheme.primary,
                      ),
                      backgroundColor: theme.colorScheme.secondaryContainer,
                    ),
                  )
                : MechanixIconButton.standard(
                    type: IconButtonType.rounded,
                    size: IconButtonSize.small,
                    icon: ImageIcon(
                      const AssetImage(SettingIcons.refresh),
                      color: theme.colorScheme.onSurface,
                      size: 24,
                    ),
                    onPressed: () {
                      // Rescan only; the list refreshes from the
                      // AccessPoints change notifications.
                      context.read<WirelessBloc>().add(const ScanNetworks());
                    },
                  ),
          ],
          showAccordionButton: false,
          backgroundColor: context.colorScheme.surfaceContainerLowest,
          initiallyExpanded: true,
          children: networks.map((network) {
            return NetworkListItem(
              key: ValueKey(network.name),
              name: network.name,
              signalType: network.signalType,
              isConnected: false,
              isConnecting: network.name == state.connecting,
              isSelected: network.name == state.connecting,
              onTap: () => _connectToNetwork(context, network.name),
            );
          }).toList(),
        );
      },
    );
  }
}

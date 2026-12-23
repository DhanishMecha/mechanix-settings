import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/features/wireless/blocs/wireless_bloc.dart';
import 'package:mechanix_settings/features/wireless/data/models/wifi_network.dart';
import 'package:mechanix_settings/features/wireless/presentation/screens/network_detail.dart';
import 'package:mechanix_settings/features/wireless/presentation/widgets/network_list_item.dart';
import 'package:mechanix_settings/features/wireless/presentation/widgets/wireless/network_row.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';

class ConnectedNetworkTile extends StatelessWidget {
  const ConnectedNetworkTile({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return BlocSelector<
      WirelessBloc,
      WirelessState,
      ({NetworkRow? connected, bool hasNoInternet})
    >(
      selector: (state) {
        if (state.connectedNetworkName == null) {
          return (connected: null, hasNoInternet: false);
        }
        final net =
            state.myNetworks
                .where((n) => n.name == state.connectedNetworkName)
                .firstOrNull ??
            state.savedNetworks
                .where((n) => n.name == state.connectedNetworkName)
                .firstOrNull ??
            state.availableNetworks
                .where((n) => n.name == state.connectedNetworkName)
                .firstOrNull;
        return (
          connected: net == null ? null : NetworkRow.of(net),
          hasNoInternet: state.hasNoInternet,
        );
      },
      builder: (context, data) {
        final connected = data.connected;
        if (connected == null) {
          return const SizedBox.shrink();
        }

        return NetworkListItem(
          key: ValueKey('connected_${connected.name}'),
          name: connected.name,
          subtitle: data.hasNoInternet ? l10n.noInternetConnection : null,
          signalType: connected.signalType,
          isConnected: true,
          isConnecting: false,
          isSelected: false,
          onTap: () {},
          onSettingsTap: () =>
              NetworkDetailScreen.open(context, connected.name),
        );
      },
    );
  }
}

class ConnectingNetworkTile extends StatelessWidget {
  const ConnectingNetworkTile({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocSelector<WirelessBloc, WirelessState, NetworkRow?>(
      selector: (state) {
        final name = state.connectingNetworkName;

        if (name == null || name == state.connectedNetworkName) {
          return null;
        }

        // Do not show separately if the network already exists in UI lists (My networks and available networks).
        final isVisibleNetwork =
            state.myNetworks.any((network) => network.name == name) ||
            state.availableNetworks.any((network) => network.name == name);

        if (isVisibleNetwork) {
          return null;
        }

        // Hidden network: show connection progress separately.
        return NetworkRow.of(
          state.savedNetworks.firstWhere(
            (network) => network.name == name,
            orElse: () => WifiNetwork(
              name: name,
              isSecured: true,
              signalLevel: 0,
              isConnected: false,
            ),
          ),
        );
      },
      builder: (context, network) {
        if (network == null) {
          return const SizedBox.shrink();
        }

        return NetworkListItem(
          key: ValueKey('connecting_${network.name}'),
          name: network.name,
          signalType: network.signalType,
          isConnected: false,
          isConnecting: true,
          isSelected: true,
          onTap: () {},
        );
      },
    );
  }
}

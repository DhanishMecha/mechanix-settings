import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/features/wireless/blocs/wireless_bloc.dart';
import 'package:mechanix_settings/features/wireless/presentation/widgets/wireless/current_network_tiles.dart';
import 'package:mechanix_settings/features/wireless/presentation/widgets/wireless/network_action_tiles.dart';
import 'package:mechanix_settings/features/wireless/presentation/widgets/wireless/network_lists.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';
import 'package:widgets/widgets.dart';

class WirelessBody extends StatelessWidget {
  const WirelessBody({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocListener<WirelessBloc, WirelessState>(
      listenWhen: (previous, current) =>
          !previous.isCaptivePortal &&
          current.isCaptivePortal &&
          current.connectedNetworkName != null,
      listener: (context, state) {
        // Open the captive portal once after successfully connecting to a
        // network.
        context.read<WirelessBloc>().add(const OpenCaptivePortal());
      },
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(
          dragDevices: {PointerDeviceKind.touch, PointerDeviceKind.mouse},
        ),
        child: const SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [_WirelessToggle(), _WirelessContent()],
          ),
        ),
      ),
    );
  }
}

class _WirelessToggle extends StatelessWidget {
  const _WirelessToggle();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return BlocSelector<WirelessBloc, WirelessState, bool>(
      selector: (state) => state.isWirelessOn,
      builder: (context, isWirelessOn) {
        return MechanixListTile(
          contentPadding: const EdgeInsets.symmetric(
            vertical: 18,
            horizontal: 24,
          ),
          label: Text(
            l10n.wifi.toUpperCase(),
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          trailingWidgets: [
            MechanixSwitch(
              value: isWirelessOn,
              onChanged: (value) {
                context.read<WirelessBloc>().add(ToggleWirelessPower(value));
              },
            ),
          ],
        );
      },
    );
  }
}

class _WirelessContent extends StatelessWidget {
  const _WirelessContent();

  @override
  Widget build(BuildContext context) {
    return BlocSelector<WirelessBloc, WirelessState, bool>(
      selector: (state) => state.isWirelessOn,
      builder: (context, isWirelessOn) {
        if (!isWirelessOn) {
          return const SizedBox.shrink();
        }

        return const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ConnectedNetworkTile(),
            SizedBox(height: 12),

            ConnectingNetworkTile(),
            SizedBox(height: 12),

            MyNetworksList(),
            SizedBox(height: 20),

            AvailableNetworksList(),
            SizedBox(height: 20),

            MechanixDivider(indent: 24, endIndent: 24, space: 0),
            SizedBox(height: 20),

            JoinNetworkTile(),

            ManageNetworksTile(),
            SizedBox(height: 12),
          ],
        );
      },
    );
  }
}

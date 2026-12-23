import 'package:flutter/material.dart';
import 'package:mechanix_settings/core/constants/icons.dart';
import 'package:mechanix_settings/features/wireless/presentation/screens/add_network.dart';
import 'package:mechanix_settings/features/wireless/presentation/screens/manage_network.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';
import 'package:widgets/widgets.dart';

class JoinNetworkTile extends StatelessWidget {
  const JoinNetworkTile({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;

    return MechanixListTile(
      key: const ValueKey('join_network_tile'),
      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      leadingWidgets: [
        ImageIcon(
          const AssetImage(SettingIcons.add),
          color: theme.colorScheme.onSurface,
          size: 20,
        ),
      ],
      label: Text(l10n.joinNetworkTitle, style: theme.textTheme.titleLarge),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const AddNetworkPage()),
        );
      },
    );
  }
}

class ManageNetworksTile extends StatelessWidget {
  const ManageNetworksTile({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return MechanixListTile(
      key: const ValueKey('manage_network_tile'),
      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      label: Text(l10n.manageNetworks, style: theme.textTheme.titleLarge),
      leadingWidgets: [
        ImageIcon(
          const AssetImage(SettingIcons.manageNetwork),
          color: theme.colorScheme.onSurface,
          size: 20,
        ),
      ],
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ManageNetworksScreen()),
        );
      },
    );
  }
}

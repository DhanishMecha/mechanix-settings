import 'package:flutter/material.dart';
import 'package:mechanix_settings/features/wireless/data/models/enums.dart';
import 'package:mechanix_settings/features/wireless/presentation/widgets/network_details/detail_rows.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';
import 'package:widgets/widgets.dart';

class SignalStrengthTile extends StatelessWidget {
  final String networkName;

  const SignalStrengthTile({super.key, required this.networkName});

  static String _label(AppLocalizations l10n, int strength) {
    if (strength >= 80) return l10n.signalStrengthExcellent;
    if (strength >= 60) return l10n.signalStrengthGood;
    if (strength >= 40) return l10n.signalStrengthFair;
    if (strength > 0) return l10n.signalStrengthWeak;
    return l10n.signalStrengthNone;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final styles = DetailStyles.of(context);

    return NetworkSelector<({int strength, int level})>(
      networkName: networkName,
      select: (network) =>
          (strength: network.rawSignalStrength, level: network.signalLevel),
      builder: (context, signal) {
        if (signal.strength <= 0 && signal.level <= 0) {
          return const SizedBox.shrink();
        }

        return MechanixListTile(
          contentPadding: detailRowPadding,
          label: Text(l10n.signalStrength, style: styles.title),
          trailingWidgets: [
            Text(_label(l10n, signal.strength), style: styles.value),
          ],
        );
      },
    );
  }
}

class LinkSpeedTile extends StatelessWidget {
  final String networkName;

  const LinkSpeedTile({super.key, required this.networkName});

  static String _formatFrequency(AppLocalizations l10n, int frequency) {
    if (frequency >= 1000) {
      final ghz = (frequency / 1000).toStringAsFixed(1);
      return l10n.wifiFrequencyGHz(ghz);
    }
    return l10n.wifiFrequencyMHz(frequency);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final styles = DetailStyles.of(context);

    return NetworkSelector<({int speed, int frequency})>(
      networkName: networkName,
      select: (network) =>
          (speed: network.speedMbps, frequency: network.frequency),
      builder: (context, link) {
        if (link.speed <= 0) return const SizedBox.shrink();

        return MechanixListTile(
          contentPadding: detailRowPadding,
          label: Text(l10n.linkSpeed, style: styles.title),
          trailingWidgets: [
            Text(
              link.frequency > 0
                  ? '${link.speed}Mb/s (${_formatFrequency(l10n, link.frequency)})'
                  : '${link.speed}Mb/s',
              style: styles.value,
            ),
          ],
        );
      },
    );
  }
}

class SecurityTile extends StatelessWidget {
  final String networkName;

  const SecurityTile({super.key, required this.networkName});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final styles = DetailStyles.of(context);

    return NetworkSelector<WirelessSecurity>(
      networkName: networkName,
      select: (network) => network.security,
      builder: (context, security) {
        return MechanixListTile(
          contentPadding: detailRowPadding,
          label: Text(l10n.security, style: styles.title),
          trailingWidgets: [Text(security.label(l10n), style: styles.value)],
        );
      },
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/core/constants/icons.dart';
import 'package:mechanix_settings/features/wireless/blocs/wireless_bloc.dart';
import 'package:mechanix_settings/features/wireless/data/models/wifi_network.dart';
import 'package:widgets/widgets.dart';

/// Rebuilds [builder] only when the value selected from the network named
/// [networkName] changes.
class NetworkSelector<T> extends StatelessWidget {
  final String networkName;
  final T Function(WifiNetwork network) select;
  final Widget Function(BuildContext context, T value) builder;

  const NetworkSelector({
    super.key,
    required this.networkName,
    required this.select,
    required this.builder,
  });

  @override
  Widget build(BuildContext context) {
    return BlocSelector<WirelessBloc, WirelessState, T>(
      selector: (state) => select(state.findNetwork(networkName)),
      builder: builder,
    );
  }
}

/// Latest network from the bloc, read on demand (e.g. when a row is tapped)
/// so callbacks never act on a stale copy.
WifiNetwork currentNetwork(BuildContext context, String networkName) {
  return context.read<WirelessBloc>().state.findNetwork(networkName);
}

class DetailStyles {
  final TextStyle? title;
  final TextStyle? disabledTitle;
  final TextStyle? value;
  final TextStyle? numericValue;
  final TextStyle? sectionLabel;

  DetailStyles._({
    required this.title,
    required this.disabledTitle,
    required this.value,
    required this.numericValue,
    required this.sectionLabel,
  });

  factory DetailStyles.of(BuildContext context) {
    final theme = Theme.of(context);
    return DetailStyles._(
      title: theme.textTheme.titleLarge?.copyWith(
        color: theme.colorScheme.onSecondaryFixed,
      ),
      disabledTitle: theme.textTheme.titleLarge?.copyWith(
        color: theme.colorScheme.onSurface.withValues(alpha: 0.8),
      ),
      value: theme.textTheme.titleMedium?.copyWith(
        color: theme.colorScheme.onPrimaryFixed,
      ),
      numericValue: theme.textTheme.titleMedium?.copyWith(
        fontFamily: MechanixFontFamily.geistMono,
        fontSize: 20,
      ),
      sectionLabel: theme.textTheme.titleLarge?.copyWith(
        color: theme.colorScheme.onPrimaryFixed,
      ),
    );
  }
}

const detailRowPadding = EdgeInsets.symmetric(vertical: 18, horizontal: 24);
const detailChildRowPadding = EdgeInsets.symmetric(
  vertical: 14,
  horizontal: 24,
);

/// Expand/collapse button for the IPv4/IPv6/DNS sections. Disabled while the
/// network is not connected.
AccordionButtonBuilder _accordionButtonBuilder(bool isConnected) {
  return (context, isExpanded, toggleExpansion) {
    final theme = Theme.of(context);

    return MechanixIconButton.standard(
      icon: ImageIcon(
        AssetImage(isExpanded ? SettingIcons.caretUp : SettingIcons.caretDown),
        size: 24,
        color: isConnected
            ? theme.colorScheme.onSurface
            : theme.colorScheme.onSurface.withValues(alpha: 0.38),
      ),
      size: IconButtonSize.small,
      type: IconButtonType.rounded,
      onPressed: isConnected ? toggleExpansion : null,
    );
  };
}

/// Header row inside an expandable section ("Configure IP  AUTOMATIC  >").
class ConfigureRow extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback onTap;

  const ConfigureRow({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final styles = DetailStyles.of(context);

    return MechanixListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: 4, horizontal: 24),
      label: Text(label, style: styles.title),
      gap: 0,
      trailingWidgets: [
        Text(value.toUpperCase(), style: styles.value),
        MechanixIconButton.standard(
          type: IconButtonType.rounded,
          size: IconButtonSize.small,
          onPressed: onTap,
          icon: ImageIcon(
            const AssetImage(SettingIcons.caretRight),
            size: 24,
            color: theme.colorScheme.onSurface,
          ),
        ),
      ],
      onTap: onTap,
    );
  }
}

class ValueRow extends StatelessWidget {
  final String label;
  final String value;

  const ValueRow({super.key, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final styles = DetailStyles.of(context);

    return MechanixListTile(
      contentPadding: detailChildRowPadding,
      label: Text(label, style: styles.title),
      trailingWidgets: [Text(value, style: styles.numericValue)],
    );
  }
}

/// Label/value row for long values (IPv6) that scroll horizontally.
class ScrollableValueRow extends StatelessWidget {
  final String label;
  final String value;

  const ScrollableValueRow({
    super.key,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final styles = DetailStyles.of(context);

    return Padding(
      padding: detailChildRowPadding,
      child: Row(
        children: [
          Expanded(flex: 2, child: Text(label, style: styles.title)),
          Expanded(
            flex: 3,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Text(value, style: styles.numericValue, maxLines: 1),
            ),
          ),
        ],
      ),
    );
  }
}

/// Common shell for the IPv4/IPv6/DNS expandable sections.
class ExpandableSection extends StatelessWidget {
  final Key tileKey;
  final String label;
  final bool isConnected;
  final List<Widget> Function() childrenBuilder;

  const ExpandableSection({
    super.key,
    required this.tileKey,
    required this.label,
    required this.isConnected,
    required this.childrenBuilder,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final styles = DetailStyles.of(context);

    return MechanixExpandableListTile(
      key: tileKey,
      contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 24),
      label: Text(label, style: styles.sectionLabel),
      showTopBorder: true,
      showBottomBorder: true,
      backgroundColor: theme.colorScheme.surfaceContainerLowest,
      initiallyExpanded: false,
      accordionButtonBuilder: _accordionButtonBuilder(isConnected),
      enabled: isConnected,
      children: isConnected ? childrenBuilder() : const [],
    );
  }
}

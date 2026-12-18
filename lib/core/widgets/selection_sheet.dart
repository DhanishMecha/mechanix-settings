import 'package:flutter/material.dart';
import 'package:mechanix_settings/core/constants/icons.dart';
import 'package:mechanix_settings/core/widgets/custom_loader.dart';
import 'package:widgets/widgets.dart';

/// A bottom sheet's content: a back button and [title] above a list of
/// [options], usually [SelectionOption]s, or a loader while [loading].
/// [message], when given, explains the options above them.
class SelectionSheet extends StatelessWidget {
  final String title;
  final String? message;
  final List<Widget> options;
  final bool loading;

  const SelectionSheet({
    super.key,
    required this.title,
    this.message,
    required this.options,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MechanixAppBar.small(
            primary: false,
            backgroundColor: Colors.transparent,
            titleSpacing: 0,
            leadingWidth: 48,
            toolbarHeight: 64,
            leading: MechanixIconButton.standard(
              size: IconButtonSize.small,
              icon: ImageIcon(
                const AssetImage(SettingIcons.back),
                color: theme.colorScheme.onSurface,
              ),
              onPressed: () => Navigator.of(context).pop(),
            ),
            title: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.emphasized.headlineSmall,
            ),
          ),
          const SizedBox(height: 8),
          if (message case final message?)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Text(
                message,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          Flexible(
            child: loading
                ? const SizedBox(
                    height: 56,
                    child: Center(child: CustomLoader()),
                  )
                : ListView(
                    shrinkWrap: true,
                    padding: EdgeInsets.zero,
                    children: options,
                  ),
          ),
        ],
      ),
    );
  }
}

/// A radio row in a [SelectionSheet].
class SelectionOption extends StatelessWidget {
  final String label;
  final String? supportingText;
  final bool isSelected;
  final bool enabled;
  final VoidCallback onSelect;

  const SelectionOption({
    super.key,
    required this.label,
    this.supportingText,
    required this.isSelected,
    this.enabled = true,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = isSelected
        ? theme.colorScheme.onSecondaryFixed
        : theme.colorScheme.onPrimaryFixed;

    return MechanixListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      gap: 4,
      height: 72,
      enabled: enabled,
      onTap: onSelect,
      leadingWidgets: [
        MechanixRadio<bool>(
          value: true,
          groupValue: isSelected,
          onChanged: enabled ? (_) => onSelect() : null,
        ),
      ],
      label: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.titleLarge!.copyWith(color: color),
      ),
      supportingText: supportingText,
    );
  }
}

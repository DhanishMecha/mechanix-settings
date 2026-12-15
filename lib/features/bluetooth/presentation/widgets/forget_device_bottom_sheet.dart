import 'package:flutter/material.dart';
import 'package:mechanix_settings/core/constants/icons.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';
import 'package:widgets/widgets.dart';

/// Asks to forget [deviceName]. [title] and [description] replace the usual
/// forget text.
Future<bool> showForgetDeviceBottomSheet({
  required BuildContext context,
  required String deviceName,
  String? title,
  String? description,
}) async {
  final theme = Theme.of(context);
  final l10n = AppLocalizations.of(context)!;
  final colorScheme = theme.colorScheme;

  final confirmed = await MechanixBottomSheet.showModal<bool>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) {
      return Padding(
        padding: const EdgeInsets.only(
          left: 24,
          right: 24,
          top: 12,
          bottom: 32,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title ?? l10n.forgetDevicePrompt(deviceName),
              style: theme.textTheme.headlineSmall?.copyWith(
                color: colorScheme.onPrimary,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              description ?? l10n.forgetDeviceDescription,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: MechanixButton.outline(
                    key: const Key('forget_device_cancel_button'),
                    size: ButtonSize.large,
                    icon: ImageIcon(
                      const AssetImage(SettingIcons.cancel),
                      size: 32,
                      color: colorScheme.onSurface,
                    ),
                    label: l10n.cancel.toUpperCase(),
                    onPressed: () => Navigator.pop(sheetContext, false),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: MechanixButton(
                    key: const Key('forget_device_confirm_button'),
                    size: ButtonSize.large,
                    icon: ImageIcon(
                      const AssetImage(SettingIcons.delete),
                      color: colorScheme.error,
                      size: 32,
                    ),
                    label: l10n.forget.toUpperCase(),
                    backgroundColor: colorScheme.surfaceContainerHigh,
                    foregroundColor: colorScheme.error,
                    onPressed: () => Navigator.pop(sheetContext, true),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );

  return confirmed ?? false;
}

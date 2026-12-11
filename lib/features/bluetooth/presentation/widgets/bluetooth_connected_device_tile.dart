import 'package:flutter/material.dart';
import 'package:mechanix_settings/core/constants/icons.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/bluetooth_device.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/enums.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';
import 'package:widgets/widgets.dart';

class BluetoothConnectedDeviceTile extends StatelessWidget {
  final BluetoothDevice device;
  final VoidCallback onTap;
  final VoidCallback? onSettingsTap;

  const BluetoothConnectedDeviceTile({
    super.key,
    required this.device,
    required this.onTap,
    this.onSettingsTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    // A phone or laptop shows its own battery, and reports it to Bluetooth
    // in coarse 20% steps, so only accessories show theirs here.
    final batteryPercentage = switch (device.type) {
      BluetoothDeviceType.mobile || BluetoothDeviceType.computer => null,
      _ => device.batteryPercentage,
    };

    return MechanixListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      onTap: onTap,
      leadingWidgets: [
        ImageIcon(
          const AssetImage(SettingIcons.ellipse),
          color: colorScheme.primary,
          size: 8,
        ),
        ImageIcon(
          AssetImage(device.type.icon),
          color: colorScheme.onSurface,
          size: 20,
        ),
      ],
      label: Text(
        device.name,
        style: theme.textTheme.titleLarge!.copyWith(
          color: colorScheme.onSurface,
        ),
        overflow: TextOverflow.ellipsis,
        maxLines: 1,
      ),
      trailingWidgets: [
        if (batteryPercentage != null)
          Text(
            AppLocalizations.of(context)!.batteryPercentage(batteryPercentage),
            style: theme.textTheme.bodyLarge?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),

        if (device.isSaved && onSettingsTap != null)
          MechanixIconButton.standard(
            icon: ImageIcon(
              const AssetImage(SettingIcons.setting),
              color: colorScheme.onSurface,
              size: 20,
            ),
            type: IconButtonType.rounded,
            onPressed: onSettingsTap,
          ),
      ],
    );
  }
}

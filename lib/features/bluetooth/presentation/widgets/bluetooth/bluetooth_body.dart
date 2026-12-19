import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/core/constants/icons.dart';

import 'package:mechanix_settings/features/bluetooth/blocs/bluetooth_bloc.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/bluetooth_device.dart';
import 'package:mechanix_settings/features/bluetooth/presentation/screens/about_device_screen.dart';
import 'package:mechanix_settings/features/bluetooth/presentation/screens/bluetooth_device_detail.dart';
import 'package:mechanix_settings/features/bluetooth/presentation/widgets/bluetooth_adapter_tile.dart';
import 'package:mechanix_settings/features/bluetooth/presentation/widgets/bluetooth_device_sections.dart';
import 'package:mechanix_settings/features/bluetooth/presentation/widgets/bluetooth_power_tile.dart';

import 'package:mechanix_settings/l10n/app_localizations.dart';
import 'package:widgets/widgets.dart';

class BluetoothBody extends StatelessWidget {
  const BluetoothBody({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(
        dragDevices: {PointerDeviceKind.touch, PointerDeviceKind.mouse},
      ),
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Bluetooth Toggle
                const BluetoothPowerTile(),

                // Adapter choice, when there are two or more
                const BluetoothAdapterTile(),

                // About Device
                BlocSelector<BluetoothBloc, BluetoothState, (String, bool)>(
                  selector: (state) => (state.localDeviceName, state.isKnownOn),
                  builder: (context, selectedValues) {
                    final deviceName = selectedValues.$1;
                    final isBluetoothOn = selectedValues.$2;

                    if (!isBluetoothOn) {
                      return const SizedBox.shrink();
                    }

                    // The tile's own onTap does not cover its trailing widgets, such as
                    // the device name.
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _navigateToAboutDevice(context),
                      child: MechanixListTile(
                        key: const ValueKey('about_device_tile'),
                        contentPadding: const EdgeInsets.only(
                          left: 24,
                          right: 8,
                          top: 4,
                          bottom: 4,
                        ),
                        label: Text(
                          l10n.aboutDevice,
                          style: theme.textTheme.titleLarge!.copyWith(
                            color: theme.colorScheme.onSecondaryFixed,
                          ),
                        ),
                        onTap: () => _navigateToAboutDevice(context),
                        trailingWidgets: [
                          Text(
                            deviceName,
                            style: theme.textTheme.titleLarge!.copyWith(
                              color: theme.colorScheme.onPrimaryFixed,
                            ),
                          ),
                          MechanixIconButton.standard(
                            key: const ValueKey('about_device_button'),
                            type: IconButtonType.rounded,
                            icon: ImageIcon(
                              const AssetImage(SettingIcons.caretRight),
                              color: theme.colorScheme.onSurface,
                              size: 20,
                            ),
                            onPressed: () => _navigateToAboutDevice(context),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),

          BluetoothDeviceSections(
            onDeviceTap: (device) => _connectToDevice(context, device),
            onConnectedTap: (device) => _navigateToDetails(context, device),
            onDeviceSettings: (device) => _navigateToDetails(context, device),
          ),
        ],
      ),
    );
  }

  void _connectToDevice(BuildContext context, BluetoothDevice device) {
    context.read<BluetoothBloc>().add(ConnectToDeviceEvent(device));
  }

  void _navigateToDetails(BuildContext context, BluetoothDevice device) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BlocProvider.value(
          value: context.read<BluetoothBloc>(),
          child: BluetoothDeviceDetailScreen(
            macAddress: device.macAddress,
            title: device.name,
          ),
        ),
      ),
    );
  }

  void _navigateToAboutDevice(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BlocProvider.value(
          value: context.read<BluetoothBloc>(),
          child: const AboutDeviceScreen(),
        ),
      ),
    );
  }
}

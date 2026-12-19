import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/core/constants/icons.dart';
import 'package:mechanix_settings/features/bluetooth/blocs/bluetooth_bloc.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/bluetooth_device.dart';
import 'package:mechanix_settings/features/bluetooth/presentation/widgets/bluetooth_connected_device_tile.dart';
import 'package:mechanix_settings/features/bluetooth/presentation/widgets/bluetooth_device_list_item.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';
import 'package:widgets/widgets.dart';

/// The device lists of the Bluetooth page and the send window, as slivers:
/// connected devices, My Devices and Other Devices, while Bluetooth is on.
class BluetoothDeviceSections extends StatelessWidget {
  const BluetoothDeviceSections({
    super.key,
    required this.onDeviceTap,
    required this.onConnectedTap,
    this.onDeviceSettings,
  });

  /// A device under My Devices or Other Devices.
  final void Function(BluetoothDevice device) onDeviceTap;

  /// A connected device, listed above My Devices.
  final void Function(BluetoothDevice device) onConnectedTap;

  /// The settings button of a paired device; none without it.
  final void Function(BluetoothDevice device)? onDeviceSettings;

  VoidCallback? _settingsFor(BluetoothDevice device) {
    final onDeviceSettings = this.onDeviceSettings;
    return onDeviceSettings == null ? null : () => onDeviceSettings(device);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          // Connected, My Devices, Other Devices Header
          child: BlocSelector<BluetoothBloc, BluetoothState, bool>(
            selector: (state) => state.isKnownOn,
            builder: (context, isBluetoothOn) {
              if (!isBluetoothOn) {
                return const SizedBox.shrink();
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 12),
                  // Connected devices
                  BlocSelector<BluetoothBloc, BluetoothState, _Devices>(
                    selector: (state) => _Devices(
                      state.pairedDevices
                          .where((device) => device.isConnected)
                          .toList(),
                    ),
                    builder: (context, connected) {
                      final connectedDevices = connected.items;
                      if (connectedDevices.isEmpty) {
                        return const SizedBox.shrink();
                      }
                      return Column(
                        children: [
                          for (final device in connectedDevices)
                            BluetoothConnectedDeviceTile(
                              key: ValueKey(device.macAddress),
                              device: device,
                              onTap: () => onConnectedTap(device),
                              onSettingsTap: _settingsFor(device),
                            ),
                        ],
                      );
                    },
                  ),

                  // My Devices
                  BlocSelector<BluetoothBloc, BluetoothState, _Devices>(
                    selector: (state) => _Devices(
                      state.pairedDevices
                          .where((device) => !device.isConnected)
                          .map(
                            (device) => device.copyWith(
                              isConnecting: state.connectingDevices.contains(
                                device.macAddress,
                              ),
                            ),
                          )
                          .toList(),
                    ),
                    builder: (context, myDevices) {
                      final devices = myDevices.items;

                      return MechanixExpandableListTile(
                        key: const ValueKey('my_devices'),
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 0,
                          horizontal: 24,
                        ),
                        label: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const MechanixDivider(space: 0),
                            _SectionLabel(
                              title: l10n.myDevices,
                              count: devices.length,
                            ),
                            const MechanixDivider(space: 0),
                          ],
                        ),
                        showAccordionButton: false,
                        backgroundColor:
                            context.colorScheme.surfaceContainerLowest,
                        initiallyExpanded: true,
                        children: devices.map((device) {
                          return BluetoothDeviceListItem(
                            key: ValueKey(device.macAddress),
                            device: device,
                            onTap: () => onDeviceTap(device),
                            onSettingsTap: _settingsFor(device),
                          );
                        }).toList(),
                      );
                    },
                  ),

                  const SizedBox(height: 20),

                  // Other Devices Header
                  BlocSelector<BluetoothBloc, BluetoothState, (bool, int)>(
                    selector: (state) =>
                        (state.isScanning, state.discoveredDevices.length),
                    builder: (context, data) {
                      final (scanning, count) = data;

                      return MechanixExpandableListTile(
                        key: const ValueKey('other_devices'),
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 0,
                          horizontal: 24,
                        ),
                        label: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _SectionLabel(
                              title: l10n.otherDevices,
                              count: count,
                            ),
                          ],
                        ),
                        showTopBorder: true,
                        showBottomBorder: true,
                        trailingWidgets: [
                          scanning
                              ? SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      theme.colorScheme.primary,
                                    ),
                                    backgroundColor:
                                        theme.colorScheme.secondaryContainer,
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
                                    context.read<BluetoothBloc>().add(
                                      const ScanBluetoothDevices(),
                                    );
                                  },
                                ),
                        ],
                        showAccordionButton: false,
                        backgroundColor:
                            context.colorScheme.surfaceContainerLowest,
                        initiallyExpanded: true,
                        children: const [],
                      );
                    },
                  ),
                ],
              );
            },
          ),
        ),

        // Discovered Devices Lazy List
        BlocSelector<BluetoothBloc, BluetoothState, (_Devices, bool)>(
          selector: (state) => (
            _Devices(
              state.discoveredDevices
                  .map(
                    (device) => device.copyWith(
                      isConnecting: state.connectingDevices.contains(
                        device.macAddress,
                      ),
                    ),
                  )
                  .toList(),
            ),
            state.isKnownOn,
          ),
          builder: (context, data) {
            final (discovered, isBluetoothOn) = data;
            if (!isBluetoothOn) {
              return const SliverToBoxAdapter(child: SizedBox.shrink());
            }
            final devices = discovered.items;
            return SliverList.builder(
              itemCount: devices.length,
              itemBuilder: (context, index) {
                final device = devices[index];
                return BluetoothDeviceListItem(
                  key: ValueKey(device.macAddress),
                  device: device,
                  onTap: () => onDeviceTap(device),
                  onSettingsTap: null,
                );
              },
            );
          },
        ),
      ],
    );
  }
}

/// A section title with its device count, e.g. "My devices [02]".
class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    final color = context.colorScheme.onSecondaryFixed;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: context.textTheme.titleLarge?.copyWith(
              color: color,
              fontWeight: FontWeight.w400,
            ),
          ),
          const SizedBox(width: 4),
          Transform.translate(
            offset: const Offset(0, -4),
            child: Text(
              '[${count.toString().padLeft(2, '0')}]',
              style: context.textTheme.bodySmall?.copyWith(
                color: color,
                fontWeight: FontWeight.w400,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Wraps device lists with value equality to prevent unnecessary rebuilds.
class _Devices extends Equatable {
  const _Devices(this.items);
  final List<BluetoothDevice> items;

  @override
  List<Object?> get props => [items];
}

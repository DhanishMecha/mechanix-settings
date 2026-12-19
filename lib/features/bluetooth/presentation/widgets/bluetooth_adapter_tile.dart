import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/core/constants/icons.dart';
import 'package:mechanix_settings/core/widgets/selection_sheet.dart';
import 'package:mechanix_settings/features/bluetooth/blocs/bluetooth_bloc.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/bluetooth_adapter.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';
import 'package:widgets/widgets.dart';

/// Shows the adapter in use and opens [BluetoothAdapterSheet] to choose
/// another. Only shown when there is a choice: with two adapters or more.
/// It shows while Bluetooth is off too, so another adapter can be chosen.
class BluetoothAdapterTile extends StatelessWidget {
  const BluetoothAdapterTile({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return BlocSelector<BluetoothBloc, BluetoothState, List<BluetoothAdapter>>(
      selector: (state) => state.isLoading ? const [] : state.adapters,
      builder: (context, adapters) {
        if (adapters.length < 2) {
          return const SizedBox.shrink();
        }

        final inUse = adapters.firstWhereOrNull((adapter) => adapter.isInUse);
        void open() => BluetoothAdapterSheet.show(context);

        // The tile's own onTap does not cover its trailing widgets.
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: open,
          child: MechanixListTile(
            contentPadding: const EdgeInsets.only(
              left: 24,
              right: 8,
              top: 4,
              bottom: 4,
            ),
            label: Text(
              AppLocalizations.of(context)!.bluetoothAdapter,
              style: theme.textTheme.titleLarge!.copyWith(
                color: theme.colorScheme.onSecondaryFixed,
              ),
            ),
            onTap: open,
            trailingWidgets: [
              Text(
                inUse?.address ?? '',
                style: theme.textTheme.titleLarge!.copyWith(
                  color: theme.colorScheme.onPrimaryFixed,
                ),
              ),
              MechanixIconButton.standard(
                type: IconButtonType.rounded,
                icon: ImageIcon(
                  const AssetImage(SettingIcons.caretRight),
                  color: theme.colorScheme.onSurface,
                  size: 20,
                ),
                onPressed: open,
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Lists the adapters; choosing one switches to it and closes the sheet.
class BluetoothAdapterSheet extends StatelessWidget {
  const BluetoothAdapterSheet({super.key});

  static Future<void> show(BuildContext context) {
    final bloc = context.read<BluetoothBloc>();
    return MechanixBottomSheet.showModal<void>(
      context: context,
      showDragHandle: true,
      builder: (_) =>
          BlocProvider.value(value: bloc, child: const BluetoothAdapterSheet()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocSelector<
      BluetoothBloc,
      BluetoothState,
      (List<BluetoothAdapter>, String?)
    >(
      selector: (state) => (state.adapters, _busyDeviceName(state)),
      builder: (context, data) {
        final (adapters, busyDeviceName) = data;
        final l10n = AppLocalizations.of(context)!;

        return SelectionSheet(
          title: l10n.bluetoothAdapter,
          message: busyDeviceName == null
              ? null
              : l10n.bluetoothAdapterBusy(busyDeviceName),
          options: [
            for (final adapter in adapters)
              SelectionOption(
                key: ValueKey(adapter.address),
                label: adapter.name,
                supportingText: adapter.address,
                isSelected: adapter.isInUse,
                enabled: adapter.isInUse || busyDeviceName == null,
                onSelect: () {
                  if (!adapter.isInUse) {
                    context.read<BluetoothBloc>().add(
                      SelectBluetoothAdapter(adapter.address),
                    );
                  }
                  Navigator.of(context).pop();
                },
              ),
          ],
        );
      },
    );
  }

  /// The device that is pairing or connecting, which the adapter must stay
  /// for; null when there is none.
  static String? _busyDeviceName(BluetoothState state) {
    final address = state.connectingDevices.firstOrNull;
    if (address == null) return null;

    final device = [
      ...state.pairedDevices,
      ...state.discoveredDevices,
    ].firstWhereOrNull((device) => device.macAddress == address);
    return device?.name ?? address;
  }
}

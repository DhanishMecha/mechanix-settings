import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/core/constants/icons.dart';
import 'package:mechanix_settings/core/widgets/selection_sheet.dart';
import 'package:mechanix_settings/features/wireless/blocs/wireless_bloc.dart';
import 'package:mechanix_settings/features/wireless/data/models/wifi_adapter.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';
import 'package:widgets/widgets.dart';

/// Shows the adapter in use and opens [WifiAdapterSheet] to choose
/// another. Only shown when there is a choice: with two adapters or more.
class WifiAdapterTile extends StatelessWidget {
  const WifiAdapterTile({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return BlocSelector<WirelessBloc, WirelessState, List<WifiAdapter>>(
      selector: (state) => state.adapters,
      builder: (context, adapters) {
        if (adapters.length < 2) {
          return const SizedBox.shrink();
        }

        final inUse = adapters.firstWhereOrNull((adapter) => adapter.isInUse);
        void open() => WifiAdapterSheet.show(context);

        return MechanixListTile(
          contentPadding: const EdgeInsets.only(
            left: 24,
            right: 8,
            top: 4,
            bottom: 4,
          ),
          label: Text(
            AppLocalizations.of(context)!.wifiAdapter,
            style: theme.textTheme.titleLarge!.copyWith(
              color: theme.colorScheme.onSecondaryFixed,
            ),
          ),
          onTap: open,
          trailingWidgets: [
            Text(
              inUse?.interface ?? '',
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
        );
      },
    );
  }
}

/// Lists the adapters; choosing one switches to it and closes the sheet.
class WifiAdapterSheet extends StatelessWidget {
  const WifiAdapterSheet({super.key});

  static Future<void> show(BuildContext context) {
    final bloc = context.read<WirelessBloc>();
    return MechanixBottomSheet.showModal<void>(
      context: context,
      showDragHandle: true,
      builder: (_) =>
          BlocProvider.value(value: bloc, child: const WifiAdapterSheet()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocSelector<
      WirelessBloc,
      WirelessState,
      (List<WifiAdapter>, String?)
    >(
      selector: (state) => (state.adapters, state.connectingNetworkName),
      builder: (context, data) {
        final (adapters, connectingName) = data;
        final l10n = AppLocalizations.of(context)!;

        return SelectionSheet(
          title: l10n.wifiAdapter,
          message: connectingName == null
              ? null
              : l10n.wifiAdapterBusy(connectingName),
          options: [
            for (final adapter in adapters)
              SelectionOption(
                key: ValueKey(adapter.interface),
                label: adapter.interface,
                supportingText: adapter.address,
                isSelected: adapter.isInUse,
                enabled: adapter.isInUse || connectingName == null,
                onSelect: () {
                  if (!adapter.isInUse) {
                    context.read<WirelessBloc>().add(
                      SelectWifiAdapter(adapter.interface),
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
}

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/features/bluetooth/blocs/bluetooth_bloc.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';
import 'package:widgets/widgets.dart';

/// Turns Bluetooth on and off, by a tap anywhere on the row.
class BluetoothPowerTile extends StatelessWidget {
  const BluetoothPowerTile({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocSelector<BluetoothBloc, BluetoothState, (bool, bool)>(
      selector: (state) => (state.isLoading, state.isBluetoothOn),
      builder: (context, selectedValues) {
        final (isLoading, isBluetoothOn) = selectedValues;

        void setPower(bool value) =>
            context.read<BluetoothBloc>().add(ToggleBluetoothPower(value));

        // Until BlueZ answers the power state is unknown, so the row cannot be
        // used yet.
        final onTap = isLoading ? null : () => setPower(!isBluetoothOn);

        // The tile's own onTap covers only the label, not its padding.
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: MechanixListTile(
            contentPadding: const EdgeInsets.symmetric(
              vertical: 18,
              horizontal: 24,
            ),
            label: Text(
              AppLocalizations.of(context)!.bluetooth,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            onTap: onTap,
            trailingWidgets: [
              MechanixSwitch(
                // A new switch once loaded, so it starts in the loaded
                // position rather than sliding to it.
                key: ValueKey(isLoading),
                value: isBluetoothOn,
                onChanged: isLoading ? null : setPower,
              ),
            ],
          ),
        );
      },
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/core/widgets/selection_sheet.dart';
import 'package:mechanix_settings/features/sound/blocs/sound_bloc.dart';
import 'package:mechanix_settings/features/sound/blocs/sound_event.dart';
import 'package:mechanix_settings/features/sound/blocs/sound_state.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';
import 'package:widgets/widgets.dart';

class OutputDeviceSheet extends StatelessWidget {
  const OutputDeviceSheet({super.key});

  static Future<void> show(BuildContext context) {
    return MechanixBottomSheet.showModal<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => const OutputDeviceSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _SoundSelectionSheet(
      title: AppLocalizations.of(context)!.outputDevice,
      selector: (state) => (
        state.outputDevices,
        state.selectedOutputDevice,
        state.outputDeviceLoading,
      ),
      onSelect: (context, device) =>
          context.read<SoundBloc>().add(SetOutputDevice(device)),
    );
  }
}

class InputDeviceSheet extends StatelessWidget {
  const InputDeviceSheet({super.key});

  static Future<void> show(BuildContext context) {
    return MechanixBottomSheet.showModal<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => const InputDeviceSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _SoundSelectionSheet(
      title: AppLocalizations.of(context)!.inputDevice,
      selector: (state) => (
        state.inputDevices,
        state.selectedInputDevice,
        state.inputDeviceLoading,
      ),
      onSelect: (context, device) =>
          context.read<SoundBloc>().add(SetInputDevice(device)),
    );
  }
}

class NotificationSoundSheet extends StatelessWidget {
  const NotificationSoundSheet({super.key});

  static Future<void> show(BuildContext context) {
    return MechanixBottomSheet.showModal<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => const NotificationSoundSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return _SoundSelectionSheet(
      title: l10n.notification,
      selector: (state) =>
          (state.notificationSounds, state.selectedNotificationSound, false),
      labelFor: l10n.notificationSoundName,
      onSelect: (context, sound) =>
          context.read<SoundBloc>().add(SetNotificationSound(sound)),
    );
  }
}

/// (options, selected option, loading)
typedef _SheetData = (List<String>, String, bool);

/// Selecting an option applies it immediately; the sheet stays open until
/// dismissed.
class _SoundSelectionSheet extends StatelessWidget {
  final String title;
  final _SheetData Function(SoundState state) selector;
  final String Function(String option)? labelFor;
  final void Function(BuildContext context, String option) onSelect;

  const _SoundSelectionSheet({
    required this.title,
    required this.selector,
    required this.onSelect,
    this.labelFor,
  });

  @override
  Widget build(BuildContext context) {
    return BlocSelector<SoundBloc, SoundState, _SheetData>(
      selector: selector,
      builder: (context, data) {
        final (options, selected, loading) = data;

        return SelectionSheet(
          title: title,
          loading: loading,
          options: [
            for (final option in options)
              SelectionOption(
                key: ValueKey(option),
                label: labelFor?.call(option) ?? option,
                isSelected: option == selected,
                onSelect: () {
                  if (option != selected) onSelect(context, option);
                },
              ),
          ],
        );
      },
    );
  }
}

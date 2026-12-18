import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/core/constants/icons.dart';
import 'package:mechanix_settings/core/widgets/custom_loader.dart';
import 'package:mechanix_settings/features/bluetooth/blocs/bluetooth_bloc.dart';
import 'package:mechanix_settings/features/bluetooth/blocs/bluetooth_send_bloc.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/bluetooth_adapter.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/bluetooth_device.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/file_transfer.dart';
import 'package:mechanix_settings/features/bluetooth/presentation/widgets/bluetooth_adapter_tile.dart';
import 'package:mechanix_settings/features/bluetooth/presentation/widgets/bluetooth_device_list_item.dart';
import 'package:mechanix_settings/features/bluetooth/presentation/widgets/bluetooth_power_tile.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';
import 'package:widgets/widgets.dart';

/// The whole window when Settings is started with `--bluetooth-send`: choose
/// an adapter if there are two or more, then a device, watch the file go,
/// then close. Closing it stops a send that is still running.
class BluetoothSendScreen extends StatefulWidget {
  const BluetoothSendScreen({super.key});

  @override
  State<BluetoothSendScreen> createState() => _BluetoothSendScreenState();
}

class _BluetoothSendScreenState extends State<BluetoothSendScreen> {
  late final BluetoothBloc _bluetoothBloc;

  /// Whether to ask for the adapter first: decided once Bluetooth has
  /// loaded, so an adapter plugged in later does not bring the step back.
  bool? _askForAdapter;

  @override
  void initState() {
    super.initState();
    _bluetoothBloc = context.read<BluetoothBloc>();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _bluetoothBloc.add(const ScanBluetoothDevices());
      }
    });
  }

  @override
  void dispose() {
    _bluetoothBloc.add(const StopBluetoothDiscovery());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.colorScheme.surfaceContainerLowest,
      appBar: MechanixAppBar.small(
        primary: false,
        leading: MechanixIconButton.standard(
          key: const Key('bluetooth_send_close'),
          icon: ImageIcon(
            const AssetImage(SettingIcons.cancel),
            color: theme.colorScheme.onSurface,
          ),
          onPressed: () => closeBluetoothSend(context),
        ),
        title: Text(
          l10n.bluetoothSendTitle.toUpperCase(),
          style: theme.textTheme.headlineSmall!.copyWith(
            color: theme.colorScheme.onSurface,
          ),
        ),
        backgroundColor: Colors.transparent,
      ),
      body: BlocBuilder<BluetoothSendBloc, BluetoothSendState>(
        // Also when files first come, to a window opened without any.
        buildWhen: (previous, current) =>
            previous.status != current.status ||
            previous.files.isEmpty != current.files.isEmpty,
        builder: (context, state) {
          if (state.files.isEmpty) {
            return _Message(text: l10n.bluetoothSendNoFiles);
          }
          return switch (state.status) {
            BluetoothSendStatus.choosingDevice =>
              BlocSelector<BluetoothBloc, BluetoothState, (bool, int)>(
                selector: (state) => (state.isLoading, state.adapters.length),
                builder: (context, data) {
                  final (isLoading, adapterCount) = data;
                  if (isLoading && _askForAdapter == null) {
                    return const Center(child: CustomLoader());
                  }
                  _askForAdapter ??= adapterCount >= 2;
                  return _askForAdapter!
                      ? _AdapterChooser(
                          onChosen: () =>
                              setState(() => _askForAdapter = false),
                        )
                      : const _DeviceChooser();
                },
              ),
            BluetoothSendStatus.sending => const _Sending(),
            BluetoothSendStatus.finished => const _Finished(),
          };
        },
      ),
    );
  }
}

/// Stops a running send and closes the window. obexd also ends the session
/// when this process leaves the bus, if the cancel has not reached it.
void closeBluetoothSend(BuildContext context) {
  final sendBloc = context.read<BluetoothSendBloc>();
  if (sendBloc.state.status == BluetoothSendStatus.sending) {
    sendBloc.add(const CancelSendingFiles());
  }
  SystemNavigator.pop();
}

/// The first step when there are two adapters or more: choosing one
/// switches to it, and moves on to the devices.
class _AdapterChooser extends StatelessWidget {
  const _AdapterChooser({required this.onChosen});

  final VoidCallback onChosen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return BlocSelector<BluetoothBloc, BluetoothState, List<BluetoothAdapter>>(
      selector: (state) => state.adapters,
      builder: (context, adapters) {
        return ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 16),
              child: Text(
                AppLocalizations.of(context)!.bluetoothSendChooseAdapter,
                style: theme.textTheme.titleLarge!.copyWith(
                  color: theme.colorScheme.onSecondaryFixed,
                ),
              ),
            ),
            ...bluetoothAdapterOptions(context, adapters, onChosen: onChosen),
          ],
        );
      },
    );
  }
}

class _DeviceChooser extends StatelessWidget {
  const _DeviceChooser();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final fileCount = context.select(
      (BluetoothSendBloc bloc) => bloc.state.files.length,
    );

    return BlocBuilder<BluetoothBloc, BluetoothState>(
      builder: (context, state) {
        return ListView(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              child: Text(
                state.isKnownOn
                    ? l10n.bluetoothSendChooseDevice(fileCount)
                    : l10n.bluetoothSendTurnOn,
                style: theme.textTheme.titleLarge!.copyWith(
                  color: theme.colorScheme.onSecondaryFixed,
                ),
              ),
            ),
            const BluetoothPowerTile(),
            const BluetoothAdapterTile(),
            if (state.isKnownOn) ...[
              _SectionHeader(title: l10n.myDevices),
              for (final device in state.pairedDevices)
                _DeviceTile(device: device),
              _SectionHeader(title: l10n.otherDevices, busy: state.isScanning),
              for (final device in state.discoveredDevices)
                _DeviceTile(device: device),
            ],
          ],
        );
      },
    );
  }
}

class _DeviceTile extends StatelessWidget {
  const _DeviceTile({required this.device});

  final BluetoothDevice device;

  @override
  Widget build(BuildContext context) {
    return BluetoothDeviceListItem(
      key: ValueKey(device.macAddress),
      device: device,
      onTap: () {
        // A scan slows a transfer down, and the list is no longer needed.
        final bluetoothBloc = context.read<BluetoothBloc>();
        bluetoothBloc.add(const StopBluetoothDiscovery());
        // The device is one of the adapter in use's: send through it.
        final adapter = bluetoothBloc.state.adapters.firstWhereOrNull(
          (adapter) => adapter.isInUse,
        );
        context.read<BluetoothSendBloc>().add(
          SendFilesToDevice(device, adapterAddress: adapter?.address),
        );
      },
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.busy = false});

  final String title;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      children: [
        const MechanixDivider(space: 0),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: context.textTheme.titleLarge?.copyWith(
                    color: colorScheme.onSecondaryFixed,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ),
              if (busy)
                SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      colorScheme.primary,
                    ),
                    backgroundColor: colorScheme.secondaryContainer,
                  ),
                ),
            ],
          ),
        ),
        const MechanixDivider(space: 0),
      ],
    );
  }
}

class _Sending extends StatelessWidget {
  const _Sending();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return BlocBuilder<BluetoothSendBloc, BluetoothSendState>(
      builder: (context, state) {
        final progress = state.progress;
        final index = progress?.fileIndex ?? state.sentCount;
        // Until the first file starts, obexd is still connecting.
        final fraction = progress != null && progress.size > 0
            ? progress.transferred / progress.size
            : null;

        return Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.bluetoothSendingTo(state.device?.name ?? ''),
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: 16),
              Text(
                l10n.bluetoothSendFileOf(index + 1, state.files.length),
                style: theme.textTheme.bodyLarge!.copyWith(
                  color: theme.colorScheme.onSecondaryFixed,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                state.files[index].split('/').last,
                style: theme.textTheme.titleLarge,
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
              const SizedBox(height: 16),
              LinearProgressIndicator(
                value: fraction,
                color: theme.colorScheme.primary,
                backgroundColor: theme.colorScheme.secondaryContainer,
              ),
              const Spacer(),
              _ActionButton(
                key: const Key('bluetooth_send_cancel'),
                icon: SettingIcons.cancel,
                label: l10n.cancel,
                onPressed: () => closeBluetoothSend(context),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Finished extends StatelessWidget {
  const _Finished();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final state = context.watch<BluetoothSendBloc>().state;
    final deviceName = state.device?.name ?? '';
    final fileName = state.progress?.fileName ?? '';

    return _Message(
      text: switch (state.error) {
        BluetoothSendError.connectFailed => l10n.bluetoothSendConnectFailed(
          deviceName,
        ),
        _ => l10n.bluetoothSendSent(
          state.sentCount,
          state.files.length,
          deviceName,
        ),
      },
      detail: switch (state.progress?.failure) {
        FileTransferFailure.declinedOrLost => l10n.bluetoothSendFileFailed(
          fileName,
        ),
        FileTransferFailure.serviceStopped => l10n.bluetoothSendServiceStopped(
          fileName,
        ),
        FileTransferFailure.cancelled || null => null,
      },
      onRetry: state.error == null
          ? null
          : () => context.read<BluetoothSendBloc>().add(
              const RetrySendingFiles(),
            ),
    );
  }
}

/// A closing message with a Done button, and Retry when there is [onRetry].
class _Message extends StatelessWidget {
  const _Message({required this.text, this.detail, this.onRetry});

  final String text;
  final String? detail;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text, style: theme.textTheme.headlineSmall),
          if (detail != null) ...[
            const SizedBox(height: 12),
            Text(
              detail!,
              style: theme.textTheme.bodyLarge!.copyWith(
                color: theme.colorScheme.onSecondaryFixed,
              ),
            ),
          ],
          const Spacer(),
          Row(
            children: [
              Expanded(
                child: _ActionButton(
                  key: const Key('bluetooth_send_done'),
                  icon: SettingIcons.check,
                  label: l10n.done,
                  onPressed: () => SystemNavigator.pop(),
                ),
              ),
              if (onRetry != null) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: _ActionButton(
                    key: const Key('bluetooth_send_retry'),
                    icon: SettingIcons.refresh,
                    label: l10n.retry,
                    onPressed: onRetry,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// A full-width button at the bottom of the window.
class _ActionButton extends StatelessWidget {
  const _ActionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final String icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return MechanixButton.outline(
      size: ButtonSize.large,
      widthSizing: ButtonLayoutSizing.fill,
      icon: ImageIcon(
        AssetImage(icon),
        size: 32,
        color: Theme.of(context).colorScheme.onSurface,
      ),
      label: label.toUpperCase(),
      onPressed: onPressed,
    );
  }
}

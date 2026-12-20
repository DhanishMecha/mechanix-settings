import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/core/constants/icons.dart';
import 'package:mechanix_settings/core/widgets/custom_loader.dart';
import 'package:mechanix_settings/features/bluetooth/blocs/bluetooth_bloc.dart';
import 'package:mechanix_settings/features/bluetooth/blocs/bluetooth_send_bloc.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/bluetooth_device.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/file_transfer.dart';
import 'package:mechanix_settings/features/bluetooth/presentation/widgets/bluetooth_adapter_tile.dart';
import 'package:mechanix_settings/features/bluetooth/presentation/widgets/bluetooth_device_sections.dart';
import 'package:mechanix_settings/features/bluetooth/presentation/widgets/bluetooth_power_tile.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';
import 'package:widgets/widgets.dart';

/// The whole window when Settings is started with `--bluetooth-send`: choose a
/// device, watch the file go, then close. Closing it stops a send that is still running.
class BluetoothSendScreen extends StatefulWidget {
  const BluetoothSendScreen({super.key});

  @override
  State<BluetoothSendScreen> createState() => _BluetoothSendScreenState();
}

class _BluetoothSendScreenState extends State<BluetoothSendScreen> {
  late final BluetoothBloc _bluetoothBloc;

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
            // Until Bluetooth loads its power state is unknown, and the
            // device list would ask to turn it on.
            BluetoothSendStatus.choosingDevice =>
              BlocSelector<BluetoothBloc, BluetoothState, bool>(
                selector: (state) => state.isLoading,
                builder: (context, isLoading) => isLoading
                    ? const Center(child: CustomLoader())
                    : const _DeviceChooser(),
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

class _DeviceChooser extends StatelessWidget {
  const _DeviceChooser();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BlocSelector<BluetoothBloc, BluetoothState, bool>(
                selector: (state) => state.isKnownOn,
                builder: (context, isOn) => isOn
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                        child: Text(
                          l10n.bluetoothSendTurnOn,
                          style: theme.textTheme.titleLarge!.copyWith(
                            color: theme.colorScheme.onSecondaryFixed,
                          ),
                        ),
                      ),
              ),
              const BluetoothPowerTile(),
              const BluetoothAdapterTile(),
            ],
          ),
        ),
        BluetoothDeviceSections(
          onDeviceTap: (device) => _sendTo(context, device),
          onConnectedTap: (device) => _sendTo(context, device),
        ),
      ],
    );
  }

  void _sendTo(BuildContext context, BluetoothDevice device) {
    final bluetoothBloc = context.read<BluetoothBloc>();
    // A scan slows a transfer down, and the list is no longer needed.
    bluetoothBloc.add(const StopBluetoothDiscovery());
    // The device is one of the adapter in use's: send through it.
    final adapter = bluetoothBloc.state.adapters.firstWhereOrNull(
      (adapter) => adapter.isInUse,
    );
    context.read<BluetoothSendBloc>().add(
      SendFilesToDevice(device, adapterAddress: adapter?.address),
    );
  }
}

class _Sending extends StatelessWidget {
  const _Sending();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    // Changes only when the next file starts or files are added: the
    // progress of a file is left to _TransferProgress, so the rest is not
    // rebuilt for each update. [files] is the same list until files are added.
    final (:deviceName, :index, :files) = context.select((
      BluetoothSendBloc bloc,
    ) {
      final state = bloc.state;
      return (
        deviceName: state.device?.name ?? '',
        index: state.progress?.fileIndex ?? state.sentCount,
        files: state.files,
      );
    });
    final names = [for (final path in files) path.split('/').last];
    final waiting = names.skip(index + 1);

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.bluetoothSendingTo(deviceName),
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: 16),
          Text(
            l10n.bluetoothSendFileOf(index + 1, names.length),
            style: theme.textTheme.bodyLarge!.copyWith(
              color: theme.colorScheme.onSecondaryFixed,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            names[index],
            style: theme.textTheme.titleLarge,
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),
          const SizedBox(height: 16),
          const _TransferProgress(),
          if (waiting.isEmpty)
            const Spacer()
          else ...[
            const SizedBox(height: 24),
            Text(
              l10n.bluetoothSendUpNext,
              style: theme.textTheme.bodyLarge!.copyWith(
                color: theme.colorScheme.onSecondaryFixed,
              ),
            ),
            const SizedBox(height: 4),
            Expanded(
              child: ListView(
                children: [
                  for (final name in waiting)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Text(
                        name,
                        style: theme.textTheme.titleMedium,
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
          _ActionButton(
            key: const Key('bluetooth_send_cancel'),
            icon: SettingIcons.cancel,
            label: l10n.cancel,
            onPressed: () => closeBluetoothSend(context),
          ),
        ],
      ),
    );
  }
}

/// The progress bar and details of the file being sent: the only part of
/// [_Sending] rebuilt for each progress update.
class _TransferProgress extends StatelessWidget {
  const _TransferProgress();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = context.select(
      (BluetoothSendBloc bloc) => bloc.state.progress,
    );
    // Until the first file starts, obexd is still connecting.
    final started = progress != null && progress.size > 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LinearProgressIndicator(
          value: started ? progress.transferred / progress.size : null,
          color: theme.colorScheme.primary,
          backgroundColor: theme.colorScheme.secondaryContainer,
        ),
        if (started) ...[const SizedBox(height: 8), _TransferDetails(progress)],
      ],
    );
  }
}

/// Bytes sent and speed of the file being sent.
class _TransferDetails extends StatefulWidget {
  const _TransferDetails(this.progress);

  final FileTransferProgress progress;

  @override
  State<_TransferDetails> createState() => _TransferDetailsState();
}

class _TransferDetailsState extends State<_TransferDetails> {
  /// Timed from the first bytes of the file, so the time the receiver takes
  /// to accept it does not count.
  final _stopwatch = Stopwatch();
  int? _startBytes;

  @override
  void initState() {
    super.initState();
    _startTiming();
  }

  @override
  void didUpdateWidget(_TransferDetails oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.progress.fileIndex != oldWidget.progress.fileIndex) {
      _startBytes = null;
      _stopwatch.reset();
    }
    _startTiming();
  }

  void _startTiming() {
    if (_startBytes == null && widget.progress.transferred > 0) {
      _startBytes = widget.progress.transferred;
      _stopwatch.start();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = widget.progress;
    final start = _startBytes;

    return Text(
      transferDetails(
        AppLocalizations.of(context)!,
        transferred: progress.transferred,
        size: progress.size,
        timedBytes: start == null ? 0 : progress.transferred - start,
        elapsed: _stopwatch.elapsed,
      ),
      style: theme.textTheme.bodyLarge!.copyWith(
        color: theme.colorScheme.onSecondaryFixed,
      ),
    );
  }
}

/// "1.2 MB of 4.5 MB · 85 KB/s": the speed is [timedBytes] over [elapsed],
/// left out until some bytes were timed.
@visibleForTesting
String transferDetails(
  AppLocalizations l10n, {
  required int transferred,
  required int size,
  required int timedBytes,
  required Duration elapsed,
}) {
  final bytes = l10n.bluetoothSendBytesOf(
    _formatBytes(transferred),
    _formatBytes(size),
  );
  if (timedBytes == 0 || elapsed == Duration.zero) return bytes;

  final bytesPerSecond = timedBytes * 1000 ~/ elapsed.inMilliseconds;
  return '$bytes · ${l10n.bluetoothSendSpeed(_formatBytes(bytesPerSecond))}';
}

/// Bytes in B, KB, MB or GB: whole numbers up to KB, one decimal above.
String _formatBytes(int bytes) {
  const units = ['B', 'KB', 'MB', 'GB'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  return '${value.toStringAsFixed(unit < 2 ? 0 : 1)} ${units[unit]}';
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

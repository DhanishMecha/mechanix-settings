import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mechanix_settings/core/constants/icons.dart';
import 'package:mechanix_settings/features/wireless/presentation/widgets/network_details/detail_rows.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';
import 'package:widgets/widgets.dart';

class WirelessAddressTile extends StatefulWidget {
  final String networkName;

  const WirelessAddressTile({super.key, required this.networkName});

  @override
  State<WirelessAddressTile> createState() => _WirelessAddressTileState();
}

class _WirelessAddressTileState extends State<WirelessAddressTile> {
  bool _isAddressCopied = false;
  Timer? _copyTimer;

  @override
  void dispose() {
    _copyTimer?.cancel();
    super.dispose();
  }

  void _copyAddress(String address) {
    if (address.isEmpty) return;
    Clipboard.setData(ClipboardData(text: address));
    final l10n = AppLocalizations.of(context)!;

    MechanixSnackbar.text(
      position: MechanixSnackbarPosition.top,
      text: l10n.copiedToClipboard,
    ).show(context);

    setState(() {
      _isAddressCopied = true;
    });
    _copyTimer?.cancel();
    _copyTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() {
          _isAddressCopied = false;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final styles = DetailStyles.of(context);

    return NetworkSelector<String>(
      networkName: widget.networkName,
      select: (network) => network.wirelessAddress,
      builder: (context, address) {
        if (address.isEmpty) return const SizedBox.shrink();

        return MechanixListTile(
          contentPadding: detailRowPadding,
          label: Text(l10n.wirelessAddress, style: styles.title),
          trailingWidgets: [
            if (_isAddressCopied)
              MechanixIconButton.tonal(
                type: IconButtonType.rounded,
                onPressed: () => _copyAddress(address),
                icon: ImageIcon(
                  const AssetImage(SettingIcons.copy),
                  size: 24,
                  color: theme.colorScheme.primary,
                ),
              ),
            GestureDetector(
              onLongPress: () => _copyAddress(address),
              onSecondaryTap: () => _copyAddress(address),
              child: Text(address, style: styles.numericValue),
            ),
          ],
        );
      },
    );
  }
}

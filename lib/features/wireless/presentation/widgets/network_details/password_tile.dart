import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/features/wireless/blocs/wireless_bloc.dart';
import 'package:mechanix_settings/features/wireless/data/models/enums.dart';
import 'package:mechanix_settings/features/wireless/presentation/widgets/network_details/detail_rows.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';
import 'package:widgets/widgets.dart';

/// Most dots shown for a hidden password, so long ones fit the row.
const _maxPasswordDots = 16;

/// Dots shown while the stored password is still being read.
const _loadingPasswordDots = 8;

class PasswordTile extends StatefulWidget {
  final String networkName;

  const PasswordTile({super.key, required this.networkName});

  @override
  State<PasswordTile> createState() => _PasswordTileState();
}

class _PasswordTileState extends State<PasswordTile> {
  bool _obscurePassword = true;

  @override
  Widget build(BuildContext context) {
    // Whether the row shows comes from the network itself, so it is there
    // from the first frame. The password is read by the bloc when the page
    // was requested (LoadSavedPassword) and fills the row in when it arrives.
    return BlocSelector<
      WirelessBloc,
      WirelessState,
      ({bool isSecured, bool isLoaded, String? password})
    >(
      selector: (state) {
        final saved = state.savedPassword;
        final isLoaded = saved?.networkName == widget.networkName;
        return (
          isSecured:
              state.findNetwork(widget.networkName).security !=
              WirelessSecurity.none,
          isLoaded: isLoaded,
          password: isLoaded ? saved!.password : null,
        );
      },
      builder: (context, value) {
        if (!value.isSecured) return const SizedBox.shrink();
        return _buildRow(context, value.isLoaded, value.password);
      },
    );
  }

  Widget _buildRow(BuildContext context, bool isLoaded, String? password) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final styles = DetailStyles.of(context);
    // The eye only works once there is a password to reveal.
    final canReveal = password != null;
    final String text;
    if (!isLoaded) {
      text = '•' * _loadingPasswordDots;
    } else if (password == null) {
      text = '-';
    } else {
      text = _obscurePassword
          ? '•' * min(password.length, _maxPasswordDots)
          : password;
    }
    final isDots = text.startsWith('•');

    return MechanixListTile(
      contentPadding: detailRowPadding,
      // Label and password share the content area, which has a fixed width,
      // so a long revealed password wraps onto more lines instead of
      // overflowing the row.
      content: Row(
        children: [
          Text(l10n.password, style: styles.title),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              text,
              textAlign: TextAlign.end,
              style: styles.value?.copyWith(letterSpacing: isDots ? 2 : null),
            ),
          ),
        ],
      ),
      trailingWidgets: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: canReveal
              ? () {
                  setState(() {
                    _obscurePassword = !_obscurePassword;
                  });
                }
              : null,
          child: Padding(
            padding: const EdgeInsets.all(4.0),
            child: Icon(
              _obscurePassword || !canReveal
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
              size: 20,
              color: canReveal
                  ? theme.colorScheme.onSurfaceVariant
                  : theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.38),
            ),
          ),
        ),
      ],
    );
  }
}

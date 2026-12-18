import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/core/constants/app_routes.dart';
import 'package:widgets/widgets.dart';
import 'package:mechanix_settings/features/bluetooth/data/repositories/bluetooth_repository_impl.dart';
import 'package:mechanix_settings/features/settings_menu/presentation/screens/settings_menu_screen.dart';
import 'package:mechanix_settings/features/wireless/presentation/screens/wireless.dart';
import 'package:mechanix_settings/features/bluetooth/data/repositories/bluetooth_repository.dart';
import 'package:mechanix_settings/features/bluetooth/blocs/bluetooth_bloc.dart';
import 'package:mechanix_settings/features/bluetooth/presentation/screens/bluetooth.dart';
import 'package:mechanix_settings/features/bluetooth/blocs/bluetooth_send_bloc.dart';
import 'package:mechanix_settings/features/bluetooth/data/bluetooth_send_args.dart';
import 'package:mechanix_settings/features/bluetooth/data/bluetooth_share_service.dart';
import 'package:mechanix_settings/features/bluetooth/data/repositories/bluetooth_transfer_repository_impl.dart';
import 'package:mechanix_settings/features/bluetooth/presentation/screens/bluetooth_send_screen.dart';
import 'package:mechanix_settings/features/battery/presentation/screens/battery_screen.dart';
import 'package:mechanix_settings/features/about/presentation/screens/about_screen.dart';
import 'package:mechanix_settings/features/sound/presentation/screens/sound_screen.dart';
import 'package:mechanix_settings/features/language/presentation/screens/language_screen.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';
import 'package:mechanix_settings/app_blocs.dart';
import 'package:mechanix_settings/app_repositories.dart';

/// With `mechanix_settings --bluetooth-send <path>...`, opens on the send screen
/// for those files instead of the menu. With `--bluetooth-send-service`, as the
/// session bus starts it, the files come over D-Bus.
Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();

  final isShareService = args.firstOrNull == '--bluetooth-send-service';
  final shareService = isShareService
      ? await BluetoothShareService.start()
      : null;
  final initialFiles = await shareService?.initialFiles;
  // Either another process already receives the shares, or the share that
  // started this one had nothing to send.
  if (isShareService && initialFiles == null) {
    // Closing flushes the rejection to the caller, which exiting alone drops.
    await shareService?.close();
    exit(0);
  }
  final filesToSend = isShareService ? initialFiles : bluetoothSendFiles(args);

  runApp(
    filesToSend == null
        ? const AppRepositories(child: AppBlocs(child: MechanixSettingsApp()))
        : _BluetoothSendRoot(
            files: filesToSend,
            moreFiles: shareService?.moreFiles,
          ),
  );
}

/// The send window: only Bluetooth, which it needs to find and power devices.
class _BluetoothSendRoot extends StatelessWidget {
  const _BluetoothSendRoot({required this.files, this.moreFiles});

  final List<String> files;
  final Stream<List<String>>? moreFiles;

  @override
  Widget build(BuildContext context) {
    return RepositoryProvider<BluetoothRepository>(
      create: (_) => BluetoothRepositoryImpl(),
      child: MultiBlocProvider(
        providers: [
          BlocProvider<BluetoothBloc>(
            lazy: false,
            create: (context) =>
                BluetoothBloc(context.read<BluetoothRepository>())
                  ..add(const LoadBluetooth()),
          ),
          BlocProvider<BluetoothSendBloc>(
            create: (_) => BluetoothSendBloc(
              BluetoothTransferRepositoryImpl(),
              files: files,
              moreFiles: moreFiles,
            ),
          ),
        ],
        child: const MechanixSettingsApp(home: BluetoothSendScreen()),
      ),
    );
  }
}

class MechanixSettingsApp extends StatelessWidget {
  const MechanixSettingsApp({
    super.key,
    this.home = const SettingsMenuScreen(),
  });

  final Widget home;

  @override
  Widget build(BuildContext context) {
    return MechanixTheme(
      builder: (context, theme, child) {
        final darkTheme = theme.dark;
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'Mechanix Settings',
          theme: darkTheme,
          darkTheme: darkTheme,
          themeMode: theme.mode,
          home: home,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routes: {
            AppRoutes.wireless: (_) => const WirelessScreen(),
            AppRoutes.bluetooth: (_) => const BluetoothScreen(),
            AppRoutes.battery: (_) => const BatteryScreen(),
            AppRoutes.about: (_) => const AboutScreen(),
            AppRoutes.sound: (_) => const SoundScreen(),
            AppRoutes.language: (_) => const LanguageScreen(),
          },
        );
      },
    );
  }
}

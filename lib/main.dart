import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/core/constants/app_routes.dart';
import 'package:widgets/widgets.dart';
import 'package:mechanix_settings/features/bluetooth/data/repositories/bluetooth_repository_impl.dart';
import 'package:mechanix_settings/features/date_time/data/repositories/date_time_repository.dart';
import 'package:mechanix_settings/features/date_time/data/repositories/date_time_repository_impl.dart';
import 'package:mechanix_settings/features/date_time/blocs/date_time_bloc.dart';
import 'package:mechanix_settings/features/date_time/blocs/date_time_event.dart';
import 'package:mechanix_settings/features/display/blocs/display_bloc.dart';
import 'package:mechanix_settings/features/display/blocs/display_event.dart';
import 'package:mechanix_settings/features/display/data/repositories/display_repository.dart';
import 'package:mechanix_settings/features/display/data/repositories/display_repository_impl.dart';
import 'package:mechanix_settings/features/settings_menu/presentation/screens/settings_menu_screen.dart';
import 'package:mechanix_settings/features/wireless/data/repositories/wireless_repository.dart';
import 'package:mechanix_settings/features/wireless/data/repositories/wireless_repository_impl.dart';
import 'package:mechanix_settings/features/wireless/blocs/wireless_bloc.dart';
import 'package:mechanix_settings/features/wireless/presentation/screens/wireless.dart';
import 'package:mechanix_settings/features/bluetooth/data/repositories/bluetooth_repository.dart';
import 'package:mechanix_settings/features/bluetooth/blocs/bluetooth_bloc.dart';
import 'package:mechanix_settings/features/bluetooth/presentation/screens/bluetooth.dart';
import 'package:mechanix_settings/features/bluetooth/data/bluetooth_send_args.dart';
import 'package:mechanix_settings/features/bluetooth/blocs/bluetooth_send_bloc.dart';
import 'package:mechanix_settings/features/bluetooth/data/repositories/bluetooth_transfer_repository_impl.dart';
import 'package:mechanix_settings/features/bluetooth/presentation/screens/bluetooth_send_screen.dart';
import 'package:mechanix_settings/features/battery/data/repositories/battery_repository.dart';
import 'package:mechanix_settings/features/battery/data/repositories/battery_repository_impl.dart';
import 'package:mechanix_settings/features/battery/blocs/battery_bloc.dart';
import 'package:mechanix_settings/features/battery/blocs/battery_event.dart';
import 'package:mechanix_settings/features/battery/presentation/screens/battery_screen.dart';
import 'package:mechanix_settings/features/about/data/repositories/about_repository.dart';
import 'package:mechanix_settings/features/about/data/repositories/about_repository_impl.dart';
import 'package:mechanix_settings/features/about/blocs/about_bloc.dart';
import 'package:mechanix_settings/features/about/blocs/about_event.dart';
import 'package:mechanix_settings/features/about/presentation/screens/about_screen.dart';
import 'package:mechanix_settings/features/sound/data/repositories/sound_repository.dart';
import 'package:mechanix_settings/features/sound/data/repositories/sound_repository_impl.dart';
import 'package:mechanix_settings/features/sound/blocs/sound_bloc.dart';
import 'package:mechanix_settings/features/sound/blocs/sound_event.dart';
import 'package:mechanix_settings/features/sound/presentation/screens/sound_screen.dart';
import 'package:mechanix_settings/features/language/data/repositories/language_repository.dart';
import 'package:mechanix_settings/features/language/data/repositories/language_repository_impl.dart';
import 'package:mechanix_settings/features/language/blocs/language_bloc.dart';
import 'package:mechanix_settings/features/language/blocs/language_event.dart';
import 'package:mechanix_settings/features/language/presentation/screens/language_screen.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';

/// With `mechanix_settings --bluetooth-send <path>...`, opens on the send screen
/// for those files instead of the menu.
void main(List<String> args) {
  WidgetsFlutterBinding.ensureInitialized();

  final filesToSend = bluetoothSendFiles(args);

  runApp(
    MultiRepositoryProvider(
      providers: [
        RepositoryProvider<WirelessRepository>(
          create: (_) => WirelessRepositoryImpl()..init(),
        ),
        RepositoryProvider<BluetoothRepository>(
          create: (_) => BluetoothRepositoryImpl(),
        ),
        RepositoryProvider<DateTimeRepository>(
          create: (_) => DateTimeRepositoryImpl(),
        ),
        RepositoryProvider<BatteryRepository>(
          create: (_) => BatteryRepositoryImpl(),
        ),
        RepositoryProvider<AboutRepository>(
          create: (_) => AboutRepositoryImpl(),
        ),
        RepositoryProvider<SoundRepository>(
          create: (_) => SoundRepositoryImpl(),
        ),
        RepositoryProvider<LanguageRepository>(
          create: (_) => LanguageRepositoryImpl(),
        ),
        RepositoryProvider<DisplayRepository>(
          create: (_) => DisplayRepositoryImpl(),
        ),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider<WirelessBloc>(
            lazy: false,
            create: (context) => WirelessBloc(
              wirelessRepository: context.read<WirelessRepository>(),
            )..add(InitWifi()),
          ),
          BlocProvider<BluetoothBloc>(
            lazy: false,
            create: (context) =>
                BluetoothBloc(context.read<BluetoothRepository>())
                  ..add(const LoadBluetooth()),
          ),
          BlocProvider<DateTimeBloc>(
            create: (context) =>
                DateTimeBloc(context.read<DateTimeRepository>())
                  ..add(const InitializeDateTimeEvent()),
          ),
          BlocProvider<BatteryBloc>(
            create: (context) {
              final bloc = BatteryBloc(
                batteryRepository: context.read<BatteryRepository>(),
              );

              bloc
                ..add(const BatteryInit())
                ..add(const BatteryInfoRequested());

              return bloc;
            },
          ),
          BlocProvider<AboutBloc>(
            create: (context) =>
                AboutBloc(context.read<AboutRepository>())
                  ..add(const LoadAboutDetails()),
          ),
          BlocProvider<SoundBloc>(
            lazy: false,
            create: (context) =>
                SoundBloc(soundRepository: context.read<SoundRepository>())
                  ..add(const SoundInit())
                  ..add(const LoadSoundSettings()),
          ),
          BlocProvider<LanguageBloc>(
            create: (context) =>
                LanguageBloc(context.read<LanguageRepository>())
                  ..add(const InitializeLanguage()),
          ),
          BlocProvider<DisplayBloc>(
            create: (context) => DisplayBloc(context.read<DisplayRepository>())
              ..add(const DisplayInit())
              ..add(const LoadDisplaySettings()),
          ),
        ],
        child: MechanixSettingsApp(
          home: filesToSend == null
              ? const SettingsMenuScreen()
              : BlocProvider<BluetoothSendBloc>(
                  create: (_) => BluetoothSendBloc(
                    BluetoothTransferRepositoryImpl(),
                    files: filesToSend,
                  ),
                  child: const BluetoothSendScreen(),
                ),
        ),
      ),
    ),
  );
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
            AppRoutes.wireless: (context) => BlocProvider.value(
              value: context.read<WirelessBloc>(),
              child: const WirelessScreen(),
            ),
            AppRoutes.bluetooth: (context) => BlocProvider.value(
              value: context.read<BluetoothBloc>(),
              child: const BluetoothScreen(),
            ),
            AppRoutes.battery: (context) => BlocProvider.value(
              value: context.read<BatteryBloc>(),
              child: const BatteryScreen(),
            ),
            AppRoutes.about: (context) => BlocProvider.value(
              value: context.read<AboutBloc>(),
              child: const AboutScreen(),
            ),
            AppRoutes.sound: (context) => BlocProvider.value(
              value: context.read<SoundBloc>(),
              child: const SoundScreen(),
            ),
            AppRoutes.language: (context) => BlocProvider.value(
              value: context.read<LanguageBloc>(),
              child: const LanguageScreen(),
            ),
          },
        );
      },
    );
  }
}

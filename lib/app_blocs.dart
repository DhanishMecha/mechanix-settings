import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/features/about/blocs/about_bloc.dart';
import 'package:mechanix_settings/features/about/blocs/about_event.dart';
import 'package:mechanix_settings/features/about/data/repositories/about_repository.dart';
import 'package:mechanix_settings/features/battery/blocs/battery_bloc.dart';
import 'package:mechanix_settings/features/battery/blocs/battery_event.dart';
import 'package:mechanix_settings/features/battery/data/repositories/battery_repository.dart';
import 'package:mechanix_settings/features/bluetooth/blocs/bluetooth_bloc.dart';
import 'package:mechanix_settings/features/bluetooth/data/repositories/bluetooth_repository.dart';
import 'package:mechanix_settings/features/date_time/blocs/date_time_bloc.dart';
import 'package:mechanix_settings/features/date_time/blocs/date_time_event.dart';
import 'package:mechanix_settings/features/date_time/data/repositories/date_time_repository.dart';
import 'package:mechanix_settings/features/display/blocs/display_bloc.dart';
import 'package:mechanix_settings/features/display/blocs/display_event.dart';
import 'package:mechanix_settings/features/display/data/repositories/display_repository.dart';
import 'package:mechanix_settings/features/language/blocs/language_bloc.dart';
import 'package:mechanix_settings/features/language/blocs/language_event.dart';
import 'package:mechanix_settings/features/language/data/repositories/language_repository.dart';
import 'package:mechanix_settings/features/sound/blocs/sound_bloc.dart';
import 'package:mechanix_settings/features/sound/blocs/sound_event.dart';
import 'package:mechanix_settings/features/sound/data/repositories/sound_repository.dart';
import 'package:mechanix_settings/features/wireless/blocs/wireless_bloc.dart';
import 'package:mechanix_settings/features/wireless/data/repositories/wireless_repository.dart';

/// Every settings feature's bloc, started with its first events, for the
/// screens under [child]. Needs the repositories of `AppRepositories` above it.
class AppBlocs extends StatelessWidget {
  const AppBlocs({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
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
          create: (context) =>
              BatteryBloc(batteryRepository: context.read<BatteryRepository>())
                ..add(const BatteryInit())
                ..add(const BatteryInfoRequested()),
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
      child: child,
    );
  }
}

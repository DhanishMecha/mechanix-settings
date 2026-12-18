import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/features/about/data/repositories/about_repository.dart';
import 'package:mechanix_settings/features/about/data/repositories/about_repository_impl.dart';
import 'package:mechanix_settings/features/battery/data/repositories/battery_repository.dart';
import 'package:mechanix_settings/features/battery/data/repositories/battery_repository_impl.dart';
import 'package:mechanix_settings/features/bluetooth/data/repositories/bluetooth_repository.dart';
import 'package:mechanix_settings/features/bluetooth/data/repositories/bluetooth_repository_impl.dart';
import 'package:mechanix_settings/features/date_time/data/repositories/date_time_repository.dart';
import 'package:mechanix_settings/features/date_time/data/repositories/date_time_repository_impl.dart';
import 'package:mechanix_settings/features/display/data/repositories/display_repository.dart';
import 'package:mechanix_settings/features/display/data/repositories/display_repository_impl.dart';
import 'package:mechanix_settings/features/language/data/repositories/language_repository.dart';
import 'package:mechanix_settings/features/language/data/repositories/language_repository_impl.dart';
import 'package:mechanix_settings/features/sound/data/repositories/sound_repository.dart';
import 'package:mechanix_settings/features/sound/data/repositories/sound_repository_impl.dart';
import 'package:mechanix_settings/features/wireless/data/repositories/wireless_repository.dart';
import 'package:mechanix_settings/features/wireless/data/repositories/wireless_repository_impl.dart';

/// Every feature's repository, for the blocs and screens under [child].
class AppRepositories extends StatelessWidget {
  const AppRepositories({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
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
      child: child,
    );
  }
}

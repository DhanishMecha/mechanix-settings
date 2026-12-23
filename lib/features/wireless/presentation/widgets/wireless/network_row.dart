import 'package:equatable/equatable.dart';
import 'package:mechanix_settings/features/wireless/data/models/enums.dart';
import 'package:mechanix_settings/features/wireless/data/models/wifi_network.dart';

/// What a network row displays: its name and signal icon.
/// Selectors return rows instead of whole [WifiNetwork]s.
class NetworkRow extends Equatable {
  NetworkRow.of(WifiNetwork network)
    : name = network.name,
      signalType = network.signalType;

  final String name;
  final WifiSignalType signalType;

  @override
  List<Object?> get props => [name, signalType];
}

/// A list of [NetworkRow]s with value equality.
class NetworkRows extends Equatable {
  NetworkRows.of(Iterable<WifiNetwork> networks)
    : items = networks.map(NetworkRow.of).toList(growable: false);

  final List<NetworkRow> items;

  @override
  List<Object?> get props => [items];
}

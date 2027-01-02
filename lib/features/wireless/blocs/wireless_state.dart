import 'package:equatable/equatable.dart';
import 'package:mechanix_settings/features/wireless/data/models/enums.dart';
import 'package:mechanix_settings/features/wireless/data/models/wifi_adapter.dart';
import 'package:mechanix_settings/features/wireless/data/models/wifi_network.dart';
import 'package:nm/nm.dart';

class WirelessFailure extends Equatable {
  final WirelessErrorType type;
  final String? message;
  final Map<String, dynamic>? data;

  const WirelessFailure({required this.type, this.message, this.data});

  @override
  List<Object?> get props => [type, message, data];
}

class WirelessState extends Equatable {
  static const _unset = Object();

  final bool isWirelessOn;
  final List<WifiAdapter> adapters;
  final NetworkManagerConnectivityState connectivityState;
  final bool isScanning;
  final List<WifiNetwork> savedNetworks;
  final List<WifiNetwork> availableNetworks;
  final List<WifiNetwork> myNetworks;
  final String? connectingNetworkName;
  final String? connectedNetworkName;
  final WirelessFailure? error;

  /// Stored password of the network whose details page was opened last,
  /// read by [LoadSavedPassword]. `password` is `null` when none is stored.
  final ({String networkName, String? password})? savedPassword;

  const WirelessState({
    this.isWirelessOn = false,
    this.adapters = const [],
    this.connectivityState = NetworkManagerConnectivityState.unknown,
    this.isScanning = false,
    this.savedNetworks = const [],
    this.availableNetworks = const [],
    this.myNetworks = const [],
    this.connectingNetworkName,
    this.connectedNetworkName,
    this.error,
    this.savedPassword,
  });

  /// Resolves the network shown on the details screen for [name]: the saved
  /// profile first, then a scanned access point, otherwise a placeholder.
  WifiNetwork findNetwork(String name) {
    for (final network in savedNetworks) {
      if (network.name == name) return network;
    }
    for (final network in availableNetworks) {
      if (network.name == name) return network;
    }
    return WifiNetwork(name: name);
  }

  bool get hasNoInternet =>
      connectingNetworkName == null &&
      connectedNetworkName != null &&
      (connectivityState == NetworkManagerConnectivityState.none ||
          connectivityState == NetworkManagerConnectivityState.limited);

  WirelessState copyWith({
    bool? isWirelessOn,
    List<WifiAdapter>? adapters,
    NetworkManagerConnectivityState? connectivityState,
    bool? isScanning,
    List<WifiNetwork>? savedNetworks,
    List<WifiNetwork>? availableNetworks,
    List<WifiNetwork>? myNetworks,
    Object? connectingNetworkName = _unset,
    Object? connectedNetworkName = _unset,
    Object? error = _unset,
    ({String networkName, String? password})? savedPassword,
  }) {
    return WirelessState(
      isWirelessOn: isWirelessOn ?? this.isWirelessOn,
      adapters: adapters ?? this.adapters,
      connectivityState: connectivityState ?? this.connectivityState,
      isScanning: isScanning ?? this.isScanning,
      savedNetworks: savedNetworks ?? this.savedNetworks,
      availableNetworks: availableNetworks ?? this.availableNetworks,
      myNetworks: myNetworks ?? this.myNetworks,
      connectingNetworkName: connectingNetworkName == _unset
          ? this.connectingNetworkName
          : connectingNetworkName as String?,
      connectedNetworkName: connectedNetworkName == _unset
          ? this.connectedNetworkName
          : connectedNetworkName as String?,
      error: error == _unset ? this.error : error as WirelessFailure?,
      savedPassword: savedPassword ?? this.savedPassword,
    );
  }

  @override
  List<Object?> get props => [
    isWirelessOn,
    adapters,
    connectivityState,
    isScanning,
    savedNetworks,
    availableNetworks,
    myNetworks,
    connectingNetworkName,
    connectedNetworkName,
    error,
    savedPassword,
  ];
}

import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/core/utils/app_logger.dart';
import 'package:mechanix_settings/features/wireless/blocs/wireless_event.dart';
import 'package:mechanix_settings/features/wireless/blocs/wireless_state.dart';
import 'package:mechanix_settings/features/wireless/data/models/enums.dart';
import 'package:mechanix_settings/features/wireless/data/repositories/wireless_repository.dart';
import 'package:nm/nm.dart';

export 'wireless_event.dart';
export 'wireless_state.dart';

/// BLoC responsible for managing the Wi-Fi connectivity state, network scanning,
/// and profile configurations (IP, DNS settings) in the application.
class WirelessBloc extends Bloc<WirelessEvent, WirelessState> {
  final WirelessRepository wirelessRepository;

  // Subscriptions to track NetworkManager status changes reactively.
  StreamSubscription? _wifiEventsSub;
  StreamSubscription? _deviceEventsSub;
  StreamSubscription? _wirelessEventsSub;

  /// Interval between background scans while a network list is visible.
  static const periodicScanInterval = Duration(seconds: 10);

  bool _reloadScheduled = false;
  bool _isLoading = false;
  Timer? _refreshTimer;
  Timer? _scanTimer;
  bool _connectionInProgress = false;

  /// Number of visible screens that requested periodic scanning.
  int _periodicScanClients = 0;

  WirelessBloc({required this.wirelessRepository})
    : super(
        WirelessState(
          isWirelessOn: wirelessRepository.isWirelessEnabled(),
          connectivityState: wirelessRepository.getConnectivityState(),
        ),
      ) {
    on<InitWifi>(_onInit);
    on<LoadWireless>(_onLoadWireless, transformer: droppable());
    on<ToggleWirelessPower>(_onToggleWirelessPower, transformer: restartable());
    on<ScanNetworks>(_onScanNetworks, transformer: droppable());
    on<ConnectToNetworkEvent>(_onConnectToNetwork, transformer: restartable());
    on<AddNetworkEvent>(_onAddNetwork, transformer: restartable());
    on<UpdateNetworkSettingsEvent>(_onUpdateNetworkSettings);
    on<UpdateIPSettingsEvent>(_onUpdateIPSettings);
    on<UpdateIPv6SettingsEvent>(_onUpdateIPv6Settings);
    on<UpdateDNSSettingsEvent>(_onUpdateDNSSettings);
    on<ForgetNetworkEvent>(_onForgetNetwork);
    on<ConnectivityStateChangedEvent>(_onConnectivityStateChanged);
    on<OpenCaptivePortal>(_onOpenCaptivePortal);
    on<StartPeriodicScan>(_onStartPeriodicScan);
    on<StopPeriodicScan>(_onStopPeriodicScan);
  }

  /// Initial setup: listens to D-Bus events and triggers an initial loading of networks.
  Future<void> _onInit(InitWifi event, Emitter<WirelessState> emit) async {
    try {
      await wirelessRepository.init();
      final enabled = wirelessRepository.isWirelessEnabled();
      final connectivity = wirelessRepository.getConnectivityState();
      emit(
        state.copyWith(isWirelessOn: enabled, connectivityState: connectivity),
      );
      await _subscribeToStreams();
      // Load what NetworkManager already knows; no scan at app start. The
      // Wi-Fi screen requests scans while it is visible (StartPeriodicScan).
      add(const LoadWireless(requestScan: false));
      if (_periodicScanClients > 0) {
        add(const ScanNetworks());
        _startPeriodicScan();
      }
    } catch (e, stack) {
      AppLogger.e('Failed to initialize Wi-Fi: $e', stack: stack);
    }
  }

  /// Subscribes to D-Bus event streams for reactive UI updates when settings,
  /// connectivity, or available access points change.
  Future<void> _subscribeToStreams() async {
    await _unsubscribeFromStreams();

    try {
      final wifiEventsStream = wirelessRepository.getWifiEventsStream();
      final deviceEventsStream = wirelessRepository.getDeviceEventsStream();
      final wirelessEventsStream = wirelessRepository
          .getWirelessDeviceEventsStream();

      // Listen to global NetworkManager client property changes
      _wifiEventsSub = wifiEventsStream.listen((events) async {
        if (events.contains('Connectivity')) {
          final connectivity = wirelessRepository.getConnectivityState();
          add(ConnectivityStateChangedEvent(connectivity));
        }

        if (events.contains('State') ||
            events.contains('Connectivity') ||
            events.contains('ActiveConnections') ||
            events.contains('WirelessEnabled') ||
            events.contains('WirelessHardwareEnabled')) {
          await _scheduleWirelessRefresh();
        }
      });

      // Listen to specific Wi-Fi device property changes (e.g., state transitions)
      _deviceEventsSub = deviceEventsStream.listen((events) async {
        await _scheduleWirelessRefresh();
      });

      // Listen to Wi-Fi wireless capabilities changes (e.g., scanned access points list)
      _wirelessEventsSub = wirelessEventsStream.listen((events) async {
        if (events.contains('AccessPoints') ||
            events.contains('ActiveAccessPoint')) {
          await _scheduleWirelessRefresh();
        }
      });
    } catch (e, stack) {
      AppLogger.e('Failed to subscribe to wireless streams: $e', stack: stack);
    }
  }

  void _onConnectivityStateChanged(
    ConnectivityStateChangedEvent event,
    Emitter<WirelessState> emit,
  ) {
    emit(state.copyWith(connectivityState: event.connectivityState));
  }

  /// Reloads the wireless network lists from NetworkManager, ensuring that we
  /// ignore intermediate states to prevent interference (e.g. dismissing password dialogs).
  Future<void> _scheduleWirelessRefresh() async {
    _refreshTimer?.cancel();

    _refreshTimer = Timer(const Duration(milliseconds: 250), () async {
      try {
        if (isClosed) return;

        final deviceState = wirelessRepository.getWifiDeviceState();

        if (_connectionInProgress &&
            (deviceState == NetworkManagerDeviceState.activated ||
                deviceState == NetworkManagerDeviceState.failed)) {
          _connectionInProgress = false;
          add(const LoadWireless(requestScan: false));
          return;
        }

        // Ignore intermediate transient states while authentication/configuration is happening
        if (_connectionInProgress &&
            const {
              NetworkManagerDeviceState.deactivating,
              NetworkManagerDeviceState.disconnected,
              NetworkManagerDeviceState.unavailable,
              NetworkManagerDeviceState.needAuth,
              NetworkManagerDeviceState.prepare,
              NetworkManagerDeviceState.config,
              NetworkManagerDeviceState.ipConfig,
              NetworkManagerDeviceState.ipCheck,
              NetworkManagerDeviceState.secondaries,
              NetworkManagerDeviceState.unmanaged,
              NetworkManagerDeviceState.unknown,
            }.contains(deviceState)) {
          return;
        }

        add(const LoadWireless(requestScan: false));
      } catch (e, stackTrace) {
        AppLogger.e('Failed to refresh wireless state: $e', stack: stackTrace);
      }
    });
  }

  /// Cleans up active stream subscriptions to prevent resource leaks.
  Future<void> _unsubscribeFromStreams() async {
    try {
      await _wifiEventsSub?.cancel();
      _wifiEventsSub = null;

      await _deviceEventsSub?.cancel();
      _deviceEventsSub = null;

      await _wirelessEventsSub?.cancel();
      _wirelessEventsSub = null;
    } catch (e, stackTrace) {
      AppLogger.e(
        'Failed to unsubscribe from wireless streams: $e',
        stack: stackTrace,
      );
    }
  }

  /// Reloads saved and available networks, identifies the currently connected network,
  /// and updates connection status.
  Future<void> _onLoadWireless(
    LoadWireless event,
    Emitter<WirelessState> emit,
  ) async {
    if (_isLoading) {
      _reloadScheduled = true;
      return;
    }
    _isLoading = true;
    _reloadScheduled = false;

    try {
      final isEnabled = wirelessRepository.isWirelessEnabled();
      if (!isEnabled) {
        emit(
          state.copyWith(
            isWirelessOn: false,
            isScanning: false,
            savedNetworks: [],
            myNetworks: [],
            availableNetworks: [],
            connectedNetworkName: null,
            connectingNetworkName: null,
            isCaptivePortal: false,
          ),
        );
        return;
      }

      if (_wifiEventsSub == null) {
        await _subscribeToStreams();
      }

      final savedNetworks = await wirelessRepository.getSavedNetworks();
      final myNetworks = await wirelessRepository.getMyNetworks(
        savedNetworks: savedNetworks,
      );

      final deviceState = wirelessRepository.getWifiDeviceState();

      // Request a Wi-Fi scan only when explicitly needed and the device is not
      // in the middle of establishing a connection.
      final shouldScan =
          event.requestScan &&
          !_connectionInProgress &&
          deviceState != NetworkManagerDeviceState.prepare &&
          deviceState != NetworkManagerDeviceState.config &&
          deviceState != NetworkManagerDeviceState.needAuth &&
          deviceState != NetworkManagerDeviceState.ipConfig &&
          deviceState != NetworkManagerDeviceState.ipCheck;

      final availNets = await wirelessRepository.getAvailableNetworks(
        requestScan: shouldScan,
        savedNetworks: savedNetworks,
      );

      String? connectedName;

      for (final network in myNetworks) {
        if (network.isConnected) {
          connectedName = network.name;
        }
      }

      for (final network in availNets) {
        if (network.isConnected) {
          connectedName = network.name;
        }
      }

      String? connectingName = state.connectingNetworkName;
      WirelessFailure? failure = state.error;

      // Clear the pending connection on success, or report an error if the
      // connection attempt failed or was terminated.
      if (connectingName != null) {
        if (deviceState == NetworkManagerDeviceState.activated &&
            connectedName == connectingName) {
          connectingName = null;
          failure = null;
          _connectionInProgress = false;
        } else if (deviceState == NetworkManagerDeviceState.failed) {
          failure = WirelessFailure(
            type: WirelessErrorType.connectionFailed,
            message: 'Failed to connect to $connectingName',
            data: {'networkName': connectingName},
          );
          connectingName = null;
          _connectionInProgress = false;
        } else if (!_connectionInProgress) {
          failure = WirelessFailure(
            type: WirelessErrorType.connectionFailed,
            message: 'Failed to connect to $connectingName',
            data: {'networkName': connectingName},
          );
          connectingName = null;
        }
      }

      final isCaptivePortal = await wirelessRepository.isCaptivePortal();

      final newState = state.copyWith(
        isWirelessOn: true,
        savedNetworks: savedNetworks,
        myNetworks: myNetworks,
        availableNetworks: availNets,
        connectedNetworkName: connectedName,
        connectingNetworkName: connectingName,
        isCaptivePortal: isCaptivePortal,
        error: failure,
      );

      if (newState != state) {
        emit(newState);
      }
    } catch (e, stackTrace) {
      AppLogger.e('Failed to load wireless networks: $e', stack: stackTrace);
    } finally {
      _isLoading = false;
      if (!isClosed && _reloadScheduled) {
        _reloadScheduled = false;
        add(const LoadWireless(requestScan: false));
      }
    }
  }

  /// Toggles the hardware/software Wi-Fi power state via NetworkManager.
  Future<void> _onToggleWirelessPower(
    ToggleWirelessPower event,
    Emitter<WirelessState> emit,
  ) async {
    try {
      if (event.isEnabled) {
        emit(
          state.copyWith(
            isWirelessOn: true,
            isScanning: true,
            connectingNetworkName: null,
          ),
        );
        await wirelessRepository.setWifiEnabled(true);

        await _subscribeToStreams();
        add(const ScanNetworks());
        if (_periodicScanClients > 0) {
          _startPeriodicScan();
        }
      } else {
        _stopPeriodicScan();
        await wirelessRepository.setWifiEnabled(false);
        await _unsubscribeFromStreams();
        emit(
          state.copyWith(
            isWirelessOn: false,
            isScanning: false,
            connectingNetworkName: null,
            connectedNetworkName: null,
            isCaptivePortal: false,
            savedNetworks: [],
            myNetworks: [],
            availableNetworks: [],
          ),
        );
      }
    } catch (e, stackTrace) {
      AppLogger.e('Failed to toggle wireless: $e', stack: stackTrace);
    }
  }

  /// Manages network scanning state timeout.
  Future<void> _onScanNetworks(
    ScanNetworks event,
    Emitter<WirelessState> emit,
  ) async {
    try {
      if (!state.isWirelessOn) return;

      // A scan takes the radio off-channel; never start one while a
      // connection is being established.
      if (_connectionInProgress) {
        if (state.isScanning) emit(state.copyWith(isScanning: false));
        return;
      }

      emit(state.copyWith(isScanning: true));
      await wirelessRepository.requestScan();

      await Future.delayed(const Duration(seconds: 2));

      if (!isClosed && state.isWirelessOn) {
        emit(state.copyWith(isScanning: false));
      }
    } catch (e, stackTrace) {
      AppLogger.e('Failed to scan wireless networks: $e', stack: stackTrace);
      if (!isClosed) {
        emit(state.copyWith(isScanning: false));
      }
    }
  }

  /// Initiates a connection request to the designated Wi-Fi network.
  Future<void> _onConnectToNetwork(
    ConnectToNetworkEvent event,
    Emitter<WirelessState> emit,
  ) async {
    try {
      _connectionInProgress = true;
      emit(state.copyWith(connectingNetworkName: event.name, error: null));

      await wirelessRepository.connectToNetwork(event.name);
    } catch (e, stackTrace) {
      _connectionInProgress = false;
      emit(
        state.copyWith(
          connectingNetworkName: null,
          error: WirelessFailure(
            type: WirelessErrorType.connectionFailed,
            message: e.toString(),
            data: {'networkName': event.name},
          ),
        ),
      );
      AppLogger.e("Failed to connect", stack: stackTrace);
    }
  }

  /// Adds a new network profile to NetworkManager connection settings.
  Future<void> _onAddNetwork(
    AddNetworkEvent event,
    Emitter<WirelessState> emit,
  ) async {
    try {
      _connectionInProgress = true;
      emit(state.copyWith(connectingNetworkName: event.name, error: null));

      await wirelessRepository.addNetwork(
        event.name,
        event.security,
        password: event.password,
      );

      final savedNetworks = await wirelessRepository.getSavedNetworks();
      final myNetworks = await wirelessRepository.getMyNetworks(
        savedNetworks: savedNetworks,
      );
      final availableNetworks = await wirelessRepository.getAvailableNetworks(
        savedNetworks: savedNetworks,
      );

      emit(
        state.copyWith(
          savedNetworks: savedNetworks,
          myNetworks: myNetworks,
          availableNetworks: availableNetworks,
        ),
      );
    } catch (e, stackTrace) {
      _connectionInProgress = false;
      emit(
        state.copyWith(
          connectingNetworkName: null,
          error: WirelessFailure(
            type: WirelessErrorType.addNetworkFailed,
            message: e.toString(),
            data: {'networkName': event.name},
          ),
        ),
      );
      AppLogger.e('Failed to add network: $e', stack: stackTrace);
    }
  }

  /// Updates connection parameters (e.g. autoconnect / low data mode).
  Future<void> _onUpdateNetworkSettings(
    UpdateNetworkSettingsEvent event,
    Emitter<WirelessState> emit,
  ) async {
    try {
      await wirelessRepository.updateNetwork(event.network);
      final savedNetworks = await wirelessRepository.getSavedNetworks();
      final myNetworks = await wirelessRepository.getMyNetworks(
        savedNetworks: savedNetworks,
      );
      final availableNetworks = await wirelessRepository.getAvailableNetworks(
        savedNetworks: savedNetworks,
      );

      emit(
        state.copyWith(
          savedNetworks: savedNetworks,
          myNetworks: myNetworks,
          availableNetworks: availableNetworks,
        ),
      );
    } catch (e, stackTrace) {
      AppLogger.e('Failed to update network settings: $e', stack: stackTrace);
    }
  }

  /// Updates connection static/dynamic IP Address settings.
  Future<void> _onUpdateIPSettings(
    UpdateIPSettingsEvent event,
    Emitter<WirelessState> emit,
  ) async {
    try {
      await wirelessRepository.updateIPSettings(
        event.network,
        event.ipConfigType,
        event.ipAddress,
        event.subnetMask,
        event.router,
      );

      final savedNetworks = await wirelessRepository.getSavedNetworks();
      final myNetworks = await wirelessRepository.getMyNetworks(
        savedNetworks: savedNetworks,
      );
      final availableNetworks = await wirelessRepository.getAvailableNetworks(
        savedNetworks: savedNetworks,
      );

      emit(
        state.copyWith(
          savedNetworks: savedNetworks,
          myNetworks: myNetworks,
          availableNetworks: availableNetworks,
        ),
      );
    } catch (e, stackTrace) {
      AppLogger.e('Failed to update IP settings: $e', stack: stackTrace);
    }
  }

  /// Updates connection static/dynamic IPv6 Address settings.
  Future<void> _onUpdateIPv6Settings(
    UpdateIPv6SettingsEvent event,
    Emitter<WirelessState> emit,
  ) async {
    try {
      await wirelessRepository.updateIPv6Settings(
        event.network,
        event.ipv6ConfigType,
        event.ipv6Address,
        event.ipv6Prefix,
        event.ipv6Gateway,
      );

      final savedNetworks = await wirelessRepository.getSavedNetworks();
      final myNetworks = await wirelessRepository.getMyNetworks(
        savedNetworks: savedNetworks,
      );
      final availableNetworks = await wirelessRepository.getAvailableNetworks(
        savedNetworks: savedNetworks,
      );

      emit(
        state.copyWith(
          savedNetworks: savedNetworks,
          myNetworks: myNetworks,
          availableNetworks: availableNetworks,
        ),
      );
    } catch (e, stackTrace) {
      AppLogger.e('Failed to update IPv6 settings: $e', stack: stackTrace);
    }
  }

  /// Updates connection DNS configuration.
  Future<void> _onUpdateDNSSettings(
    UpdateDNSSettingsEvent event,
    Emitter<WirelessState> emit,
  ) async {
    try {
      await wirelessRepository.updateDNSSettings(
        event.network,
        event.dnsConfigType,
        event.dnsServers,
        event.dnsSearchDomains,
      );

      final savedNetworks = await wirelessRepository.getSavedNetworks();
      final myNetworks = await wirelessRepository.getMyNetworks(
        savedNetworks: savedNetworks,
      );
      final availableNetworks = await wirelessRepository.getAvailableNetworks(
        savedNetworks: savedNetworks,
      );

      emit(
        state.copyWith(
          savedNetworks: savedNetworks,
          myNetworks: myNetworks,
          availableNetworks: availableNetworks,
        ),
      );
    } catch (e, stackTrace) {
      AppLogger.e('Failed to update DNS settings: $e', stack: stackTrace);
    }
  }

  /// Deletes a saved network profile from NetworkManager connection settings.
  Future<void> _onForgetNetwork(
    ForgetNetworkEvent event,
    Emitter<WirelessState> emit,
  ) async {
    try {
      await wirelessRepository.forgetNetwork(event.network);
      final savedNetworks = await wirelessRepository.getSavedNetworks();
      final myNetworks = await wirelessRepository.getMyNetworks(
        savedNetworks: savedNetworks,
      );
      final availableNetworks = await wirelessRepository.getAvailableNetworks(
        savedNetworks: savedNetworks,
      );

      emit(
        state.copyWith(
          savedNetworks: savedNetworks,
          myNetworks: myNetworks,
          availableNetworks: availableNetworks,
          connectedNetworkName: state.connectedNetworkName == event.network.name
              ? null
              : state.connectedNetworkName,
          connectingNetworkName:
              state.connectingNetworkName == event.network.name
              ? null
              : state.connectingNetworkName,
        ),
      );
    } catch (e, stackTrace) {
      AppLogger.e('Failed to forget network: $e', stack: stackTrace);
    }
  }

  void _onStartPeriodicScan(
    StartPeriodicScan event,
    Emitter<WirelessState> emit,
  ) {
    _periodicScanClients++;
    if (_periodicScanClients == 1) {
      // Refresh the list right away when it becomes visible.
      add(const ScanNetworks());
      _startPeriodicScan();
    }
  }

  void _onStopPeriodicScan(
    StopPeriodicScan event,
    Emitter<WirelessState> emit,
  ) {
    if (_periodicScanClients == 0) return;
    _periodicScanClients--;
    if (_periodicScanClients == 0) {
      _stopPeriodicScan();
    }
  }

  /// Starts periodic Wi-Fi scanning every [periodicScanInterval]. Only runs
  /// while a screen requested it via [StartPeriodicScan].
  void _startPeriodicScan() {
    _scanTimer?.cancel();
    _scanTimer = Timer.periodic(periodicScanInterval, (_) {
      if (isClosed) return;
      if (!wirelessRepository.isWirelessEnabled()) return;
      if (_connectionInProgress) return;

      // Do not scan while the device is (re)establishing a link.
      const busyStates = {
        NetworkManagerDeviceState.prepare,
        NetworkManagerDeviceState.config,
        NetworkManagerDeviceState.needAuth,
        NetworkManagerDeviceState.ipConfig,
        NetworkManagerDeviceState.ipCheck,
        NetworkManagerDeviceState.secondaries,
        NetworkManagerDeviceState.deactivating,
      };
      if (busyStates.contains(wirelessRepository.getWifiDeviceState())) return;

      add(const ScanNetworks());
    });
  }

  /// Stops periodic Wi-Fi scanning.
  void _stopPeriodicScan() {
    _scanTimer?.cancel();
    _scanTimer = null;
  }

  Future<void> _onOpenCaptivePortal(
    OpenCaptivePortal event,
    Emitter<WirelessState> emit,
  ) async {
    try {
      await wirelessRepository.openCaptivePortal();
    } catch (e, stackTrace) {
      AppLogger.e('Failed to open captive portal: $e', stack: stackTrace);
    }
  }

  @override
  Future<void> close() async {
    try {
      _refreshTimer?.cancel();
      _stopPeriodicScan();

      await _unsubscribeFromStreams();
    } catch (e, stackTrace) {
      AppLogger.e('Failed to close WirelessBloc: $e', stack: stackTrace);
    } finally {
      await super.close();
    }
  }
}

import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mechanix_settings/core/utils/app_logger.dart';
import 'package:mechanix_settings/features/wireless/blocs/wireless_event.dart';
import 'package:mechanix_settings/features/wireless/blocs/wireless_state.dart';
import 'package:mechanix_settings/features/wireless/data/models/enums.dart';
import 'package:mechanix_settings/features/wireless/data/models/wifi_network.dart';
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
  StreamSubscription? _adapterEventsSub;

  /// Interval between background scans while a network list is visible.
  static const periodicScanInterval = Duration(seconds: 10);

  bool _reloadScheduled = false;
  bool _isLoading = false;
  Timer? _refreshTimer;
  Timer? _scanTimer;

  /// True from a connect request until its outcome is known.
  bool _connectionInProgress = false;

  /// The current attempt, once NetworkManager has started it. Its own state
  /// decides the outcome: the device may still show the previous network as
  /// connected right after the request.
  NetworkManagerActiveConnection? _attempt;

  /// Why the device failed during the current attempt. The failed state lasts
  /// only a moment, so it is recorded when it happens.
  NetworkManagerDeviceStateReason? _failureReason;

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
    // Not droppable: a load requested while one runs is queued by
    // _reloadScheduled, so the final state of an attempt is never missed.
    on<LoadWireless>(_onLoadWireless);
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
    on<WifiAdaptersChanged>(_onAdaptersChanged);
    on<SelectWifiAdapter>(_onSelectAdapter);
    on<StartPeriodicScan>(_onStartPeriodicScan);
    on<StopPeriodicScan>(_onStopPeriodicScan);
    on<LoadSavedPassword>(_onLoadSavedPassword, transformer: restartable());
  }

  /// Initial setup: listens to D-Bus events and triggers an initial loading of networks.
  Future<void> _onInit(InitWifi event, Emitter<WirelessState> emit) async {
    try {
      await wirelessRepository.init();
      final enabled = wirelessRepository.isWirelessEnabled();
      final connectivity = wirelessRepository.getConnectivityState();
      emit(
        state.copyWith(
          isWirelessOn: enabled,
          connectivityState: connectivity,
          adapters: wirelessRepository.getAdapters(),
        ),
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

      // Listen to global NetworkManager client property changes
      _wifiEventsSub = wifiEventsStream.listen((events) async {
        if (events.contains('Devices')) add(const WifiAdaptersChanged());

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

      _subscribeToDeviceStreams();
    } catch (e, stack) {
      AppLogger.e('Failed to subscribe to wireless streams: $e', stack: stack);
    }
  }

  /// Follows the adapters, the one in use closely. Runs without awaiting, so
  /// that overlapping calls never leave a subscription behind.
  void _subscribeToDeviceStreams() {
    _deviceEventsSub?.cancel();
    _wirelessEventsSub?.cancel();
    _adapterEventsSub?.cancel();

    // An adapter that is plugged in is announced unmanaged and with a
    // temporary name; both change a moment later.
    _adapterEventsSub = wirelessRepository.getAdapterEventsStream().listen((
      events,
    ) {
      if (events.contains('Managed') || events.contains('Interface')) {
        add(const WifiAdaptersChanged());
      }
    });

    // Listen to specific Wi-Fi device property changes (e.g., state transitions)
    _deviceEventsSub = wirelessRepository.getDeviceEventsStream().listen((
      events,
    ) async {
      if (events.contains('Ip4Connectivity') ||
          events.contains('Ip6Connectivity')) {
        add(
          ConnectivityStateChangedEvent(
            wirelessRepository.getConnectivityState(),
          ),
        );
      }
      if (_connectionInProgress) {
        _failureReason =
            wirelessRepository.getWifiDeviceFailureReason() ?? _failureReason;
      }
      await _scheduleWirelessRefresh();
    });

    // Listen to Wi-Fi wireless capabilities changes (e.g., scanned access points list)
    _wirelessEventsSub = wirelessRepository
        .getWirelessDeviceEventsStream()
        .listen((events) async {
          if (events.contains('AccessPoints') ||
              events.contains('ActiveAccessPoint')) {
            await _scheduleWirelessRefresh();
          }
        });
  }

  /// An adapter was added, removed or changed, which may have changed the one
  /// in use.
  void _onAdaptersChanged(
    WifiAdaptersChanged event,
    Emitter<WirelessState> emit,
  ) => _showAdapterInUse(emit);

  void _onSelectAdapter(SelectWifiAdapter event, Emitter<WirelessState> emit) {
    if (_connectionInProgress) {
      AppLogger.i('Not switching Wi-Fi adapter while connecting');
      return;
    }

    // Clears an earlier failure, so the same failure again is shown again.
    if (state.error != null) emit(state.copyWith(error: null));
    try {
      wirelessRepository.useAdapter(event.interface);
      _showAdapterInUse(emit);
    } catch (e, stackTrace) {
      AppLogger.e('Failed to switch Wi-Fi adapter: $e', stack: stackTrace);
      emit(
        state.copyWith(
          error: WirelessFailure(
            type: WirelessErrorType.adapterSwitchFailed,
            message: e.toString(),
          ),
        ),
      );
    }
  }

  /// Reports the adapters, and follows and loads the one in use.
  void _showAdapterInUse(Emitter<WirelessState> emit) {
    final adapters = wirelessRepository.getAdapters();
    _subscribeToDeviceStreams();
    emit(
      state.copyWith(
        adapters: adapters,
        connectivityState: wirelessRepository.getConnectivityState(),
      ),
    );
    add(const LoadWireless(requestScan: false));
    if (_periodicScanClients > 0) add(const ScanNetworks());
  }

  void _onConnectivityStateChanged(
    ConnectivityStateChangedEvent event,
    Emitter<WirelessState> emit,
  ) {
    emit(state.copyWith(connectivityState: event.connectivityState));
  }

  /// Reloads the wireless network lists from NetworkManager once events stop
  /// arriving for a moment.
  Future<void> _scheduleWirelessRefresh() async {
    _refreshTimer?.cancel();

    _refreshTimer = Timer(const Duration(milliseconds: 250), () {
      if (isClosed) return;
      add(const LoadWireless(requestScan: false));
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
      await _adapterEventsSub?.cancel();
      _adapterEventsSub = null;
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
        _endAttempt();
        emit(
          state.copyWith(
            isWirelessOn: false,
            isScanning: false,
            savedNetworks: [],
            myNetworks: [],
            availableNetworks: [],
            connectedNetworkName: null,
            connectingNetworkName: null,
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

      // Finish the pending attempt once NetworkManager decided its outcome.
      final attempt = _attempt;
      if (connectingName != null && attempt != null) {
        switch (wirelessRepository.connectionAttemptState(attempt)) {
          case ConnectionAttemptState.inProgress:
            break;
          case ConnectionAttemptState.connected:
            connectingName = null;
            failure = null;
            _endAttempt();
          case ConnectionAttemptState.failed:
            // No secrets: the password dialog was cancelled (or the agent
            // could not ask), so there is nothing to report.
            if (_failureReason != NetworkManagerDeviceStateReason.noSecrets) {
              failure = WirelessFailure(
                type: WirelessErrorType.connectionFailed,
                message: 'Failed to connect to $connectingName',
                data: {'networkName': connectingName},
              );
            }
            connectingName = null;
            _endAttempt();
        }
      }

      final newState = state.copyWith(
        isWirelessOn: true,
        savedNetworks: savedNetworks,
        myNetworks: myNetworks,
        availableNetworks: availNets,
        connectedNetworkName: connectedName,
        connectingNetworkName: connectingName,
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

  void _startAttempt() {
    _connectionInProgress = true;
    _attempt = null;
    _failureReason = null;
  }

  void _endAttempt() {
    _connectionInProgress = false;
    _attempt = null;
    _failureReason = null;
  }

  /// Saved, my and available networks, read again from NetworkManager after
  /// a change.
  Future<
    ({
      List<WifiNetwork> saved,
      List<WifiNetwork> mine,
      List<WifiNetwork> available,
    })
  >
  _readNetworkLists() async {
    final saved = await wirelessRepository.getSavedNetworks();
    final mine = await wirelessRepository.getMyNetworks(savedNetworks: saved);
    final available = await wirelessRepository.getAvailableNetworks(
      requestScan: false,
      savedNetworks: saved,
    );
    return (saved: saved, mine: mine, available: available);
  }

  /// Toggles the hardware/software Wi-Fi power state via NetworkManager.
  Future<void> _onToggleWirelessPower(
    ToggleWirelessPower event,
    Emitter<WirelessState> emit,
  ) async {
    // Clears an earlier failure, so the same failure again is shown again.
    if (state.error != null) emit(state.copyWith(error: null));
    try {
      _endAttempt();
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
        // Keep listening (and the scan timer, which does nothing while Wi-Fi
        // is off): Wi-Fi can be turned on again outside this app.
        await wirelessRepository.setWifiEnabled(false);
        emit(
          state.copyWith(
            isWirelessOn: false,
            isScanning: false,
            connectingNetworkName: null,
            connectedNetworkName: null,
            savedNetworks: [],
            myNetworks: [],
            availableNetworks: [],
          ),
        );
      }
    } catch (e, stackTrace) {
      AppLogger.e('Failed to toggle wireless: $e', stack: stackTrace);
      // Show what Wi-Fi really is, not what was asked for.
      emit(
        state.copyWith(
          isWirelessOn: wirelessRepository.isWirelessEnabled(),
          isScanning: false,
          connectingNetworkName: null,
          error: WirelessFailure(
            type: WirelessErrorType.saveSettingsFailed,
            message: e.toString(),
          ),
        ),
      );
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
      // connection is being established, by this app or by NetworkManager.
      const busyStates = {
        NetworkManagerDeviceState.prepare,
        NetworkManagerDeviceState.config,
        NetworkManagerDeviceState.needAuth,
        NetworkManagerDeviceState.ipConfig,
        NetworkManagerDeviceState.ipCheck,
        NetworkManagerDeviceState.secondaries,
        NetworkManagerDeviceState.deactivating,
      };
      if (_connectionInProgress ||
          busyStates.contains(wirelessRepository.getWifiDeviceState())) {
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
      _startAttempt();
      emit(state.copyWith(connectingNetworkName: event.name, error: null));

      final attempt = await wirelessRepository.connectToNetwork(event.name);
      if (attempt == null) {
        throw StateError('"${event.name}" is no longer available');
      }
      _attempt = attempt;
      // The attempt may already have finished while it was being started.
      add(const LoadWireless(requestScan: false));
    } catch (e, stackTrace) {
      _endAttempt();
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
      AppLogger.e('Failed to connect: $e', stack: stackTrace);
    }
  }

  /// Adds a new network profile to NetworkManager connection settings.
  Future<void> _onAddNetwork(
    AddNetworkEvent event,
    Emitter<WirelessState> emit,
  ) async {
    try {
      _startAttempt();
      emit(state.copyWith(connectingNetworkName: event.name, error: null));

      _attempt = await wirelessRepository.addNetwork(
        event.name,
        event.security,
        password: event.password,
      );
      // Reloads the lists too, now that the profile is saved.
      add(const LoadWireless(requestScan: false));
    } catch (e, stackTrace) {
      _endAttempt();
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

  /// Runs [save] for [network], then reads the network lists again. A failure
  /// is logged with [description] and shown.
  Future<void> _saveSettings(
    Emitter<WirelessState> emit,
    WifiNetwork network,
    String description,
    Future<void> Function() save,
  ) async {
    // Clears an earlier failure, so the same failure again is shown again.
    if (state.error != null) emit(state.copyWith(error: null));
    try {
      await save();
      final lists = await _readNetworkLists();

      emit(
        state.copyWith(
          savedNetworks: lists.saved,
          myNetworks: lists.mine,
          availableNetworks: lists.available,
        ),
      );
    } catch (e, stackTrace) {
      AppLogger.e('Failed to update $description: $e', stack: stackTrace);
      emit(
        state.copyWith(
          error: WirelessFailure(
            type: WirelessErrorType.saveSettingsFailed,
            message: e.toString(),
            data: {'networkName': network.name},
          ),
        ),
      );
    }
  }

  /// Updates connection parameters (e.g. autoconnect / low data mode).
  Future<void> _onUpdateNetworkSettings(
    UpdateNetworkSettingsEvent event,
    Emitter<WirelessState> emit,
  ) => _saveSettings(
    emit,
    event.network,
    'network settings',
    () => wirelessRepository.updateNetwork(event.network),
  );

  /// Updates connection static/dynamic IP Address settings.
  Future<void> _onUpdateIPSettings(
    UpdateIPSettingsEvent event,
    Emitter<WirelessState> emit,
  ) => _saveSettings(
    emit,
    event.network,
    'IP settings',
    () => wirelessRepository.updateIPSettings(
      event.network,
      event.ipConfigType,
      event.ipAddress,
      event.subnetMask,
      event.router,
    ),
  );

  /// Updates connection static/dynamic IPv6 Address settings.
  Future<void> _onUpdateIPv6Settings(
    UpdateIPv6SettingsEvent event,
    Emitter<WirelessState> emit,
  ) => _saveSettings(
    emit,
    event.network,
    'IPv6 settings',
    () => wirelessRepository.updateIPv6Settings(
      event.network,
      event.ipv6ConfigType,
      event.ipv6Address,
      event.ipv6Prefix,
      event.ipv6Gateway,
    ),
  );

  /// Updates connection DNS configuration.
  Future<void> _onUpdateDNSSettings(
    UpdateDNSSettingsEvent event,
    Emitter<WirelessState> emit,
  ) => _saveSettings(
    emit,
    event.network,
    'DNS settings',
    () => wirelessRepository.updateDNSSettings(
      event.network,
      event.dnsConfigType,
      event.dnsServers,
      event.dnsSearchDomains,
    ),
  );

  /// Deletes a saved network profile from NetworkManager connection settings.
  Future<void> _onForgetNetwork(
    ForgetNetworkEvent event,
    Emitter<WirelessState> emit,
  ) async {
    // Clears an earlier failure, so the same failure again is shown again.
    if (state.error != null) emit(state.copyWith(error: null));
    try {
      await wirelessRepository.forgetNetwork(event.network);
      final lists = await _readNetworkLists();

      emit(
        state.copyWith(
          savedNetworks: lists.saved,
          myNetworks: lists.mine,
          availableNetworks: lists.available,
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
      emit(
        state.copyWith(
          error: WirelessFailure(
            type: WirelessErrorType.forgetNetworkFailed,
            message: e.toString(),
            data: {'networkName': event.network.name},
          ),
        ),
      );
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
      add(const ScanNetworks());
    });
  }

  /// Stops periodic Wi-Fi scanning.
  void _stopPeriodicScan() {
    _scanTimer?.cancel();
    _scanTimer = null;
  }

  /// Reads the stored password of a network when its details page is
  /// requested, so the page has it from its first frame.
  Future<void> _onLoadSavedPassword(
    LoadSavedPassword event,
    Emitter<WirelessState> emit,
  ) async {
    final password = await wirelessRepository.getSavedPassword(
      event.networkName,
    );
    emit(
      state.copyWith(
        savedPassword: (networkName: event.networkName, password: password),
      ),
    );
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

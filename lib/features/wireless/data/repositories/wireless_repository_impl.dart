import 'dart:async';
import 'dart:convert';
import 'package:collection/collection.dart';
import 'package:dbus/dbus.dart';
import 'package:mechanix_settings/core/utils/app_logger.dart';
import 'package:mechanix_settings/features/wireless/data/models/enums.dart';
import 'package:mechanix_settings/features/wireless/data/models/wifi_adapter.dart';
import 'package:mechanix_settings/features/wireless/data/models/wifi_network.dart';
import 'package:mechanix_settings/features/wireless/data/utils/network_connection_builder.dart';
import 'package:mechanix_settings/features/wireless/data/utils/network_manager_utils.dart';
import 'package:mechanix_settings/features/wireless/data/utils/wifi_parser.dart';
import 'package:nm/nm.dart';

import 'wireless_repository.dart';

class WirelessRepositoryImpl implements WirelessRepository {
  bool _connected = false;
  late NetworkManagerClient _client;

  /// Creates a wireless repository instance.
  ///
  /// The optional [NetworkManagerClient] is primarily used for unit tests
  /// to inject a mock client instead of establishing a real NetworkManager
  /// connection.
  WirelessRepositoryImpl({NetworkManagerClient? client}) {
    if (client != null) {
      _client = client;
      _connected = true;
    }
  }

  @override
  Future<void> requestScan() async {
    final wireless = getWifiDevice()?.wireless;

    if (wireless == null) {
      return;
    }

    await wireless.requestScan();
  }

  @override
  Future<void> init() async {
    if (_connected) return;
    try {
      _client = NetworkManagerClient();
      await _client.connect();
      _connected = true;
      AppLogger.i(
        'NetworkManagerClient connected. Wireless enabled: ${_client.wirelessEnabled}',
      );
    } catch (e) {
      AppLogger.e('Failed to connect to NetworkManagerClient: $e');
    }
  }

  @override
  bool isWirelessEnabled() {
    if (_connected) {
      return _client.wirelessEnabled;
    }
    return false;
  }

  @override
  Future<void> setWifiEnabled(bool enable) async {
    if (!_connected) throw StateError('Not connected to NetworkManager');
    await _client.setWirelessEnabled(enable);
  }

  /// The adapter in use, see [getWifiDevice].
  NetworkManagerDevice? _device;

  /// Whether the user chose [_device], which keeps its place over added ones.
  bool _deviceChosen = false;

  /// The adapters present at the last [getWifiDevice], to notice added ones.
  List<NetworkManagerDevice> _knownDevices = const [];

  static const _idleStates = {
    NetworkManagerDeviceState.unknown,
    NetworkManagerDeviceState.unmanaged,
    NetworkManagerDeviceState.unavailable,
    NetworkManagerDeviceState.disconnected,
    NetworkManagerDeviceState.failed,
  };

  Iterable<NetworkManagerDevice> get _allWifiDevices => _client.devices.where(
    (d) => d.deviceType == NetworkManagerDeviceType.wifi,
  );

  /// The adapters to choose from. NetworkManager cannot connect through an
  /// unmanaged one, such as the hotspot interface of the built-in adapter.
  List<NetworkManagerDevice> get _wifiDevices =>
      _allWifiDevices.where((d) => d.managed).toList();

  /// The Wi-Fi adapter in use: at first the connected one, otherwise the
  /// first. It stays in use until it is removed, the user chooses another, or
  /// one is added while it is idle and was not chosen.
  @override
  NetworkManagerDevice? getWifiDevice() {
    if (!_connected) return null;
    final devices = _wifiDevices;
    final current = devices.firstWhereOrNull((d) => d == _device);
    final added = devices.firstWhereOrNull((d) => !_knownDevices.contains(d));
    _knownDevices = devices;

    if (current == null) {
      _deviceChosen = false;
      _device =
          devices.firstWhereOrNull(
            (d) => d.state == NetworkManagerDeviceState.activated,
          ) ??
          devices.firstOrNull;
    } else if (added != null &&
        !_deviceChosen &&
        _idleStates.contains(current.state)) {
      _device = added;
    }
    return _device;
  }

  @override
  List<WifiAdapter> getAdapters() {
    final inUse = getWifiDevice();
    if (inUse == null) return [];
    return [
      for (final device in _wifiDevices)
        WifiAdapter(
          interface: device.interface,
          address: device.wireless?.permHwAddress ?? '',
          isInUse: device == inUse,
        ),
    ];
  }

  @override
  void useAdapter(String interface) {
    if (!_connected) throw StateError('Not connected to NetworkManager');
    final device = _wifiDevices.firstWhereOrNull(
      (d) => d.interface == interface,
    );
    if (device == null) throw Exception('Wi-Fi adapter not found: $interface');
    _device = device;
    _deviceChosen = true;
  }

  @override
  Stream<List<String>> getAdapterEventsStream() {
    if (!_connected) return const Stream.empty();
    return Stream.multi((controller) {
      final subscriptions = [
        for (final device in _allWifiDevices)
          device.propertiesChanged.listen(controller.add),
      ];
      controller.onCancel = () {
        for (final subscription in subscriptions) {
          subscription.cancel();
        }
      };
    });
  }

  /// Gets all saved Wi-Fi connections from NetworkManager settings,
  /// maps them to [WifiNetwork], and sorts them (connected first, then signal strength).
  @override
  Future<List<WifiNetwork>> getSavedNetworks() async {
    if (!_connected) return [];

    try {
      final connections = _client.settings.connections;
      final wifiDevice = getWifiDevice();

      final Map<String, WifiNetwork> networks = {};

      for (final connection in connections) {
        try {
          // Ignore temporary/unsaved connections created during activation.
          if (connection.unsaved) {
            continue;
          }

          final settings = await connection.getSettings();

          final wireless = settings['802-11-wireless'];
          if (wireless == null) {
            continue;
          }

          final ssidValue = wireless['ssid'];
          if (ssidValue is! DBusArray) {
            continue;
          }
          final ssidBytes = ssidValue.children
              .whereType<DBusByte>()
              .map((e) => e.value)
              .toList();
          final ssid = utf8.decode(ssidBytes, allowMalformed: true);

          if (ssid.isEmpty) {
            continue;
          }

          final network = await _mapToWifiNetwork(
            name: ssid,
            connection: connection,
            connectionSettings: settings,
          );

          // A network saved twice shows the profile the device is on, which
          // is the one edits change. Every copy counts as connected (that
          // goes by SSID), so this asks for the device's active profile.
          if (!networks.containsKey(ssid) ||
              (wifiDevice != null && _isActiveOn(wifiDevice, connection))) {
            networks[ssid] = network;
          }
        } catch (e) {
          AppLogger.e("Error reading connection: $e");
        }
      }

      final saved = networks.values.toList();

      saved.sort((a, b) {
        if (a.isConnected && !b.isConnected) return -1;
        if (!a.isConnected && b.isConnected) return 1;

        final aInRange = a.signalLevel > 0;
        final bInRange = b.signalLevel > 0;

        if (aInRange && !bInRange) return -1;
        if (!aInRange && bInRange) return 1;

        return a.name.compareTo(b.name);
      });

      return saved;
    } catch (e, stack) {
      AppLogger.e('Error in getSavedNetworks: $e', stack: stack);
      return [];
    }
  }

  /// Scans for Wi-Fi access points in range and filters out those already saved.
  @override
  Future<List<WifiNetwork>> getAvailableNetworks({
    bool requestScan = true,
    required List<WifiNetwork> savedNetworks,
  }) async {
    if (!_connected) return [];
    try {
      final wifiDevice = getWifiDevice();
      if (wifiDevice == null ||
          wifiDevice.state == NetworkManagerDeviceState.unavailable) {
        return [];
      }

      // Avoid initiating scans during active state transitions to prevent connection failures.
      if (requestScan &&
          wifiDevice.wireless != null &&
          !const {
            NetworkManagerDeviceState.deactivating,
            NetworkManagerDeviceState.prepare,
            NetworkManagerDeviceState.config,
            NetworkManagerDeviceState.needAuth,
            NetworkManagerDeviceState.ipConfig,
            NetworkManagerDeviceState.ipCheck,
            NetworkManagerDeviceState.secondaries,
          }.contains(wifiDevice.state)) {
        try {
          await wifiDevice.wireless!.requestScan();
        } catch (e, stack) {
          AppLogger.e('Failed to request Wi-Fi scan.', error: e, stack: stack);
        }
      }
      final scannedAps = wifiDevice.wireless?.accessPoints ?? [];
      final List<WifiNetwork> available = [];

      final savedSsids = savedNetworks.map((n) => n.name).toSet();

      final seenSsids = <String>{};
      for (var ap in scannedAps) {
        final ssid = utf8.decode(ap.ssid, allowMalformed: true);
        if (ssid.isNotEmpty &&
            !savedSsids.contains(ssid) &&
            !seenSsids.contains(ssid)) {
          seenSsids.add(ssid);
          final mapped = await _mapToWifiNetwork(name: ssid);
          available.add(mapped);
        }
      }
      return available;
    } catch (e) {
      AppLogger.e('Error in getAvailableNetworks: $e');
      return [];
    }
  }

  /// Connects to a wireless network.
  ///
  /// No password is sent: when one is needed (a new network, no stored
  /// secret, a wrong one, or changed security), NetworkManager asks the
  /// secret agent, which shows the password dialog.
  ///
  /// Returns the attempt's active connection, for
  /// [connectionAttemptState], or `null` when nothing was started.
  @override
  Future<NetworkManagerActiveConnection?> connectToNetwork(String name) async {
    if (!_connected) return null;
    final wifiDevice = getWifiDevice();
    if (wifiDevice == null ||
        wifiDevice.state == NetworkManagerDeviceState.unavailable) {
      throw Exception('No WiFi device found');
    }

    final scannedAps = wifiDevice.wireless?.accessPoints ?? [];
    final ap = scannedAps.firstWhereOrNull(
      (a) => utf8.decode(a.ssid, allowMalformed: true) == name,
    );

    // Search for an existing saved NetworkManager connection settings profile.
    final existingConnection = await _findExistingConnection(
      accessPoint: ap,
      ssid: name,
      device: wifiDevice,
    );

    if (existingConnection != null) {
      // Out of range (or hidden): trust the saved profile's security.
      if (ap != null) {
        final settings = await existingConnection.getSettings();

        final savedKeyMgmt =
            (settings['802-11-wireless-security']?['key-mgmt'] ??
                    settings['wireless-security']?['key-mgmt'])
                ?.toNative()
                ?.toString();
        // `null` = we cannot tell the access point's security: keep the profile.
        final supported = NetworkManagerUtils.keyMgmtsOfAccessPoint(ap);
        final fits =
            supported == null ||
            (savedKeyMgmt == null
                ? supported.isEmpty
                : supported.contains(savedKeyMgmt));
        // What to switch to: open, or one we can set up, WPA3 first.
        // Enterprise and OWE need more than a key-mgmt, so those are left
        // for NetworkManager to fail on rather than rewritten wrongly.
        final currentKeyMgmt = supported == null || supported.isEmpty
            ? null
            : const [
                'sae',
                'wpa-psk',
                'none',
              ].firstWhereOrNull(supported.contains);

        if (!fits && (supported.isEmpty || currentKeyMgmt != null)) {
          // The saved security cannot work with the access point any more.
          // Update the profile in place so IP/DNS customisations and the
          // autoconnect choice are kept. The secret is left out, so
          // NetworkManager asks the secret agent for the new one.
          AppLogger.i(
            'Updating security of "$name" ($savedKeyMgmt → $currentKeyMgmt).',
          );
          await existingConnection.update(
            _withSecurity(settings, currentKeyMgmt),
          );
        }
      }

      return _client.activateConnection(
        connection: existingConnection,
        device: wifiDevice,
      );
    }

    if (ap == null) return null;

    // NetworkManager fills in the security from the access point and asks
    // the secret agent for the password.
    return _addAndActivate(device: wifiDevice, accessPoint: ap);
  }

  /// Adds and activates a new profile, returning its active connection.
  ///
  /// The nm package only starts waiting for the active connection after
  /// NetworkManager replies. If it was announced before that, the package
  /// never completes, so this listens from before the call.
  Future<NetworkManagerActiveConnection> _addAndActivate({
    required NetworkManagerDevice device,
    NetworkManagerAccessPoint? accessPoint,
    Map<String, Map<String, DBusValue>> connection = const {},
  }) {
    final added = _client.activeConnectionAdded.firstWhere(
      // Another adapter may be joining a network of its own.
      (c) =>
          c.type == '802-11-wireless' &&
          (c.devices.isEmpty || c.devices.contains(device)),
    );
    return Future.any([
      added,
      _client.addAndActivateConnection(
        device: device,
        accessPoint: accessPoint,
        connection: connection,
      ),
    ]);
  }

  @override
  ConnectionAttemptState connectionAttemptState(
    NetworkManagerActiveConnection attempt,
  ) {
    // The attempt's last state is kept after NetworkManager removes it.
    final state = attempt.state;
    if (state == NetworkManagerActiveConnectionState.activated) {
      return ConnectionAttemptState.connected;
    }
    final stillActive = _client.activeConnections.any(
      (c) => c.uuid == attempt.uuid,
    );
    if (state == NetworkManagerActiveConnectionState.deactivated ||
        !stillActive) {
      return ConnectionAttemptState.failed;
    }
    return ConnectionAttemptState.inProgress;
  }

  /// `802-11-wireless-security` settings for [keyMgmt], without a secret.
  /// Flags 0 = NetworkManager stores the secret the agent returns.
  static Map<String, DBusValue> _securitySettings(String keyMgmt) {
    if (keyMgmt == 'none') {
      // WEP: the key goes in wep-key0, not psk.
      return {
        'key-mgmt': const DBusString('none'),
        'wep-key-flags': const DBusUint32(0),
      };
    }
    return {'key-mgmt': DBusString(keyMgmt), 'psk-flags': const DBusUint32(0)};
  }

  /// Copy of [settings] with its security replaced for [keyMgmt]
  /// (`null` = open network).
  static Map<String, Map<String, DBusValue>> _withSecurity(
    Map<String, Map<String, DBusValue>> settings,
    String? keyMgmt,
  ) {
    final updated = Map<String, Map<String, DBusValue>>.from(settings)
      ..remove('802-11-wireless-security')
      ..remove('wireless-security');

    final wireless = Map<String, DBusValue>.from(
      settings['802-11-wireless'] ?? {},
    )..remove('security');

    if (keyMgmt != null) {
      updated['802-11-wireless-security'] = _securitySettings(keyMgmt);
    }
    updated['802-11-wireless'] = wireless;
    return updated;
  }

  /// Creates and immediately activates a hidden Wi-Fi network profile.
  ///
  /// If a saved profile with the same SSID already exists, it is reused instead
  /// of creating a duplicate connection: it is marked hidden, with [security]
  /// and [password] saved to it when a password was entered.
  ///
  /// Returns the attempt's active connection, for [connectionAttemptState].
  @override
  Future<NetworkManagerActiveConnection> addNetwork(
    String name,
    WirelessSecurity security, {
    String? password,
  }) async {
    final wifiDevice = getWifiDevice();

    if (wifiDevice == null) {
      throw Exception('No Wi-Fi device found');
    }

    // Reuse an existing connection profile for this hidden network if one
    // already exists. This avoids creating duplicate saved connections.
    final existingConnection = await _findExistingConnection(
      ssid: name,
      device: wifiDevice,
    );
    if (existingConnection != null) {
      AppLogger.i(
        'Hidden network profile for $name already exists. Activating it.',
      );

      final settings = await existingConnection.getSettings();
      final hasPassword = password != null && password.isNotEmpty;
      final isHidden =
          settings['802-11-wireless']?['hidden'] == const DBusBoolean(true);

      if (hasPassword || !isHidden) {
        // Use the password just entered: the saved one may be wrong. The rest
        // of the profile (IP, DNS, autoconnect) is kept.
        final updated = hasPassword
            ? _withSecurity(settings, null)
            : Map<String, Map<String, DBusValue>>.from(settings);
        // A profile saved while the network was visible is not marked hidden,
        // and NetworkManager only looks for hidden networks by name.
        updated['802-11-wireless'] = {
          ...?updated['802-11-wireless'],
          'hidden': const DBusBoolean(true),
        };
        if (hasPassword) {
          NetworkConnectionBuilder.applySecuritySettings(
            connection: updated,
            security: security,
            password: password,
          );
        }
        await existingConnection.update(updated);
      }

      return _client.activateConnection(
        connection: existingConnection,
        device: wifiDevice,
      );
    }

    AppLogger.i(
      'Creating hidden network profile for $name with security $security',
    );

    // Base NetworkManager connection settings.
    //
    // Security-specific configuration (WEP/WPA/WPA3) is applied
    // separately by NetworkConnectionBuilder.
    final connection = <String, Map<String, DBusValue>>{
      'connection': {
        'id': DBusString(name),
        'type': const DBusString('802-11-wireless'),
        'autoconnect': const DBusBoolean(true),
      },
      '802-11-wireless': {
        'ssid': DBusArray(
          DBusSignature.byte,
          utf8.encode(name).map(DBusByte.new).toList(),
        ),
        'mode': const DBusString('infrastructure'),
        'hidden': const DBusBoolean(true),
      },
      'ipv4': {'method': const DBusString('auto')},
      'ipv6': {'method': const DBusString('auto')},
    };

    // Apply security configuration.
    NetworkConnectionBuilder.applySecuritySettings(
      connection: connection,
      security: security,
      password: password,
    );

    // Save the connection profile and immediately activate it.
    return _addAndActivate(device: wifiDevice, connection: connection);
  }

  /// Updates autoconnect and Low Data Mode for every saved profile of the
  /// network: one left on autoconnect would still join it.
  @override
  Future<void> updateNetwork(WifiNetwork updatedNetwork) async {
    if (!_connected) return;

    try {
      final connections = _savedProfilesActiveFirst();
      var found = false;

      for (final cn in connections) {
        if (cn.unsaved) continue;

        final settings = await cn.getSettings();

        if (_ssidOf(settings) != updatedNetwork.name) continue;
        found = true;

        final updatedSettings = Map<String, Map<String, DBusValue>>.from(
          settings,
        );

        final connMap = Map<String, DBusValue>.from(
          settings['connection'] ?? {},
        );

        // Auto Join
        connMap['autoconnect'] = DBusBoolean(updatedNetwork.autoJoin);

        // Low Data Mode (Metered), only when it changed: when never set,
        // NetworkManager detects metered networks (e.g. phone hotspots).
        if (updatedNetwork.lowDataMode !=
            WifiParser.parseLowDataMode(settings)) {
          connMap['metered'] = DBusInt32(updatedNetwork.lowDataMode ? 1 : 2);
        }

        updatedSettings['connection'] = connMap;

        await cn.update(updatedSettings);
      }
      if (!found) {
        throw StateError('No saved profile for "${updatedNetwork.name}"');
      }
    } catch (e, stackTrace) {
      AppLogger.e('Failed to update network settings: $e\n$stackTrace');
      rethrow;
    }
  }

  /// Updates IP settings (Static vs Dynamic/Automatic) for a saved profile.
  @override
  Future<void> updateIPSettings(
    WifiNetwork network,
    IPv4ConfigType ipConfigType,
    String ipAddress,
    String subnetMask,
    String router,
  ) async {
    if (!_connected) return;

    try {
      final wifiDevice = getWifiDevice();
      if (wifiDevice == null) return;

      final connections = _savedProfilesActiveFirst();

      for (final cn in connections) {
        if (cn.unsaved) continue;

        final settings = await cn.getSettings();

        if (_ssidOf(settings) != network.name) {
          continue;
        }

        final updatedSettings = Map<String, Map<String, DBusValue>>.from(
          settings,
        );

        final ipv4 = Map<String, DBusValue>.from(settings["ipv4"] ?? {});

        if (ipConfigType == IPv4ConfigType.manual) {
          ipv4["method"] = const DBusString("manual");

          final prefix = NetworkManagerUtils.subnetMaskToPrefix(subnetMask);
          if (prefix == null) {
            throw ArgumentError('Invalid subnet mask: $subnetMask');
          }

          ipv4["address-data"] = DBusArray(DBusSignature("a{sv}"), [
            DBusDict.stringVariant({
              "address": DBusString(ipAddress),
              "prefix": DBusUint32(prefix),
            }),
          ]);

          ipv4["gateway"] = DBusString(router);

          ipv4.remove("addresses");
        } else {
          ipv4["method"] = const DBusString("auto");
          ipv4.remove("address-data");
          ipv4.remove("gateway");
          ipv4.remove("addresses");
        }

        updatedSettings["ipv4"] = ipv4;

        final oldIpv4Settings = settings["ipv4"] ?? {};

        if (!_hasIpSettingsChanged(oldIpv4Settings, ipv4)) {
          AppLogger.i("IP settings did not change. Skipping update.");
          return;
        }

        await cn.update(updatedSettings);

        // Reconnect to apply the change only if this is the current network:
        // editing another saved network must not switch to it. Connecting
        // to the network the device is on restarts it.
        if (_isActiveOn(wifiDevice, cn)) {
          await _client.activateConnection(connection: cn, device: wifiDevice);
        }

        return;
      }
      throw StateError('No saved profile for "${network.name}"');
    } catch (e) {
      AppLogger.e("Failed to update IP settings: $e");
      rethrow;
    }
  }

  @override
  Future<void> updateIPv6Settings(
    WifiNetwork network,
    IPv6ConfigType ipv6ConfigType,
    String ipv6Address,
    int ipv6Prefix,
    String ipv6Gateway,
  ) async {
    if (!_connected) return;

    try {
      final wifiDevice = getWifiDevice();
      if (wifiDevice == null) return;

      final connections = _savedProfilesActiveFirst();

      for (final cn in connections) {
        if (cn.unsaved) continue;

        final settings = await cn.getSettings();

        if (_ssidOf(settings) != network.name) {
          continue;
        }

        final updatedSettings = Map<String, Map<String, DBusValue>>.from(
          settings,
        );

        final ipv6 = Map<String, DBusValue>.from(settings["ipv6"] ?? {});

        if (ipv6ConfigType == IPv6ConfigType.manual) {
          ipv6["method"] = const DBusString("manual");

          ipv6["address-data"] = DBusArray(DBusSignature("a{sv}"), [
            DBusDict.stringVariant({
              "address": DBusString(ipv6Address),
              "prefix": DBusUint32(ipv6Prefix),
            }),
          ]);

          if (ipv6Gateway.isNotEmpty) {
            ipv6["gateway"] = DBusString(ipv6Gateway);
          } else {
            ipv6.remove("gateway");
          }

          ipv6.remove("addresses");
        } else {
          ipv6["method"] = const DBusString("auto");
          ipv6.remove("address-data");
          ipv6.remove("gateway");
          ipv6.remove("addresses");
        }

        updatedSettings["ipv6"] = ipv6;

        if (!_hasIpSettingsChanged(settings["ipv6"] ?? {}, ipv6)) {
          AppLogger.i("IPv6 settings did not change. Skipping update.");
          return;
        }

        await cn.update(updatedSettings);

        // Reconnect to apply the change only if this is the current network:
        // editing another saved network must not switch to it. Connecting
        // to the network the device is on restarts it.
        if (_isActiveOn(wifiDevice, cn)) {
          await _client.activateConnection(connection: cn, device: wifiDevice);
        }

        return;
      }
      throw StateError('No saved profile for "${network.name}"');
    } catch (e) {
      AppLogger.e("Failed to update IPv6 settings: $e");
      rethrow;
    }
  }

  /// Updates the DNS servers and search domains of a saved profile: IPv4
  /// servers and the domains in its IPv4 settings, IPv6 servers in its IPv6
  /// settings.
  @override
  Future<void> updateDNSSettings(
    WifiNetwork network,
    DNSConfigType dnsConfigType,
    List<String> dnsServers,
    List<String> dnsSearchDomains,
  ) async {
    if (!_connected) return;

    try {
      final connections = _savedProfilesActiveFirst();

      for (final cn in connections) {
        if (cn.unsaved) continue;

        final settings = await cn.getSettings();

        if (_ssidOf(settings) != network.name) continue;

        final updatedSettings = Map<String, Map<String, DBusValue>>.from(
          settings,
        );

        final ipv4Map = Map<String, DBusValue>.from(settings['ipv4'] ?? {});

        if (dnsConfigType == DNSConfigType.manual) {
          ipv4Map['ignore-auto-dns'] = const DBusBoolean(true);
          final dnsList = dnsServers
              .where((s) => s.contains('.')) // Only IPv4 addresses
              .map((s) => DBusUint32(NetworkManagerUtils.ipv4ToUint32(s)))
              .toList();
          ipv4Map['dns'] = DBusArray(DBusSignature('u'), dnsList);

          final searchList = dnsSearchDomains
              .map((s) => DBusString(s))
              .toList();
          ipv4Map['dns-search'] = DBusArray(DBusSignature('s'), searchList);
        } else {
          // NetworkManager 1.42+ also returns the servers as dns-data, and
          // uses that when dns is missing.
          ipv4Map.remove('dns');
          ipv4Map.remove('dns-data');
          ipv4Map.remove('dns-search');
          ipv4Map['ignore-auto-dns'] = const DBusBoolean(false);
          ipv4Map.remove('dns-options');
        }

        updatedSettings['ipv4'] = ipv4Map;

        // IPv6 servers are kept in the IPv6 settings.
        final ipv6Servers = dnsConfigType == DNSConfigType.manual
            ? dnsServers.where((s) => s.contains(':')).toList()
            : const <String>[];
        final oldIpv6 = settings['ipv6'];
        final ipv6Map = Map<String, DBusValue>.from(oldIpv6 ?? {});
        // Manual with only IPv4 servers too: otherwise the router's IPv6
        // servers would still be used.
        ipv6Map['ignore-auto-dns'] = DBusBoolean(
          dnsConfigType == DNSConfigType.manual,
        );
        if (ipv6Servers.isNotEmpty) {
          ipv6Map['dns'] = DBusArray(
            DBusSignature('ay'),
            ipv6Servers
                .map((s) => DBusArray.byte(NetworkManagerUtils.ipv6ToBytes(s)))
                .toList(),
          );
        } else {
          ipv6Map.remove('dns');
          ipv6Map.remove('dns-data');
        }
        if (oldIpv6 != null || ipv6Servers.isNotEmpty) {
          updatedSettings['ipv6'] = ipv6Map;
        }

        final oldIpv4 = settings["ipv4"] ?? {};

        if (!_hasDnsSettingsChanged(oldIpv4, ipv4Map, dnsConfigType) &&
            !_hasDnsSettingsChanged(
              oldIpv6 ?? {},
              updatedSettings['ipv6'] ?? {},
              dnsConfigType,
            )) {
          AppLogger.i("DNS settings did not change. Skipping update.");
          return;
        }

        await cn.update(updatedSettings);

        final wifiDevice = getWifiDevice();

        // Reconnect to apply the change only if this is the current network:
        // editing another saved network must not switch to it. Connecting
        // to the network the device is on restarts it.
        if (wifiDevice != null && _isActiveOn(wifiDevice, cn)) {
          await _client.activateConnection(connection: cn, device: wifiDevice);
        }

        return;
      }
      throw StateError('No saved profile for "${network.name}"');
    } catch (e) {
      AppLogger.e('Failed to update DNS settings: $e');
      rethrow;
    }
  }

  /// The stored password of the saved network named [name], read only when
  /// asked for. `null` when there is none, or NetworkManager does not give it.
  @override
  Future<String?> getSavedPassword(String name) async {
    if (!_connected) return null;
    try {
      final connection = await _findExistingConnection(ssid: name);
      if (connection == null) return null;
      final secrets = await connection.getSecrets('802-11-wireless-security');
      final security = secrets['802-11-wireless-security'];
      final secret = (security?['psk'] ?? security?['wep-key0'])?.toNative();
      return secret is String && secret.isNotEmpty ? secret : null;
    } catch (e, stack) {
      AppLogger.e(
        'Failed to read password for "$name"',
        error: e,
        stack: stack,
      );
      return null;
    }
  }

  /// Deletes every saved profile of the network (Forget Network), so none is
  /// left behind to keep it under My Networks.
  @override
  Future<void> forgetNetwork(WifiNetwork network) async {
    if (!_connected) return;
    final connections = _client.settings.connections;
    for (var cn in connections) {
      if (!cn.unsaved) {
        var connectionSettings = await cn.getSettings();
        if (_ssidOf(connectionSettings) == network.name) {
          try {
            await cn.delete();
          } catch (e) {
            AppLogger.e('Failed to delete saved network: $e');
            rethrow;
          }
        }
      }
    }
  }

  /// The SSID of a saved profile's [settings]: what [WifiNetwork.name] holds.
  /// The profile's id is only a label and can differ (e.g. "Home 1").
  static String? _ssidOf(Map<String, Map<String, DBusValue>> settings) {
    final ssidValue = settings['802-11-wireless']?['ssid'];
    if (ssidValue is! DBusArray) return null;
    final ssidBytes = ssidValue.children
        .whereType<DBusByte>()
        .map((e) => e.value)
        .toList();
    return utf8.decode(ssidBytes, allowMalformed: true);
  }

  /// Maps NetworkManager D-Bus property data into [WifiNetwork] data class.
  Future<WifiNetwork> _mapToWifiNetwork({
    required String name,
    NetworkManagerSettingsConnection? connection,
    Map<String, Map<String, DBusValue>>? connectionSettings,
  }) async {
    final settings =
        connectionSettings ??
        (connection != null ? await connection.getSettings() : null);

    final connectionState = await _getConnectionState(name);

    final isConnected = connectionState.isConnected;
    final wifiDevice = connectionState.device;

    // The access point in use, otherwise the strongest one in range.
    final wireless = wifiDevice?.wireless;
    final ap =
        (isConnected ? wireless?.activeAccessPoint : null) ??
        maxBy(
          (wireless?.accessPoints ?? <NetworkManagerAccessPoint>[]).where(
            (a) => utf8.decode(a.ssid, allowMalformed: true) == name,
          ),
          (a) => a.strength,
        );

    final isSecured = await WifiParser.parseSecurity(
      name: name,
      ap: ap,
      connection: connection,
      settings: settings,
    );

    final security = WifiParser.parseSecurityType(
      name: name,
      ap: ap,
      connection: connection,
      settings: settings,
    );

    final signalLevel = WifiParser.parseSignalLevel(ap);

    final ipSettings = WifiParser.parseIPv4Settings(settings);

    var ipAddress = ipSettings.ipAddress;
    var subnetMask = ipSettings.subnetMask;
    var router = ipSettings.router;
    var ipConfigType = ipSettings.ipConfigType;

    var dnsConfigType = ipSettings.dnsConfigType;
    var dnsServers = ipSettings.dnsServers;
    var dnsSearchDomains = ipSettings.dnsSearchDomains;

    if (isConnected && wifiDevice != null) {
      final ip4Config = wifiDevice.ip4Config;

      if (ipConfigType == IPv4ConfigType.automatic &&
          ip4Config != null &&
          ip4Config.addressData.isNotEmpty) {
        final addr = ip4Config.addressData.first;

        ipAddress = addr["address"] ?? ipAddress;

        final prefix = addr["prefix"] as int?;
        if (prefix != null) {
          subnetMask = NetworkManagerUtils.prefixToSubnetMask(prefix);
        }

        if (ip4Config.gateway.isNotEmpty) {
          router = ip4Config.gateway;
        }
      }
    }

    final ipv6Settings = WifiParser.parseIPv6Settings(settings);

    var ipv6Address = ipv6Settings.ipv6Address;
    var ipv6Prefix = ipv6Settings.ipv6Prefix;
    var ipv6Gateway = ipv6Settings.ipv6Gateway;
    var ipv6ConfigType = ipv6Settings.ipv6ConfigType;

    if (isConnected && wifiDevice != null) {
      final ip6Config = wifiDevice.ip6Config;

      if (ipv6ConfigType == IPv6ConfigType.automatic &&
          ip6Config != null &&
          ip6Config.addressData.isNotEmpty) {
        final addr = ip6Config.addressData.first;

        ipv6Address = addr["address"] ?? ipv6Address;

        final prefix = addr["prefix"] as int?;
        if (prefix != null) {
          ipv6Prefix = prefix;
        }

        if (ip6Config.gateway.isNotEmpty) {
          ipv6Gateway = ip6Config.gateway;
        }
      }
    }

    var activeDnsServers = const <String>[];
    var routerAddresses = const <String>[];
    if (isConnected && wifiDevice != null) {
      activeDnsServers = _activeDnsServers(wifiDevice);
      routerAddresses = _routerAddresses(wifiDevice).toList();
    }

    final autoJoin = WifiParser.parseAutoConnect(settings);
    final lowDataMode = WifiParser.parseLowDataMode(settings);

    final speedMbps = isConnected ? WifiParser.parseSpeedMbps(wifiDevice) : 0;

    return WifiNetwork(
      name: name,
      security: security,
      signalLevel: signalLevel,
      rawSignalStrength: ap?.strength ?? 0,
      speedMbps: speedMbps,
      frequency: ap?.frequency ?? 0,
      isSecured: isSecured,
      isConnected: isConnected,
      autoJoin: autoJoin,
      lowDataMode: lowDataMode,
      ipConfigType: ipConfigType,
      ipAddress: ipAddress,
      subnetMask: subnetMask,
      router: router,
      dnsConfigType: dnsConfigType,
      dnsServers: dnsServers,
      dnsSearchDomains: dnsSearchDomains,
      activeDnsServers: activeDnsServers,
      routerAddresses: routerAddresses,
      wirelessAddress: wifiDevice?.hwAddress ?? "",
      ipv6ConfigType: ipv6ConfigType,
      ipv6Address: ipv6Address,
      ipv6Prefix: ipv6Prefix,
      ipv6Gateway: ipv6Gateway,
    );
  }

  /// Collects all known router addresses from gateway, route, and DHCP configurations.
  Set<String> _routerAddresses(NetworkManagerDevice device) {
    final routers = <String>{};
    void add(Object? value) {
      for (final part in (value?.toString() ?? '').split(RegExp(r'[\s,]+'))) {
        final address = part.trim().toLowerCase();
        if (address.isNotEmpty && address != '0.0.0.0' && address != '::') {
          routers.add(address);
        }
      }
    }

    try {
      add(device.ip4Config?.gateway);
      add(device.ip6Config?.gateway);
      for (final route in [
        ...?device.ip4Config?.routeData,
        ...?device.ip6Config?.routeData,
      ]) {
        add(route['next-hop']);
      }
      add(device.dhcp4Config?.options['routers']);
    } catch (e) {
      AppLogger.e('Failed to read router addresses: $e');
    }
    return routers;
  }

  /// DNS servers the [device] is using right now,
  /// whether they were configured manually or received via DHCP/RA.
  List<String> _activeDnsServers(NetworkManagerDevice device) {
    final servers = <String>[];
    void add(Object? value) {
      final address = value?.toString().trim() ?? '';
      if (address.isNotEmpty && !servers.contains(address)) {
        servers.add(address);
      }
    }

    try {
      for (final config in [
        ...?device.ip4Config?.nameserverData,
        ...?device.ip6Config?.nameserverData,
      ]) {
        add(config['address']);
      }

      for (final entry in _client.dnsManager.configuration) {
        if (entry['interface'] != device.interface) continue;
        final nameservers = entry['nameservers'];
        if (nameservers is List) {
          nameservers.forEach(add);
        }
      }
    } catch (e) {
      AppLogger.e('Failed to read active DNS servers: $e');
    }
    return servers;
  }

  /// Saved profiles with the one the Wi-Fi device is on first, so an edit of
  /// a network saved twice changes the copy the list shows: the connected one.
  List<NetworkManagerSettingsConnection> _savedProfilesActiveFirst() {
    final connections = _client.settings.connections;
    final active = getWifiDevice()?.activeConnection?.connection;
    if (active != null && connections.remove(active)) {
      connections.insert(0, active);
    }
    return connections;
  }

  /// Whether [device] is on [connection] right now.
  bool _isActiveOn(
    NetworkManagerDevice device,
    NetworkManagerSettingsConnection connection,
  ) => device.activeConnection?.connection == connection;

  /// Whether a profile's [settings] allow it on [device]: a profile can be
  /// tied to one adapter by its interface or its permanent address.
  static bool _canUse(
    NetworkManagerDevice device,
    Map<String, Map<String, DBusValue>> settings,
  ) {
    final interface = settings['connection']?['interface-name'];
    if (interface is DBusString &&
        interface.value.isNotEmpty &&
        interface.value != device.interface) {
      return false;
    }

    final mac = settings['802-11-wireless']?['mac-address'];
    if (mac is! DBusArray || mac.children.isEmpty) return true;
    final address = mac.children
        .whereType<DBusByte>()
        .map((b) => b.value.toRadixString(16).padLeft(2, '0'))
        .join(':');
    return address == device.wireless?.permHwAddress.toLowerCase();
  }

  /// Searches for an existing NetworkManager connection settings profile with matching SSID,
  /// the connected one first. With [device], only one it can use.
  Future<NetworkManagerSettingsConnection?> _findExistingConnection({
    NetworkManagerAccessPoint? accessPoint,
    String? ssid,
    NetworkManagerDevice? device,
  }) async {
    final targetSsid = accessPoint != null
        ? utf8.decode(accessPoint.ssid, allowMalformed: true)
        : ssid;

    for (final connection in _savedProfilesActiveFirst()) {
      try {
        if (connection.unsaved) {
          continue;
        }
        final settings = await connection.getSettings();
        final wireless = settings['802-11-wireless'];
        if (wireless == null) continue;

        final ssidValue = wireless['ssid'];
        if (ssidValue is! DBusArray) continue;

        final ssidBytes = ssidValue.children
            .whereType<DBusByte>()
            .map((e) => e.value)
            .toList();
        final connectionSsid = utf8.decode(ssidBytes, allowMalformed: true);

        if (connectionSsid == targetSsid &&
            (device == null || _canUse(device, settings))) {
          return connection;
        }
      } catch (e) {
        // Keep looking: missing the saved profile would create a duplicate.
        AppLogger.e("Error reading connection: $e");
      }
    }

    return null;
  }

  @override
  Stream<List<String>> getWifiEventsStream() {
    if (!_connected) return const Stream.empty();
    return _client.propertiesChanged;
  }

  @override
  Stream<List<String>> getWirelessDeviceEventsStream() {
    final wifiDevice = getWifiDevice();
    if (wifiDevice == null || wifiDevice.wireless == null) {
      return const Stream.empty();
    }
    return wifiDevice.wireless!.propertiesChanged;
  }

  @override
  Stream<List<String>> getDeviceEventsStream() {
    final wifiDevice = getWifiDevice();
    if (wifiDevice == null) return const Stream.empty();
    return wifiDevice.propertiesChanged;
  }

  @override
  NetworkManagerDeviceState? getWifiDeviceState() {
    final device = getWifiDevice();
    return device?.state;
  }

  @override
  NetworkManagerDeviceStateReason? getWifiDeviceFailureReason() {
    final stateReason = getWifiDevice()?.stateReason;
    if (stateReason?.state != NetworkManagerDeviceState.failed) return null;
    return stateReason!.reason;
  }

  @override
  Future<List<WifiNetwork>> getMyNetworks({
    required List<WifiNetwork> savedNetworks,
  }) async {
    if (!_connected) return [];

    final saved = savedNetworks;
    final wifiDevice = getWifiDevice();

    if (wifiDevice == null) {
      return [];
    }

    final scannedAps = wifiDevice.wireless?.accessPoints ?? [];

    final visibleSsids = scannedAps
        .map((ap) => utf8.decode(ap.ssid, allowMalformed: true))
        .where((ssid) => ssid.isNotEmpty)
        .toSet();

    // Always include currently connected network
    final connected = saved.firstWhereOrNull((n) => n.isConnected);
    if (connected != null) {
      visibleSsids.add(connected.name);
    }

    final myNetworks = saved
        .where((network) => visibleSsids.contains(network.name))
        .toList();

    myNetworks.sort((a, b) {
      if (a.isConnected && !b.isConnected) return -1;
      if (!a.isConnected && b.isConnected) return 1;

      return b.signalLevel.compareTo(a.signalLevel);
    });

    return myNetworks;
  }

  /// Whether the device is on the network [name], by SSID: every saved copy
  /// of that network counts as connected. For which copy is in use (to show
  /// or edit its settings), use [_isActiveOn].
  Future<({bool isConnected, NetworkManagerDevice? device})>
  _getConnectionState(String name) async {
    try {
      final device = await getWifiDevice();

      if (device?.state != NetworkManagerDeviceState.activated) {
        return (isConnected: false, device: device);
      }

      final activeSsid = device?.wireless?.activeAccessPoint?.ssid ?? const [];
      if (activeSsid.isNotEmpty) {
        return (
          isConnected: utf8.decode(activeSsid, allowMalformed: true) == name,
          device: device,
        );
      }

      // The active access point is not known or hides its name: use the
      // active profile. Its id is only a label, so that is the last resort.
      final activeConnection = device?.activeConnection;
      final settings = await activeConnection?.connection?.getSettings();

      return (
        isConnected: settings != null
            ? _ssidOf(settings) == name
            : activeConnection?.id == name,
        device: device,
      );
    } catch (e, stack) {
      AppLogger.e(
        'Failed to determine connection state for "$name"',
        error: e,
        stack: stack,
      );

      return (isConnected: false, device: null);
    }
  }

  /// Returns true if both address-data entries contain
  /// identical address and prefix values.
  bool _hasMatchingAddressData(
    dynamic existingAddressData,
    dynamic updatedAddressData,
  ) {
    if (existingAddressData == null && updatedAddressData == null) {
      return true;
    }

    if (existingAddressData == null || updatedAddressData == null) {
      return false;
    }

    // D-Bus arrays come back as an Iterable, not a List.
    if (existingAddressData is! Iterable || updatedAddressData is! Iterable) {
      return false;
    }

    if (existingAddressData.length != updatedAddressData.length) {
      return false;
    }

    if (existingAddressData.isEmpty) {
      return true;
    }

    final existingAddress = existingAddressData.first;
    final updatedAddress = updatedAddressData.first;

    if (existingAddress is! Map || updatedAddress is! Map) {
      return false;
    }

    return existingAddress["address"] == updatedAddress["address"] &&
        existingAddress["prefix"] == updatedAddress["prefix"];
  }

  /// Returns true if the IPv4 or IPv6 configuration has changed.
  bool _hasIpSettingsChanged(
    Map<String, DBusValue> existingIpv4,
    Map<String, DBusValue> updatedIpv4,
  ) {
    final existingMethod = existingIpv4["method"]?.toNative();
    final updatedMethod = updatedIpv4["method"]?.toNative();

    if (existingMethod != updatedMethod) {
      return true;
    }

    if (updatedMethod == "manual") {
      if (existingIpv4["gateway"]?.toNative() !=
          updatedIpv4["gateway"]?.toNative()) {
        return true;
      }

      if (!_hasMatchingAddressData(
        existingIpv4["address-data"]?.toNative(),
        updatedIpv4["address-data"]?.toNative(),
      )) {
        return true;
      }
    }

    // "addresses" is not compared: NetworkManager always returns it (empty
    // when automatic) and fills it in again from "address-data".
    return false;
  }

  /// Returns true if DNS server or search domain lists differ.
  ///
  /// A missing list is an empty one: NetworkManager leaves empty values out.
  /// D-Bus arrays come back as an Iterable, not a List.
  bool _hasListChanged(dynamic existingList, dynamic updatedList) {
    if (existingList is! Iterable? || updatedList is! Iterable?) {
      return true;
    }

    // Deep: an IPv6 server is itself a list of bytes.
    return !const DeepCollectionEquality().equals(
      existingList?.toList() ?? const [],
      updatedList?.toList() ?? const [],
    );
  }

  /// Returns true if DNS configuration has changed.
  bool _hasDnsSettingsChanged(
    Map<String, DBusValue> existingIpv4,
    Map<String, DBusValue> updatedIpv4,
    DNSConfigType dnsConfigType,
  ) {
    // Left out when false.
    if ((existingIpv4["ignore-auto-dns"]?.toNative() ?? false) !=
        (updatedIpv4["ignore-auto-dns"]?.toNative() ?? false)) {
      return true;
    }

    if (dnsConfigType == DNSConfigType.manual) {
      if (_hasListChanged(
        existingIpv4["dns"]?.toNative(),
        updatedIpv4["dns"]?.toNative(),
      )) {
        return true;
      }

      if (_hasListChanged(
        existingIpv4["dns-search"]?.toNative(),
        updatedIpv4["dns-search"]?.toNative(),
      )) {
        return true;
      }
    } else {
      return _hasListChanged(existingIpv4["dns"]?.toNative(), null) ||
          _hasListChanged(existingIpv4["dns-search"]?.toNative(), null);
    }

    return false;
  }

  @override
  NetworkManagerConnectivityState getConnectivityState() {
    final device = getWifiDevice();
    if (device == null) return NetworkManagerConnectivityState.unknown;
    final states = {device.ip4Connectivity, device.ip6Connectivity};
    // Either IP version is enough. Unknown comes before none: IPv6 is often
    // none while IPv4 has not been checked yet.
    return const [
      NetworkManagerConnectivityState.full,
      NetworkManagerConnectivityState.portal,
      NetworkManagerConnectivityState.limited,
      NetworkManagerConnectivityState.unknown,
      NetworkManagerConnectivityState.none,
    ].firstWhere(states.contains);
  }

  @override
  Future<void> close() async {
    try {
      if (_connected) {
        _connected = false;
        await _client.close();
      }
    } catch (e, stack) {
      AppLogger.e(
        'Failed to close NetworkManagerClient',
        error: e,
        stack: stack,
      );
    }
  }
}

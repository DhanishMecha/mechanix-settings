import 'package:mechanix_settings/core/constants/icons.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';

enum WirelessSecurity {
  none,
  wep,

  /// WPA-PSK, the first version of WPA
  wpaPersonal,

  /// WPA2-PSK
  wpa2Personal,

  /// WPA3-Personal (SAE)
  wpa3Personal,

  /// OWE
  enhancedOpen,

  /// WPA/WPA2/WPA3 Enterprise (802.1X). Only shown: such networks cannot be
  /// added here.
  enterprise,
}

extension WirelessSecurityX on WirelessSecurity {
  String label(AppLocalizations l10n) {
    switch (this) {
      case WirelessSecurity.none:
        return l10n.none;

      case WirelessSecurity.wep:
        return l10n.wep;

      case WirelessSecurity.wpaPersonal:
        return l10n.wpaPersonal;

      case WirelessSecurity.wpa2Personal:
        return l10n.wpa2Personal;

      case WirelessSecurity.wpa3Personal:
        return l10n.wpa3Personal;

      case WirelessSecurity.enhancedOpen:
        return l10n.enhancedOpen;

      case WirelessSecurity.enterprise:
        return l10n.enterprise;
    }
  }

  bool get requiresPassword {
    switch (this) {
      case WirelessSecurity.none:
      case WirelessSecurity.enhancedOpen:
        return false;

      default:
        return true;
    }
  }
}

enum IPv4ConfigType { automatic, manual }

extension IPv4ConfigTypeX on IPv4ConfigType {
  String label(AppLocalizations l10n) {
    switch (this) {
      case IPv4ConfigType.automatic:
        return l10n.automatic;
      case IPv4ConfigType.manual:
        return l10n.manual;
    }
  }
}

enum IPv6ConfigType { automatic, manual }

extension IPv6ConfigTypeX on IPv6ConfigType {
  String label(AppLocalizations l10n) {
    switch (this) {
      case IPv6ConfigType.automatic:
        return l10n.automatic;
      case IPv6ConfigType.manual:
        return l10n.manual;
    }
  }
}

enum DNSConfigType { automatic, manual }

extension DNSConfigTypeX on DNSConfigType {
  String label(AppLocalizations l10n) {
    switch (this) {
      case DNSConfigType.automatic:
        return l10n.automatic;
      case DNSConfigType.manual:
        return l10n.manual;
    }
  }
}

enum WifiSignalType {
  none,
  lowOpen,
  lowLocked,
  mediumOpen,
  mediumLocked,
  highOpen,
  highLocked,
  notFound;

  static WifiSignalType from({required int level, required bool secured}) {
    // Clamp to the supported range (0-3)
    switch (level.clamp(0, 3)) {
      case 0:
        return WifiSignalType.none;

      case 1:
        return secured ? WifiSignalType.lowLocked : WifiSignalType.lowOpen;

      case 2:
        return secured
            ? WifiSignalType.mediumLocked
            : WifiSignalType.mediumOpen;

      case 3:
      default:
        return secured ? WifiSignalType.highLocked : WifiSignalType.highOpen;
    }
  }
}

extension WifiSignalTypeIcon on WifiSignalType {
  String get asset {
    switch (this) {
      case WifiSignalType.none:
        return SettingIcons.wifiNone;

      case WifiSignalType.lowOpen:
        return SettingIcons.wifiLowOpen;

      case WifiSignalType.lowLocked:
        return SettingIcons.wifiLowLocked;

      case WifiSignalType.mediumOpen:
        return SettingIcons.wifiMediumOpen;

      case WifiSignalType.mediumLocked:
        return SettingIcons.wifiMediumLocked;

      case WifiSignalType.highOpen:
        return SettingIcons.wifiHighOpen;

      case WifiSignalType.highLocked:
        return SettingIcons.wifiHighLocked;

      case WifiSignalType.notFound:
        return SettingIcons.wifiNotFound;
    }
  }
}

enum WirelessErrorType {
  connectionFailed,
  addNetworkFailed,
  saveSettingsFailed,
  forgetNetworkFailed,
  adapterSwitchFailed,
}

/// Progress of one connection attempt.
enum ConnectionAttemptState { inProgress, connected, failed }

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en')];

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @wireless.
  ///
  /// In en, this message translates to:
  /// **'Wireless'**
  String get wireless;

  /// No description provided for @wifi.
  ///
  /// In en, this message translates to:
  /// **'WiFi'**
  String get wifi;

  /// No description provided for @cellularData.
  ///
  /// In en, this message translates to:
  /// **'Cellular data (LTE)'**
  String get cellularData;

  /// No description provided for @bluetooth.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth'**
  String get bluetooth;

  /// No description provided for @display.
  ///
  /// In en, this message translates to:
  /// **'Display'**
  String get display;

  /// No description provided for @sound.
  ///
  /// In en, this message translates to:
  /// **'Sound'**
  String get sound;

  /// No description provided for @system.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get system;

  /// No description provided for @timeAndDate.
  ///
  /// In en, this message translates to:
  /// **'Time & Date'**
  String get timeAndDate;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @battery.
  ///
  /// In en, this message translates to:
  /// **'Battery'**
  String get battery;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @addWireless.
  ///
  /// In en, this message translates to:
  /// **'Add wireless'**
  String get addWireless;

  /// No description provided for @manageWireless.
  ///
  /// In en, this message translates to:
  /// **'Manage wireless'**
  String get manageWireless;

  /// No description provided for @manageNetworks.
  ///
  /// In en, this message translates to:
  /// **'Manage Networks'**
  String get manageNetworks;

  /// No description provided for @noInternetConnection.
  ///
  /// In en, this message translates to:
  /// **'No Internet Connection'**
  String get noInternetConnection;

  /// No description provided for @onToggle.
  ///
  /// In en, this message translates to:
  /// **'ON'**
  String get onToggle;

  /// No description provided for @offToggle.
  ///
  /// In en, this message translates to:
  /// **'OFF'**
  String get offToggle;

  /// No description provided for @myNetworks.
  ///
  /// In en, this message translates to:
  /// **'My networks'**
  String get myNetworks;

  /// No description provided for @availableNetworks.
  ///
  /// In en, this message translates to:
  /// **'Available networks'**
  String get availableNetworks;

  /// No description provided for @joinNetworkTitle.
  ///
  /// In en, this message translates to:
  /// **'Join Network'**
  String get joinNetworkTitle;

  /// No description provided for @joinNetwork.
  ///
  /// In en, this message translates to:
  /// **'Join {networkName}'**
  String joinNetwork(String networkName);

  /// No description provided for @hintName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get hintName;

  /// No description provided for @aboutNetwork.
  ///
  /// In en, this message translates to:
  /// **'About the network'**
  String get aboutNetwork;

  /// No description provided for @privateWirelessAddress.
  ///
  /// In en, this message translates to:
  /// **'Private Wireless address'**
  String get privateWirelessAddress;

  /// No description provided for @wirelessAddress.
  ///
  /// In en, this message translates to:
  /// **'Wireless address'**
  String get wirelessAddress;

  /// No description provided for @signalStrength.
  ///
  /// In en, this message translates to:
  /// **'Signal strength'**
  String get signalStrength;

  /// No description provided for @signalStrengthExcellent.
  ///
  /// In en, this message translates to:
  /// **'EXCELLENT'**
  String get signalStrengthExcellent;

  /// No description provided for @signalStrengthGood.
  ///
  /// In en, this message translates to:
  /// **'GOOD'**
  String get signalStrengthGood;

  /// No description provided for @signalStrengthFair.
  ///
  /// In en, this message translates to:
  /// **'FAIR'**
  String get signalStrengthFair;

  /// No description provided for @signalStrengthWeak.
  ///
  /// In en, this message translates to:
  /// **'WEAK'**
  String get signalStrengthWeak;

  /// No description provided for @signalStrengthNone.
  ///
  /// In en, this message translates to:
  /// **'NONE'**
  String get signalStrengthNone;

  /// Wi-Fi signal strength as a percentage
  ///
  /// In en, this message translates to:
  /// **'{strength}%'**
  String wifiSignalStrength(int strength);

  /// Wi-Fi signal strength percentage with dBm
  ///
  /// In en, this message translates to:
  /// **'{strength}% ({dbm} dBm)'**
  String wifiSignalStrengthWithDbm(int strength, int dbm);

  /// No description provided for @speed.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get speed;

  /// Wi-Fi link speed
  ///
  /// In en, this message translates to:
  /// **'{speed} Mb/s'**
  String wifiSpeed(int speed);

  /// No description provided for @wifiSpeedWithBand.
  ///
  /// In en, this message translates to:
  /// **'{speed} Mb/s ({band})'**
  String wifiSpeedWithBand(int speed, String band);

  /// Wi-Fi frequency displayed in GHz
  ///
  /// In en, this message translates to:
  /// **'{frequency} GHz'**
  String wifiFrequencyGHz(String frequency);

  /// Wi-Fi frequency displayed in MHz
  ///
  /// In en, this message translates to:
  /// **'{frequency} MHz'**
  String wifiFrequencyMHz(int frequency);

  /// No description provided for @autoJoin.
  ///
  /// In en, this message translates to:
  /// **'Auto join'**
  String get autoJoin;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @lowDataMode.
  ///
  /// In en, this message translates to:
  /// **'Low Data mode'**
  String get lowDataMode;

  /// No description provided for @ipv4Address.
  ///
  /// In en, this message translates to:
  /// **'IPv4 Address'**
  String get ipv4Address;

  /// No description provided for @advanced.
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get advanced;

  /// Message shown when advanced network settings are read-only until the specified network is joined.
  ///
  /// In en, this message translates to:
  /// **'IP and DNS settings are available after you join {networkName}. These details are assigned by the network when you connect.'**
  String advancedMessage(String networkName);

  /// No description provided for @ipv6Address.
  ///
  /// In en, this message translates to:
  /// **'IPv6 Address'**
  String get ipv6Address;

  /// No description provided for @configureIp.
  ///
  /// In en, this message translates to:
  /// **'Configure IP'**
  String get configureIp;

  /// No description provided for @configureIpv6.
  ///
  /// In en, this message translates to:
  /// **'Configure IPv6'**
  String get configureIpv6;

  /// No description provided for @ipv6AddressLabel.
  ///
  /// In en, this message translates to:
  /// **'IPv6 Address'**
  String get ipv6AddressLabel;

  /// No description provided for @ipv6PrefixLabel.
  ///
  /// In en, this message translates to:
  /// **'Subnet Prefix'**
  String get ipv6PrefixLabel;

  /// No description provided for @ipv6GatewayLabel.
  ///
  /// In en, this message translates to:
  /// **'Router'**
  String get ipv6GatewayLabel;

  /// No description provided for @ipv6PrefixRange.
  ///
  /// In en, this message translates to:
  /// **'Subnet prefix must be between 1 and 128.'**
  String get ipv6PrefixRange;

  /// No description provided for @invalidIpv6Address.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid IPv6 address.'**
  String get invalidIpv6Address;

  /// No description provided for @invalidIpv6Gateway.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid IPv6 gateway address.'**
  String get invalidIpv6Gateway;

  /// No description provided for @dns.
  ///
  /// In en, this message translates to:
  /// **'DNS'**
  String get dns;

  /// No description provided for @pleaseEnterAtLeastOneDnsServer.
  ///
  /// In en, this message translates to:
  /// **'Please add at least one DNS server'**
  String get pleaseEnterAtLeastOneDnsServer;

  /// No description provided for @invalidDnsServers.
  ///
  /// In en, this message translates to:
  /// **'Enter valid DNS server addresses.'**
  String get invalidDnsServers;

  /// No description provided for @duplicateDnsServers.
  ///
  /// In en, this message translates to:
  /// **'Duplicate DNS server addresses are not allowed.'**
  String get duplicateDnsServers;

  /// No description provided for @configureDns.
  ///
  /// In en, this message translates to:
  /// **'Configure DNS'**
  String get configureDns;

  /// No description provided for @automatic.
  ///
  /// In en, this message translates to:
  /// **'Automatic'**
  String get automatic;

  /// No description provided for @automaticDhcp.
  ///
  /// In en, this message translates to:
  /// **'Automatic (DHCP)'**
  String get automaticDhcp;

  /// No description provided for @manual.
  ///
  /// In en, this message translates to:
  /// **'Manual'**
  String get manual;

  /// No description provided for @manualIp.
  ///
  /// In en, this message translates to:
  /// **'Manual IP'**
  String get manualIp;

  /// No description provided for @none.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get none;

  /// No description provided for @staticTitle.
  ///
  /// In en, this message translates to:
  /// **'Static'**
  String get staticTitle;

  /// No description provided for @staticOption.
  ///
  /// In en, this message translates to:
  /// **'Static'**
  String get staticOption;

  /// No description provided for @rotating.
  ///
  /// In en, this message translates to:
  /// **'Rotating'**
  String get rotating;

  /// No description provided for @ipAddressLabel.
  ///
  /// In en, this message translates to:
  /// **'IP Address'**
  String get ipAddressLabel;

  /// No description provided for @ipAddressSettingsLabel.
  ///
  /// In en, this message translates to:
  /// **'IP Settings'**
  String get ipAddressSettingsLabel;

  /// No description provided for @subnetMaskLabel.
  ///
  /// In en, this message translates to:
  /// **'Subnet Mask'**
  String get subnetMaskLabel;

  /// No description provided for @gatewayLabel.
  ///
  /// In en, this message translates to:
  /// **'Gateway'**
  String get gatewayLabel;

  /// No description provided for @routerLabel.
  ///
  /// In en, this message translates to:
  /// **'Router'**
  String get routerLabel;

  /// No description provided for @dnsServerLabel.
  ///
  /// In en, this message translates to:
  /// **'DNS Server'**
  String get dnsServerLabel;

  /// No description provided for @serversLabel.
  ///
  /// In en, this message translates to:
  /// **'Servers'**
  String get serversLabel;

  /// No description provided for @off.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get off;

  /// No description provided for @enterPassword.
  ///
  /// In en, this message translates to:
  /// **'Enter password'**
  String get enterPassword;

  /// No description provided for @networkName.
  ///
  /// In en, this message translates to:
  /// **'Network name'**
  String get networkName;

  /// No description provided for @security.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get security;

  /// No description provided for @wep.
  ///
  /// In en, this message translates to:
  /// **'WEP'**
  String get wep;

  /// No description provided for @wpaPersonal.
  ///
  /// In en, this message translates to:
  /// **'WPA Personal'**
  String get wpaPersonal;

  /// No description provided for @wpa2Personal.
  ///
  /// In en, this message translates to:
  /// **'WPA2 Personal'**
  String get wpa2Personal;

  /// No description provided for @wpa3Personal.
  ///
  /// In en, this message translates to:
  /// **'WPA3 Personal'**
  String get wpa3Personal;

  /// No description provided for @enhancedOpen.
  ///
  /// In en, this message translates to:
  /// **'Enhanced Open'**
  String get enhancedOpen;

  /// No description provided for @enterprise.
  ///
  /// In en, this message translates to:
  /// **'Enterprise'**
  String get enterprise;

  /// No description provided for @fixed.
  ///
  /// In en, this message translates to:
  /// **'Fixed'**
  String get fixed;

  /// No description provided for @randomized.
  ///
  /// In en, this message translates to:
  /// **'Randomized'**
  String get randomized;

  /// No description provided for @connect.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get connect;

  /// No description provided for @forget.
  ///
  /// In en, this message translates to:
  /// **'Forget'**
  String get forget;

  /// No description provided for @noSavedNetwork.
  ///
  /// In en, this message translates to:
  /// **'No saved networks'**
  String get noSavedNetwork;

  /// No description provided for @dnsServers.
  ///
  /// In en, this message translates to:
  /// **'DNS Servers'**
  String get dnsServers;

  /// No description provided for @searchDomains.
  ///
  /// In en, this message translates to:
  /// **'Search Domains'**
  String get searchDomains;

  /// No description provided for @addServer.
  ///
  /// In en, this message translates to:
  /// **'Add server'**
  String get addServer;

  /// No description provided for @addDomainsHintText.
  ///
  /// In en, this message translates to:
  /// **'domain.com'**
  String get addDomainsHintText;

  /// Shown when the IP address format is invalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid IPv4 address.'**
  String get invalidIpAddress;

  /// No description provided for @unspecifiedIpAddress.
  ///
  /// In en, this message translates to:
  /// **'0.0.0.0 is not a valid host IP address.'**
  String get unspecifiedIpAddress;

  /// No description provided for @loopbackIpAddress.
  ///
  /// In en, this message translates to:
  /// **'Loopback addresses (127.x.x.x) cannot be used.'**
  String get loopbackIpAddress;

  /// No description provided for @multicastIpAddress.
  ///
  /// In en, this message translates to:
  /// **'Multicast addresses cannot be assigned to a host.'**
  String get multicastIpAddress;

  /// Shown when the subnet mask format is invalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid subnet mask.'**
  String get invalidSubnetMask;

  /// Shown when the subnet prefix cannot be parsed.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid subnet prefix.'**
  String get invalidSubnetPrefix;

  /// Shown when the subnet prefix is outside the supported range.
  ///
  /// In en, this message translates to:
  /// **'Subnet prefix must be between 1 and 30.'**
  String get invalidSubnetPrefixRange;

  /// Shown when the entered IP address is the network address.
  ///
  /// In en, this message translates to:
  /// **'The IP address cannot be the network address.'**
  String get networkAddressNotAllowed;

  /// Shown when the entered IP address is the broadcast address.
  ///
  /// In en, this message translates to:
  /// **'The IP address cannot be the broadcast address.'**
  String get broadcastAddressNotAllowed;

  /// Shown when the gateway format is invalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid gateway address.'**
  String get invalidGateway;

  /// Shown when the gateway is outside the subnet.
  ///
  /// In en, this message translates to:
  /// **'The gateway must be in the same subnet as the IP address.'**
  String get gatewayDifferentSubnet;

  /// Shown when the gateway equals the IP address.
  ///
  /// In en, this message translates to:
  /// **'The gateway cannot be the same as the IP address.'**
  String get gatewaySameAsIp;

  /// No description provided for @myDevices.
  ///
  /// In en, this message translates to:
  /// **'My Devices'**
  String get myDevices;

  /// No description provided for @otherDevices.
  ///
  /// In en, this message translates to:
  /// **'Other Devices'**
  String get otherDevices;

  /// No description provided for @deviceName.
  ///
  /// In en, this message translates to:
  /// **'Device name'**
  String get deviceName;

  /// No description provided for @editDeviceName.
  ///
  /// In en, this message translates to:
  /// **'Edit device name'**
  String get editDeviceName;

  /// No description provided for @deviceType.
  ///
  /// In en, this message translates to:
  /// **'Device type'**
  String get deviceType;

  /// No description provided for @deviceStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get deviceStatus;

  /// No description provided for @connected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get connected;

  /// No description provided for @disonnected.
  ///
  /// In en, this message translates to:
  /// **'Disconnected'**
  String get disonnected;

  /// No description provided for @disconnect.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get disconnect;

  /// No description provided for @forgetDevice.
  ///
  /// In en, this message translates to:
  /// **'Forget Device'**
  String get forgetDevice;

  /// Title of the confirmation shown before forgetting a Bluetooth device
  ///
  /// In en, this message translates to:
  /// **'Forget “{name}”?'**
  String forgetDevicePrompt(String name);

  /// No description provided for @forgetDeviceDescription.
  ///
  /// In en, this message translates to:
  /// **'This device will be removed from your saved Bluetooth devices.'**
  String get forgetDeviceDescription;

  /// Title shown when connecting fails because the other device no longer has the pairing
  ///
  /// In en, this message translates to:
  /// **'“{name}” forgot this pairing'**
  String bluetoothPairingLostPrompt(String name);

  /// No description provided for @bluetoothPairingLostDescription.
  ///
  /// In en, this message translates to:
  /// **'To connect again, forget it here too, then pair the two devices again.'**
  String get bluetoothPairingLostDescription;

  /// No description provided for @connectionRequest.
  ///
  /// In en, this message translates to:
  /// **'Connection request'**
  String get connectionRequest;

  /// No description provided for @enterCodeToConnect.
  ///
  /// In en, this message translates to:
  /// **'Enter code to connect to'**
  String get enterCodeToConnect;

  /// No description provided for @aboutDevice.
  ///
  /// In en, this message translates to:
  /// **'About Device'**
  String get aboutDevice;

  /// No description provided for @refresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refresh;

  /// No description provided for @forgetNetwork.
  ///
  /// In en, this message translates to:
  /// **'Forget network'**
  String get forgetNetwork;

  /// No description provided for @connectAutomatically.
  ///
  /// In en, this message translates to:
  /// **'Connect automatically'**
  String get connectAutomatically;

  /// No description provided for @linkSpeed.
  ///
  /// In en, this message translates to:
  /// **'Link speed'**
  String get linkSpeed;

  /// No description provided for @enterName.
  ///
  /// In en, this message translates to:
  /// **'Enter Name'**
  String get enterName;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @forgetWifiPrompt.
  ///
  /// In en, this message translates to:
  /// **'Forget Wifi Network “{name}” ?'**
  String forgetWifiPrompt(String name);

  /// No description provided for @serverNumber.
  ///
  /// In en, this message translates to:
  /// **'Server {number}'**
  String serverNumber(int number);

  /// No description provided for @advanceSettingsNotice.
  ///
  /// In en, this message translates to:
  /// **'Advance settings available to view upon connecting device to the network'**
  String get advanceSettingsNotice;

  /// No description provided for @connectionCode.
  ///
  /// In en, this message translates to:
  /// **'Connection code'**
  String get connectionCode;

  /// No description provided for @mobileType.
  ///
  /// In en, this message translates to:
  /// **'Mobile'**
  String get mobileType;

  /// No description provided for @cometType.
  ///
  /// In en, this message translates to:
  /// **'comet'**
  String get cometType;

  /// No description provided for @speakerType.
  ///
  /// In en, this message translates to:
  /// **'Speaker'**
  String get speakerType;

  /// No description provided for @unknownType.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get unknownType;

  /// No description provided for @headphones.
  ///
  /// In en, this message translates to:
  /// **'Headphones'**
  String get headphones;

  /// No description provided for @computer.
  ///
  /// In en, this message translates to:
  /// **'Computer'**
  String get computer;

  /// No description provided for @tv.
  ///
  /// In en, this message translates to:
  /// **'TV'**
  String get tv;

  /// No description provided for @keyboardType.
  ///
  /// In en, this message translates to:
  /// **'Keyboard'**
  String get keyboardType;

  /// No description provided for @mouseType.
  ///
  /// In en, this message translates to:
  /// **'Mouse'**
  String get mouseType;

  /// No description provided for @gamepadType.
  ///
  /// In en, this message translates to:
  /// **'Gamepad'**
  String get gamepadType;

  /// No description provided for @penType.
  ///
  /// In en, this message translates to:
  /// **'Pen'**
  String get penType;

  /// No description provided for @cameraType.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get cameraType;

  /// No description provided for @printerType.
  ///
  /// In en, this message translates to:
  /// **'Printer'**
  String get printerType;

  /// No description provided for @macAddress.
  ///
  /// In en, this message translates to:
  /// **'MAC address'**
  String get macAddress;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @pair.
  ///
  /// In en, this message translates to:
  /// **'Pair'**
  String get pair;

  /// No description provided for @fieldRequired.
  ///
  /// In en, this message translates to:
  /// **'This field is required'**
  String get fieldRequired;

  /// No description provided for @networkNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Network name is required'**
  String get networkNameRequired;

  /// No description provided for @passwordRequired.
  ///
  /// In en, this message translates to:
  /// **'Password is required'**
  String get passwordRequired;

  /// No description provided for @invalidWpaPassword.
  ///
  /// In en, this message translates to:
  /// **'Password must be between 8 and 63 characters'**
  String get invalidWpaPassword;

  /// No description provided for @invalidWepPassword.
  ///
  /// In en, this message translates to:
  /// **'WEP key must be 5 or 13 characters (or 10/26 hex digits)'**
  String get invalidWepPassword;

  /// No description provided for @connectionFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to connect to network'**
  String get connectionFailed;

  /// No description provided for @connectionFailedWithNetwork.
  ///
  /// In en, this message translates to:
  /// **'Failed to connect to {networkName}'**
  String connectionFailedWithNetwork(String networkName);

  /// No description provided for @addNetworkFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to add network'**
  String get addNetworkFailed;

  /// No description provided for @addNetworkFailedWithNetwork.
  ///
  /// In en, this message translates to:
  /// **'Failed to add network {networkName}'**
  String addNetworkFailedWithNetwork(String networkName);

  /// No description provided for @saveSettingsFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to save settings'**
  String get saveSettingsFailed;

  /// No description provided for @saveSettingsFailedWithNetwork.
  ///
  /// In en, this message translates to:
  /// **'Failed to save settings for {networkName}'**
  String saveSettingsFailedWithNetwork(String networkName);

  /// No description provided for @forgetNetworkFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to forget network'**
  String get forgetNetworkFailed;

  /// No description provided for @forgetNetworkFailedWithNetwork.
  ///
  /// In en, this message translates to:
  /// **'Failed to forget {networkName}'**
  String forgetNetworkFailedWithNetwork(String networkName);

  /// No description provided for @deviceDiscoverable.
  ///
  /// In en, this message translates to:
  /// **'Device discoverable'**
  String get deviceDiscoverable;

  /// No description provided for @bluetoothConnectionFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to connect to Bluetooth device'**
  String get bluetoothConnectionFailed;

  /// No description provided for @bluetoothConnectionFailedWithName.
  ///
  /// In en, this message translates to:
  /// **'Failed to connect to {deviceName}'**
  String bluetoothConnectionFailedWithName(String deviceName);

  /// No description provided for @bluetoothPairingFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to pair with Bluetooth device'**
  String get bluetoothPairingFailed;

  /// No description provided for @bluetoothPairingFailedWithName.
  ///
  /// In en, this message translates to:
  /// **'Failed to pair with {deviceName}'**
  String bluetoothPairingFailedWithName(String deviceName);

  /// No description provided for @bluetoothDisconnectFailedWithName.
  ///
  /// In en, this message translates to:
  /// **'Failed to disconnect from {deviceName}'**
  String bluetoothDisconnectFailedWithName(String deviceName);

  /// No description provided for @bluetoothForgetFailedWithName.
  ///
  /// In en, this message translates to:
  /// **'Failed to forget {deviceName}'**
  String bluetoothForgetFailedWithName(String deviceName);

  /// No description provided for @bluetoothTurnOnFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to turn on Bluetooth'**
  String get bluetoothTurnOnFailed;

  /// No description provided for @bluetoothTurnOffFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to turn off Bluetooth'**
  String get bluetoothTurnOffFailed;

  /// No description provided for @bluetoothVisibilityFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to change Bluetooth visibility'**
  String get bluetoothVisibilityFailed;

  /// No description provided for @bluetoothRenameFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to rename this device'**
  String get bluetoothRenameFailed;

  /// No description provided for @bluetoothAdapter.
  ///
  /// In en, this message translates to:
  /// **'Adapter'**
  String get bluetoothAdapter;

  /// No description provided for @bluetoothAdapterSwitchFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to switch Bluetooth adapter'**
  String get bluetoothAdapterSwitchFailed;

  /// No description provided for @bluetoothAdapterBusy.
  ///
  /// In en, this message translates to:
  /// **'Wait for {deviceName} to finish connecting'**
  String bluetoothAdapterBusy(String deviceName);

  /// No description provided for @wifiAdapter.
  ///
  /// In en, this message translates to:
  /// **'Adapter'**
  String get wifiAdapter;

  /// No description provided for @wifiAdapterSwitchFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to switch Wi-Fi adapter'**
  String get wifiAdapterSwitchFailed;

  /// No description provided for @wifiAdapterBusy.
  ///
  /// In en, this message translates to:
  /// **'Wait for {networkName} to finish connecting'**
  String wifiAdapterBusy(String networkName);

  /// No description provided for @bluetoothSendTitle.
  ///
  /// In en, this message translates to:
  /// **'Send via Bluetooth'**
  String get bluetoothSendTitle;

  /// No description provided for @bluetoothSendTurnOn.
  ///
  /// In en, this message translates to:
  /// **'Turn on Bluetooth to send files'**
  String get bluetoothSendTurnOn;

  /// No description provided for @bluetoothSendNoFiles.
  ///
  /// In en, this message translates to:
  /// **'There are no files to send'**
  String get bluetoothSendNoFiles;

  /// No description provided for @bluetoothSendingTo.
  ///
  /// In en, this message translates to:
  /// **'Sending to {deviceName}'**
  String bluetoothSendingTo(String deviceName);

  /// No description provided for @bluetoothSendFileOf.
  ///
  /// In en, this message translates to:
  /// **'File {current} of {total}'**
  String bluetoothSendFileOf(int current, int total);

  /// No description provided for @bluetoothSendUpNext.
  ///
  /// In en, this message translates to:
  /// **'Up next'**
  String get bluetoothSendUpNext;

  /// No description provided for @bluetoothSendBytesOf.
  ///
  /// In en, this message translates to:
  /// **'{sent} of {total}'**
  String bluetoothSendBytesOf(String sent, String total);

  /// No description provided for @bluetoothSendSpeed.
  ///
  /// In en, this message translates to:
  /// **'{amount}/s'**
  String bluetoothSendSpeed(String amount);

  /// No description provided for @bluetoothSendSent.
  ///
  /// In en, this message translates to:
  /// **'Sent {sent} of {total} to {deviceName}'**
  String bluetoothSendSent(int sent, int total, String deviceName);

  /// No description provided for @bluetoothSendConnectFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t connect to {deviceName}. Make sure its Bluetooth is on, or turn it off and on, then retry'**
  String bluetoothSendConnectFailed(String deviceName);

  /// No description provided for @bluetoothSendServiceStopped.
  ///
  /// In en, this message translates to:
  /// **'{fileName} wasn\'t sent: the Bluetooth service stopped'**
  String bluetoothSendServiceStopped(String fileName);

  /// No description provided for @bluetoothSendFileFailed.
  ///
  /// In en, this message translates to:
  /// **'{fileName} wasn\'t sent: it was declined or the connection was lost'**
  String bluetoothSendFileFailed(String fileName);

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @deviceNameLimit.
  ///
  /// In en, this message translates to:
  /// **'Device name cannot exceed 30 characters'**
  String get deviceNameLimit;

  /// No description provided for @unknownError.
  ///
  /// In en, this message translates to:
  /// **'An unknown error occurred'**
  String get unknownError;

  /// No description provided for @autoTime.
  ///
  /// In en, this message translates to:
  /// **'Auto time'**
  String get autoTime;

  /// No description provided for @timezone.
  ///
  /// In en, this message translates to:
  /// **'Timezone'**
  String get timezone;

  /// No description provided for @setTime.
  ///
  /// In en, this message translates to:
  /// **'Set time'**
  String get setTime;

  /// No description provided for @setDate.
  ///
  /// In en, this message translates to:
  /// **'Set date'**
  String get setDate;

  /// No description provided for @timeFormat.
  ///
  /// In en, this message translates to:
  /// **'Time Format'**
  String get timeFormat;

  /// No description provided for @dateFormat.
  ///
  /// In en, this message translates to:
  /// **'Date Format'**
  String get dateFormat;

  /// No description provided for @format12Hour.
  ///
  /// In en, this message translates to:
  /// **'12 hour clock'**
  String get format12Hour;

  /// No description provided for @format24Hour.
  ///
  /// In en, this message translates to:
  /// **'24 hour clock'**
  String get format24Hour;

  /// No description provided for @timezoneGmt.
  ///
  /// In en, this message translates to:
  /// **'GMT (UTC 0)'**
  String get timezoneGmt;

  /// No description provided for @timezoneIst.
  ///
  /// In en, this message translates to:
  /// **'Kolkata (IST, UTC+5:30)'**
  String get timezoneIst;

  /// No description provided for @timezoneHst.
  ///
  /// In en, this message translates to:
  /// **'Honolulu (HST, UTC-10:00)'**
  String get timezoneHst;

  /// No description provided for @timezoneAkdt.
  ///
  /// In en, this message translates to:
  /// **'Anchorage (AKDT, UTC-08:00)'**
  String get timezoneAkdt;

  /// No description provided for @timezonePdt.
  ///
  /// In en, this message translates to:
  /// **'Los Angeles (PDT, UTC-07:00)'**
  String get timezonePdt;

  /// No description provided for @timezoneMdt.
  ///
  /// In en, this message translates to:
  /// **'Denever (MDT, UTC-06:00)'**
  String get timezoneMdt;

  /// No description provided for @timezoneCdt.
  ///
  /// In en, this message translates to:
  /// **'Chicago (CDT, UTC-05:00)'**
  String get timezoneCdt;

  /// No description provided for @timezoneEdt.
  ///
  /// In en, this message translates to:
  /// **'New York (EDT, UTC-04:00)'**
  String get timezoneEdt;

  /// No description provided for @timezoneAdt.
  ///
  /// In en, this message translates to:
  /// **'Halifax (ADT, UTC-03:00)'**
  String get timezoneAdt;

  /// No description provided for @timezoneBrt.
  ///
  /// In en, this message translates to:
  /// **'Sao Paulo (BRT, UTC-03:00)'**
  String get timezoneBrt;

  /// No description provided for @timezoneCest.
  ///
  /// In en, this message translates to:
  /// **'Paris (CEST, UTC+02:00)'**
  String get timezoneCest;

  /// No description provided for @timezoneEest.
  ///
  /// In en, this message translates to:
  /// **'Helsinki (EEST, UTC+03:00)'**
  String get timezoneEest;

  /// No description provided for @timezoneGst.
  ///
  /// In en, this message translates to:
  /// **'Dubai (GST, UTC+04:00)'**
  String get timezoneGst;

  /// No description provided for @timezoneIct.
  ///
  /// In en, this message translates to:
  /// **'Bangkok (ICT, UTC+07:00)'**
  String get timezoneIct;

  /// No description provided for @timezoneCst.
  ///
  /// In en, this message translates to:
  /// **'Shanghai (CST, UTC+08:00)'**
  String get timezoneCst;

  /// No description provided for @timezoneJst.
  ///
  /// In en, this message translates to:
  /// **'Tokyo (JST, UTC+09:00)'**
  String get timezoneJst;

  /// No description provided for @timezoneAest.
  ///
  /// In en, this message translates to:
  /// **'Sydney (AEST, UTC+10:00)'**
  String get timezoneAest;

  /// No description provided for @timezoneNzst.
  ///
  /// In en, this message translates to:
  /// **'Auckland, (NZST, UTC+12:00)'**
  String get timezoneNzst;

  /// No description provided for @dateFormatDmy.
  ///
  /// In en, this message translates to:
  /// **'dd/MM/yyyy'**
  String get dateFormatDmy;

  /// No description provided for @dateFormatMdy.
  ///
  /// In en, this message translates to:
  /// **'MM/dd/yy'**
  String get dateFormatMdy;

  /// No description provided for @dateFormatYmd.
  ///
  /// In en, this message translates to:
  /// **'yyyy-MM-dd'**
  String get dateFormatYmd;

  /// No description provided for @dateFormatDmyShort.
  ///
  /// In en, this message translates to:
  /// **'dd MMM yyyy'**
  String get dateFormatDmyShort;

  /// No description provided for @dateFormatDmyLong.
  ///
  /// In en, this message translates to:
  /// **'dd MMMM yyyy'**
  String get dateFormatDmyLong;

  /// Ante meridiem time indicator
  ///
  /// In en, this message translates to:
  /// **'AM'**
  String get am;

  /// Post meridiem time indicator
  ///
  /// In en, this message translates to:
  /// **'PM'**
  String get pm;

  /// Shown when the date and time service could not be initialized.
  ///
  /// In en, this message translates to:
  /// **'Failed to initialize date and time settings.'**
  String get failedToInitializeDateTime;

  /// Shown when updating the system time fails.
  ///
  /// In en, this message translates to:
  /// **'Failed to update time.'**
  String get failedToUpdateTime;

  /// Shown when the current system time zone cannot be retrieved.
  ///
  /// In en, this message translates to:
  /// **'Failed to get time zone.'**
  String get failedToGetTimezone;

  /// Shown when updating the system time zone fails.
  ///
  /// In en, this message translates to:
  /// **'Failed to update time zone.'**
  String get failedToUpdateTimezone;

  /// Shown when enabling or disabling automatic network time fails.
  ///
  /// In en, this message translates to:
  /// **'Failed to update automatic time.'**
  String get failedToUpdateAutomaticTime;

  /// Shown when updating the clock format (12-hour/24-hour) fails.
  ///
  /// In en, this message translates to:
  /// **'Failed to update time format.'**
  String get failedToUpdateTimeFormat;

  /// Shown when the automatic time (NTP) status could not be retrieved.
  ///
  /// In en, this message translates to:
  /// **'Failed to get automatic time status.'**
  String get failedToGetAutomaticTime;

  /// Shown when the current system time could not be retrieved.
  ///
  /// In en, this message translates to:
  /// **'Failed to get system time.'**
  String get failedToGetSystemTime;

  /// Shown when the current time format could not be retrieved.
  ///
  /// In en, this message translates to:
  /// **'Failed to get time format.'**
  String get failedToGetTimeFormat;

  /// No description provided for @somethingWentWrong.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong.'**
  String get somethingWentWrong;

  /// No description provided for @batterySaver.
  ///
  /// In en, this message translates to:
  /// **'Battery saver'**
  String get batterySaver;

  /// No description provided for @usage.
  ///
  /// In en, this message translates to:
  /// **'USAGE'**
  String get usage;

  /// No description provided for @untilFull.
  ///
  /// In en, this message translates to:
  /// **'until full'**
  String get untilFull;

  /// No description provided for @left.
  ///
  /// In en, this message translates to:
  /// **'left'**
  String get left;

  /// No description provided for @batteryStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get batteryStatus;

  /// No description provided for @charging.
  ///
  /// In en, this message translates to:
  /// **'Charging'**
  String get charging;

  /// No description provided for @discharging.
  ///
  /// In en, this message translates to:
  /// **'Discharging'**
  String get discharging;

  /// No description provided for @fullCharged.
  ///
  /// In en, this message translates to:
  /// **'Fully charged'**
  String get fullCharged;

  /// No description provided for @empty.
  ///
  /// In en, this message translates to:
  /// **'Empty'**
  String get empty;

  /// No description provided for @unknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get unknown;

  /// No description provided for @pendingCharge.
  ///
  /// In en, this message translates to:
  /// **'Pending charge'**
  String get pendingCharge;

  /// No description provided for @pendingDischarge.
  ///
  /// In en, this message translates to:
  /// **'Pending discharge'**
  String get pendingDischarge;

  /// No description provided for @high.
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get high;

  /// No description provided for @normal.
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get normal;

  /// Battery percentage display
  ///
  /// In en, this message translates to:
  /// **'{percentage}%'**
  String batteryPercentage(int percentage);

  /// No description provided for @batteryHours.
  ///
  /// In en, this message translates to:
  /// **'{count}h'**
  String batteryHours(int count);

  /// No description provided for @batteryMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count}m'**
  String batteryMinutes(int count);

  /// No description provided for @batteryTimeRemaining.
  ///
  /// In en, this message translates to:
  /// **'{time} left'**
  String batteryTimeRemaining(String time);

  /// No description provided for @batteryTimeUntilFull.
  ///
  /// In en, this message translates to:
  /// **'{time} until full'**
  String batteryTimeUntilFull(String time);

  /// Error message shown when the battery service fails to initialize.
  ///
  /// In en, this message translates to:
  /// **'Failed to initialize battery service.'**
  String get failedToInitializeBattery;

  /// Error message shown when battery information cannot be retrieved.
  ///
  /// In en, this message translates to:
  /// **'Failed to get battery information.'**
  String get failedToGetBatteryInfo;

  /// Error message shown when changing the battery power mode fails.
  ///
  /// In en, this message translates to:
  /// **'Failed to update battery mode.'**
  String get failedToUpdateBatteryMode;

  /// Error message shown when the current battery power mode cannot be retrieved.
  ///
  /// In en, this message translates to:
  /// **'Failed to get battery mode.'**
  String get failedToGetBatteryMode;

  /// Error message shown when the list of supported battery power modes cannot be retrieved.
  ///
  /// In en, this message translates to:
  /// **'Failed to get available battery modes.'**
  String get failedToGetAvailableBatteryModes;

  /// Error message shown when listening for battery state changes cannot be initialized.
  ///
  /// In en, this message translates to:
  /// **'Failed to initialize battery event listener.'**
  String get failedToInitializeBatteryEvents;

  /// No description provided for @id.
  ///
  /// In en, this message translates to:
  /// **'ID'**
  String get id;

  /// No description provided for @osVersion.
  ///
  /// In en, this message translates to:
  /// **'OS Version'**
  String get osVersion;

  /// No description provided for @build.
  ///
  /// In en, this message translates to:
  /// **'Build'**
  String get build;

  /// No description provided for @serialNumber.
  ///
  /// In en, this message translates to:
  /// **'Serial number'**
  String get serialNumber;

  /// No description provided for @wirelessMac.
  ///
  /// In en, this message translates to:
  /// **'Wireless MAC'**
  String get wirelessMac;

  /// No description provided for @copiedToClipboard.
  ///
  /// In en, this message translates to:
  /// **'Copied to clipboard'**
  String get copiedToClipboard;

  /// No description provided for @hostname.
  ///
  /// In en, this message translates to:
  /// **'Hostname'**
  String get hostname;

  /// No description provided for @model.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get model;

  /// No description provided for @manufacturer.
  ///
  /// In en, this message translates to:
  /// **'Manufacturer'**
  String get manufacturer;

  /// No description provided for @operatingSystem.
  ///
  /// In en, this message translates to:
  /// **'Operating system'**
  String get operatingSystem;

  /// No description provided for @supportUntil.
  ///
  /// In en, this message translates to:
  /// **'Support until'**
  String get supportUntil;

  /// No description provided for @kernel.
  ///
  /// In en, this message translates to:
  /// **'Kernel'**
  String get kernel;

  /// No description provided for @kernelBuild.
  ///
  /// In en, this message translates to:
  /// **'Kernel build'**
  String get kernelBuild;

  /// No description provided for @firmwareVersion.
  ///
  /// In en, this message translates to:
  /// **'Firmware version'**
  String get firmwareVersion;

  /// No description provided for @firmwareVendor.
  ///
  /// In en, this message translates to:
  /// **'Firmware vendor'**
  String get firmwareVendor;

  /// No description provided for @firmwareDate.
  ///
  /// In en, this message translates to:
  /// **'Firmware date'**
  String get firmwareDate;

  /// No description provided for @machineId.
  ///
  /// In en, this message translates to:
  /// **'Machine ID'**
  String get machineId;

  /// No description provided for @bootId.
  ///
  /// In en, this message translates to:
  /// **'Boot ID'**
  String get bootId;

  /// No description provided for @osWebsite.
  ///
  /// In en, this message translates to:
  /// **'OS website'**
  String get osWebsite;

  /// No description provided for @deviceNameCannotBeEmpty.
  ///
  /// In en, this message translates to:
  /// **'Device name cannot be empty'**
  String get deviceNameCannotBeEmpty;

  /// No description provided for @deviceNameMaxLength.
  ///
  /// In en, this message translates to:
  /// **'Device name must be less than 64 characters'**
  String get deviceNameMaxLength;

  /// No description provided for @hostnameMaxLength.
  ///
  /// In en, this message translates to:
  /// **'Hostname must be less than 64 characters'**
  String get hostnameMaxLength;

  /// No description provided for @hostnameDotError.
  ///
  /// In en, this message translates to:
  /// **'Hostname parts cannot start or end with a dot'**
  String get hostnameDotError;

  /// No description provided for @invalidHostname.
  ///
  /// In en, this message translates to:
  /// **'Invalid hostname'**
  String get invalidHostname;

  /// No description provided for @hostnameHyphenError.
  ///
  /// In en, this message translates to:
  /// **'Hostname parts cannot start or end with a hyphen'**
  String get hostnameHyphenError;

  /// No description provided for @hostnameCharactersError.
  ///
  /// In en, this message translates to:
  /// **'Only letters, numbers and hyphens are allowed'**
  String get hostnameCharactersError;

  /// No description provided for @failedToGetAboutDetails.
  ///
  /// In en, this message translates to:
  /// **'Failed to retrieve system information.'**
  String get failedToGetAboutDetails;

  /// No description provided for @failedToUpdateDeviceName.
  ///
  /// In en, this message translates to:
  /// **'Failed to update device name.'**
  String get failedToUpdateDeviceName;

  /// No description provided for @failedToUpdateHostname.
  ///
  /// In en, this message translates to:
  /// **'Failed to update hostname.'**
  String get failedToUpdateHostname;

  /// No description provided for @output.
  ///
  /// In en, this message translates to:
  /// **'Output'**
  String get output;

  /// No description provided for @input.
  ///
  /// In en, this message translates to:
  /// **'Input'**
  String get input;

  /// No description provided for @device.
  ///
  /// In en, this message translates to:
  /// **'Device'**
  String get device;

  /// No description provided for @launcher.
  ///
  /// In en, this message translates to:
  /// **'Launcher'**
  String get launcher;

  /// No description provided for @hapticFeedback.
  ///
  /// In en, this message translates to:
  /// **'Haptic Feedback'**
  String get hapticFeedback;

  /// No description provided for @notification.
  ///
  /// In en, this message translates to:
  /// **'Notification Sound'**
  String get notification;

  /// No description provided for @outputDevice.
  ///
  /// In en, this message translates to:
  /// **'Output Device'**
  String get outputDevice;

  /// No description provided for @inputDevice.
  ///
  /// In en, this message translates to:
  /// **'Input Device'**
  String get inputDevice;

  /// No description provided for @noInputDevices.
  ///
  /// In en, this message translates to:
  /// **'No Input Devices'**
  String get noInputDevices;

  /// No description provided for @noOutputDevices.
  ///
  /// In en, this message translates to:
  /// **'No Output Devices'**
  String get noOutputDevices;

  /// Displays the current volume as a percentage
  ///
  /// In en, this message translates to:
  /// **'{percentage} %'**
  String volumePercentage(int percentage);

  /// Localized notification sound name
  ///
  /// In en, this message translates to:
  /// **'{name}'**
  String notificationSoundName(String name);

  /// Shown when the sound service could not be initialized.
  ///
  /// In en, this message translates to:
  /// **'Failed to initialize sound settings.'**
  String get failedToInitializeSound;

  /// Shown when the current output volume cannot be retrieved.
  ///
  /// In en, this message translates to:
  /// **'Failed to get output volume.'**
  String get failedToGetOutputVolume;

  /// Shown when updating the output volume fails.
  ///
  /// In en, this message translates to:
  /// **'Failed to update output volume.'**
  String get failedToUpdateOutputVolume;

  /// Shown when the available output devices cannot be retrieved.
  ///
  /// In en, this message translates to:
  /// **'Failed to get output devices.'**
  String get failedToGetOutputDevices;

  /// Shown when the currently selected output device cannot be retrieved.
  ///
  /// In en, this message translates to:
  /// **'Failed to get selected output device.'**
  String get failedToGetSelectedOutputDevice;

  /// Shown when changing the selected output device fails.
  ///
  /// In en, this message translates to:
  /// **'Failed to update output device.'**
  String get failedToUpdateOutputDevice;

  /// Shown when the current input volume cannot be retrieved.
  ///
  /// In en, this message translates to:
  /// **'Failed to get input volume.'**
  String get failedToGetInputVolume;

  /// Shown when updating the input volume fails.
  ///
  /// In en, this message translates to:
  /// **'Failed to update input volume.'**
  String get failedToUpdateInputVolume;

  /// Shown when the available input devices cannot be retrieved.
  ///
  /// In en, this message translates to:
  /// **'Failed to get input devices.'**
  String get failedToGetInputDevices;

  /// Shown when the currently selected input device cannot be retrieved.
  ///
  /// In en, this message translates to:
  /// **'Failed to get selected input device.'**
  String get failedToGetSelectedInputDevice;

  /// Shown when changing the selected input device fails.
  ///
  /// In en, this message translates to:
  /// **'Failed to update input device.'**
  String get failedToUpdateInputDevice;

  /// Shown when the current sound settings cannot be retrieved.
  ///
  /// In en, this message translates to:
  /// **'Failed to get sound settings.'**
  String get failedToGetSoundSettings;

  /// Shown when updating the sound settings fails.
  ///
  /// In en, this message translates to:
  /// **'Failed to update sound settings.'**
  String get failedToUpdateSoundSettings;

  /// No description provided for @languageEnglishUK.
  ///
  /// In en, this message translates to:
  /// **'English - UK'**
  String get languageEnglishUK;

  /// No description provided for @languageEnglishUS.
  ///
  /// In en, this message translates to:
  /// **'English - US'**
  String get languageEnglishUS;

  /// Shown when language settings initialization fails.
  ///
  /// In en, this message translates to:
  /// **'Failed to initialize language settings.'**
  String get failedToInitializeLanguage;

  /// Shown when the current system language cannot be retrieved.
  ///
  /// In en, this message translates to:
  /// **'Failed to retrieve system language settings.'**
  String get failedToGetLanguage;

  /// Shown when updating the system language fails.
  ///
  /// In en, this message translates to:
  /// **'Failed to update system language.'**
  String get failedToUpdateLanguage;

  /// No description provided for @brightness.
  ///
  /// In en, this message translates to:
  /// **'Brightness'**
  String get brightness;

  /// No description provided for @autoBrightness.
  ///
  /// In en, this message translates to:
  /// **'Auto Brightness'**
  String get autoBrightness;

  /// No description provided for @screenOffTime.
  ///
  /// In en, this message translates to:
  /// **'Screen Off Time'**
  String get screenOffTime;

  /// No description provided for @displaySettings.
  ///
  /// In en, this message translates to:
  /// **'Display'**
  String get displaySettings;

  /// No description provided for @screenOffTenSeconds.
  ///
  /// In en, this message translates to:
  /// **'10 seconds'**
  String get screenOffTenSeconds;

  /// No description provided for @screenOffThirtySeconds.
  ///
  /// In en, this message translates to:
  /// **'30 seconds'**
  String get screenOffThirtySeconds;

  /// No description provided for @screenOffOneMinute.
  ///
  /// In en, this message translates to:
  /// **'1 minute'**
  String get screenOffOneMinute;

  /// No description provided for @screenOffTwoMinutes.
  ///
  /// In en, this message translates to:
  /// **'2 minutes'**
  String get screenOffTwoMinutes;

  /// No description provided for @screenOffFiveMinutes.
  ///
  /// In en, this message translates to:
  /// **'5 minutes'**
  String get screenOffFiveMinutes;

  /// No description provided for @screenOffNever.
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get screenOffNever;

  /// No description provided for @failedToGetDisplaySettings.
  ///
  /// In en, this message translates to:
  /// **'Failed to retrieve display settings.'**
  String get failedToGetDisplaySettings;

  /// No description provided for @failedToUpdateBrightness.
  ///
  /// In en, this message translates to:
  /// **'Failed to update brightness.'**
  String get failedToUpdateBrightness;

  /// No description provided for @failedToUpdateAutoBrightness.
  ///
  /// In en, this message translates to:
  /// **'Failed to update auto brightness.'**
  String get failedToUpdateAutoBrightness;

  /// No description provided for @failedToUpdateScreenTimeout.
  ///
  /// In en, this message translates to:
  /// **'Failed to update screen off time.'**
  String get failedToUpdateScreenTimeout;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}

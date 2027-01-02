// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get settings => 'Settings';

  @override
  String get wireless => 'Wireless';

  @override
  String get wifi => 'WiFi';

  @override
  String get cellularData => 'Cellular data (LTE)';

  @override
  String get bluetooth => 'Bluetooth';

  @override
  String get display => 'Display';

  @override
  String get sound => 'Sound';

  @override
  String get system => 'System';

  @override
  String get timeAndDate => 'Time & Date';

  @override
  String get language => 'Language';

  @override
  String get battery => 'Battery';

  @override
  String get about => 'About';

  @override
  String get addWireless => 'Add wireless';

  @override
  String get manageWireless => 'Manage wireless';

  @override
  String get manageNetworks => 'Manage Networks';

  @override
  String get noInternetConnection => 'No Internet Connection';

  @override
  String get onToggle => 'ON';

  @override
  String get offToggle => 'OFF';

  @override
  String get myNetworks => 'My networks';

  @override
  String get availableNetworks => 'Available networks';

  @override
  String get joinNetworkTitle => 'Join Network';

  @override
  String joinNetwork(String networkName) {
    return 'Join $networkName';
  }

  @override
  String get hintName => 'Name';

  @override
  String get aboutNetwork => 'About the network';

  @override
  String get privateWirelessAddress => 'Private Wireless address';

  @override
  String get wirelessAddress => 'Wireless address';

  @override
  String get signalStrength => 'Signal strength';

  @override
  String get signalStrengthExcellent => 'EXCELLENT';

  @override
  String get signalStrengthGood => 'GOOD';

  @override
  String get signalStrengthFair => 'FAIR';

  @override
  String get signalStrengthWeak => 'WEAK';

  @override
  String get signalStrengthNone => 'NONE';

  @override
  String wifiSignalStrength(int strength) {
    return '$strength%';
  }

  @override
  String wifiSignalStrengthWithDbm(int strength, int dbm) {
    return '$strength% ($dbm dBm)';
  }

  @override
  String get speed => 'Speed';

  @override
  String wifiSpeed(int speed) {
    return '$speed Mb/s';
  }

  @override
  String wifiSpeedWithBand(int speed, String band) {
    return '$speed Mb/s ($band)';
  }

  @override
  String wifiFrequencyGHz(String frequency) {
    return '$frequency GHz';
  }

  @override
  String wifiFrequencyMHz(int frequency) {
    return '$frequency MHz';
  }

  @override
  String get autoJoin => 'Auto join';

  @override
  String get password => 'Password';

  @override
  String get lowDataMode => 'Low Data mode';

  @override
  String get ipv4Address => 'IPv4 Address';

  @override
  String get advanced => 'Advanced';

  @override
  String advancedMessage(String networkName) {
    return 'IP and DNS settings are available after you join $networkName. These details are assigned by the network when you connect.';
  }

  @override
  String get ipv6Address => 'IPv6 Address';

  @override
  String get configureIp => 'Configure IP';

  @override
  String get configureIpv6 => 'Configure IPv6';

  @override
  String get ipv6AddressLabel => 'IPv6 Address';

  @override
  String get ipv6PrefixLabel => 'Subnet Prefix';

  @override
  String get ipv6GatewayLabel => 'Router';

  @override
  String get ipv6PrefixRange => 'Subnet prefix must be between 1 and 128.';

  @override
  String get invalidIpv6Address => 'Enter a valid IPv6 address.';

  @override
  String get invalidIpv6Gateway => 'Enter a valid IPv6 gateway address.';

  @override
  String get dns => 'DNS';

  @override
  String get pleaseEnterAtLeastOneDnsServer =>
      'Please add at least one DNS server';

  @override
  String get invalidDnsServers => 'Enter valid DNS server addresses.';

  @override
  String get duplicateDnsServers =>
      'Duplicate DNS server addresses are not allowed.';

  @override
  String get configureDns => 'Configure DNS';

  @override
  String get automatic => 'Automatic';

  @override
  String get automaticDhcp => 'Automatic (DHCP)';

  @override
  String get manual => 'Manual';

  @override
  String get manualIp => 'Manual IP';

  @override
  String get none => 'None';

  @override
  String get staticTitle => 'Static';

  @override
  String get staticOption => 'Static';

  @override
  String get rotating => 'Rotating';

  @override
  String get ipAddressLabel => 'IP Address';

  @override
  String get ipAddressSettingsLabel => 'IP Settings';

  @override
  String get subnetMaskLabel => 'Subnet Mask';

  @override
  String get gatewayLabel => 'Gateway';

  @override
  String get routerLabel => 'Router';

  @override
  String get dnsServerLabel => 'DNS Server';

  @override
  String get serversLabel => 'Servers';

  @override
  String get off => 'Off';

  @override
  String get enterPassword => 'Enter password';

  @override
  String get networkName => 'Network name';

  @override
  String get security => 'Security';

  @override
  String get wep => 'WEP';

  @override
  String get wpaPersonal => 'WPA Personal';

  @override
  String get wpa2Personal => 'WPA2 Personal';

  @override
  String get wpa3Personal => 'WPA3 Personal';

  @override
  String get enhancedOpen => 'Enhanced Open';

  @override
  String get enterprise => 'Enterprise';

  @override
  String get fixed => 'Fixed';

  @override
  String get randomized => 'Randomized';

  @override
  String get connect => 'Connect';

  @override
  String get forget => 'Forget';

  @override
  String get noSavedNetwork => 'No saved networks';

  @override
  String get dnsServers => 'DNS Servers';

  @override
  String get searchDomains => 'Search Domains';

  @override
  String get addServer => 'Add server';

  @override
  String get addDomainsHintText => 'domain.com';

  @override
  String get invalidIpAddress => 'Enter a valid IPv4 address.';

  @override
  String get unspecifiedIpAddress => '0.0.0.0 is not a valid host IP address.';

  @override
  String get loopbackIpAddress =>
      'Loopback addresses (127.x.x.x) cannot be used.';

  @override
  String get multicastIpAddress =>
      'Multicast addresses cannot be assigned to a host.';

  @override
  String get invalidSubnetMask => 'Enter a valid subnet mask.';

  @override
  String get invalidSubnetPrefix => 'Enter a valid subnet prefix.';

  @override
  String get invalidSubnetPrefixRange =>
      'Subnet prefix must be between 1 and 30.';

  @override
  String get networkAddressNotAllowed =>
      'The IP address cannot be the network address.';

  @override
  String get broadcastAddressNotAllowed =>
      'The IP address cannot be the broadcast address.';

  @override
  String get invalidGateway => 'Enter a valid gateway address.';

  @override
  String get gatewayDifferentSubnet =>
      'The gateway must be in the same subnet as the IP address.';

  @override
  String get gatewaySameAsIp =>
      'The gateway cannot be the same as the IP address.';

  @override
  String get myDevices => 'My Devices';

  @override
  String get otherDevices => 'Other Devices';

  @override
  String get deviceName => 'Device name';

  @override
  String get editDeviceName => 'Edit device name';

  @override
  String get deviceType => 'Device type';

  @override
  String get deviceStatus => 'Status';

  @override
  String get connected => 'Connected';

  @override
  String get disonnected => 'Disconnected';

  @override
  String get disconnect => 'Disconnect';

  @override
  String get forgetDevice => 'Forget Device';

  @override
  String forgetDevicePrompt(String name) {
    return 'Forget “$name”?';
  }

  @override
  String get forgetDeviceDescription =>
      'This device will be removed from your saved Bluetooth devices.';

  @override
  String bluetoothPairingLostPrompt(String name) {
    return '“$name” forgot this pairing';
  }

  @override
  String get bluetoothPairingLostDescription =>
      'To connect again, forget it here too, then pair the two devices again.';

  @override
  String get connectionRequest => 'Connection request';

  @override
  String get enterCodeToConnect => 'Enter code to connect to';

  @override
  String get aboutDevice => 'About Device';

  @override
  String get refresh => 'Refresh';

  @override
  String get forgetNetwork => 'Forget network';

  @override
  String get connectAutomatically => 'Connect automatically';

  @override
  String get linkSpeed => 'Link speed';

  @override
  String get enterName => 'Enter Name';

  @override
  String get close => 'Close';

  @override
  String forgetWifiPrompt(String name) {
    return 'Forget Wifi Network “$name” ?';
  }

  @override
  String serverNumber(int number) {
    return 'Server $number';
  }

  @override
  String get advanceSettingsNotice =>
      'Advance settings available to view upon connecting device to the network';

  @override
  String get connectionCode => 'Connection code';

  @override
  String get mobileType => 'Mobile';

  @override
  String get cometType => 'comet';

  @override
  String get speakerType => 'Speaker';

  @override
  String get unknownType => 'Unknown';

  @override
  String get headphones => 'Headphones';

  @override
  String get computer => 'Computer';

  @override
  String get tv => 'TV';

  @override
  String get keyboardType => 'Keyboard';

  @override
  String get mouseType => 'Mouse';

  @override
  String get gamepadType => 'Gamepad';

  @override
  String get penType => 'Pen';

  @override
  String get cameraType => 'Camera';

  @override
  String get printerType => 'Printer';

  @override
  String get macAddress => 'MAC address';

  @override
  String get cancel => 'Cancel';

  @override
  String get pair => 'Pair';

  @override
  String get fieldRequired => 'This field is required';

  @override
  String get networkNameRequired => 'Network name is required';

  @override
  String get passwordRequired => 'Password is required';

  @override
  String get invalidWpaPassword =>
      'Password must be between 8 and 63 characters';

  @override
  String get invalidWepPassword =>
      'WEP key must be 5 or 13 characters (or 10/26 hex digits)';

  @override
  String get connectionFailed => 'Failed to connect to network';

  @override
  String connectionFailedWithNetwork(String networkName) {
    return 'Failed to connect to $networkName';
  }

  @override
  String get addNetworkFailed => 'Failed to add network';

  @override
  String addNetworkFailedWithNetwork(String networkName) {
    return 'Failed to add network $networkName';
  }

  @override
  String get saveSettingsFailed => 'Failed to save settings';

  @override
  String saveSettingsFailedWithNetwork(String networkName) {
    return 'Failed to save settings for $networkName';
  }

  @override
  String get forgetNetworkFailed => 'Failed to forget network';

  @override
  String forgetNetworkFailedWithNetwork(String networkName) {
    return 'Failed to forget $networkName';
  }

  @override
  String get deviceDiscoverable => 'Device discoverable';

  @override
  String get bluetoothConnectionFailed =>
      'Failed to connect to Bluetooth device';

  @override
  String bluetoothConnectionFailedWithName(String deviceName) {
    return 'Failed to connect to $deviceName';
  }

  @override
  String get bluetoothPairingFailed => 'Failed to pair with Bluetooth device';

  @override
  String bluetoothPairingFailedWithName(String deviceName) {
    return 'Failed to pair with $deviceName';
  }

  @override
  String bluetoothDisconnectFailedWithName(String deviceName) {
    return 'Failed to disconnect from $deviceName';
  }

  @override
  String bluetoothForgetFailedWithName(String deviceName) {
    return 'Failed to forget $deviceName';
  }

  @override
  String get bluetoothTurnOnFailed => 'Failed to turn on Bluetooth';

  @override
  String get bluetoothTurnOffFailed => 'Failed to turn off Bluetooth';

  @override
  String get bluetoothVisibilityFailed =>
      'Failed to change Bluetooth visibility';

  @override
  String get bluetoothRenameFailed => 'Failed to rename this device';

  @override
  String get bluetoothAdapter => 'Adapter';

  @override
  String get bluetoothAdapterSwitchFailed =>
      'Failed to switch Bluetooth adapter';

  @override
  String bluetoothAdapterBusy(String deviceName) {
    return 'Wait for $deviceName to finish connecting';
  }

  @override
  String get wifiAdapter => 'Adapter';

  @override
  String get wifiAdapterSwitchFailed => 'Failed to switch Wi-Fi adapter';

  @override
  String wifiAdapterBusy(String networkName) {
    return 'Wait for $networkName to finish connecting';
  }

  @override
  String get bluetoothSendTitle => 'Send via Bluetooth';

  @override
  String get bluetoothSendTurnOn => 'Turn on Bluetooth to send files';

  @override
  String get bluetoothSendNoFiles => 'There are no files to send';

  @override
  String bluetoothSendingTo(String deviceName) {
    return 'Sending to $deviceName';
  }

  @override
  String bluetoothSendFileOf(int current, int total) {
    return 'File $current of $total';
  }

  @override
  String get bluetoothSendUpNext => 'Up next';

  @override
  String bluetoothSendBytesOf(String sent, String total) {
    return '$sent of $total';
  }

  @override
  String bluetoothSendSpeed(String amount) {
    return '$amount/s';
  }

  @override
  String bluetoothSendSent(int sent, int total, String deviceName) {
    return 'Sent $sent of $total to $deviceName';
  }

  @override
  String bluetoothSendConnectFailed(String deviceName) {
    return 'Couldn\'t connect to $deviceName. Make sure its Bluetooth is on, or turn it off and on, then retry';
  }

  @override
  String bluetoothSendServiceStopped(String fileName) {
    return '$fileName wasn\'t sent: the Bluetooth service stopped';
  }

  @override
  String bluetoothSendFileFailed(String fileName) {
    return '$fileName wasn\'t sent: it was declined or the connection was lost';
  }

  @override
  String get done => 'Done';

  @override
  String get retry => 'Retry';

  @override
  String get deviceNameLimit => 'Device name cannot exceed 30 characters';

  @override
  String get unknownError => 'An unknown error occurred';

  @override
  String get autoTime => 'Auto time';

  @override
  String get timezone => 'Timezone';

  @override
  String get setTime => 'Set time';

  @override
  String get setDate => 'Set date';

  @override
  String get timeFormat => 'Time Format';

  @override
  String get dateFormat => 'Date Format';

  @override
  String get format12Hour => '12 hour clock';

  @override
  String get format24Hour => '24 hour clock';

  @override
  String get timezoneGmt => 'GMT (UTC 0)';

  @override
  String get timezoneIst => 'Kolkata (IST, UTC+5:30)';

  @override
  String get timezoneHst => 'Honolulu (HST, UTC-10:00)';

  @override
  String get timezoneAkdt => 'Anchorage (AKDT, UTC-08:00)';

  @override
  String get timezonePdt => 'Los Angeles (PDT, UTC-07:00)';

  @override
  String get timezoneMdt => 'Denever (MDT, UTC-06:00)';

  @override
  String get timezoneCdt => 'Chicago (CDT, UTC-05:00)';

  @override
  String get timezoneEdt => 'New York (EDT, UTC-04:00)';

  @override
  String get timezoneAdt => 'Halifax (ADT, UTC-03:00)';

  @override
  String get timezoneBrt => 'Sao Paulo (BRT, UTC-03:00)';

  @override
  String get timezoneCest => 'Paris (CEST, UTC+02:00)';

  @override
  String get timezoneEest => 'Helsinki (EEST, UTC+03:00)';

  @override
  String get timezoneGst => 'Dubai (GST, UTC+04:00)';

  @override
  String get timezoneIct => 'Bangkok (ICT, UTC+07:00)';

  @override
  String get timezoneCst => 'Shanghai (CST, UTC+08:00)';

  @override
  String get timezoneJst => 'Tokyo (JST, UTC+09:00)';

  @override
  String get timezoneAest => 'Sydney (AEST, UTC+10:00)';

  @override
  String get timezoneNzst => 'Auckland, (NZST, UTC+12:00)';

  @override
  String get dateFormatDmy => 'dd/MM/yyyy';

  @override
  String get dateFormatMdy => 'MM/dd/yy';

  @override
  String get dateFormatYmd => 'yyyy-MM-dd';

  @override
  String get dateFormatDmyShort => 'dd MMM yyyy';

  @override
  String get dateFormatDmyLong => 'dd MMMM yyyy';

  @override
  String get am => 'AM';

  @override
  String get pm => 'PM';

  @override
  String get failedToInitializeDateTime =>
      'Failed to initialize date and time settings.';

  @override
  String get failedToUpdateTime => 'Failed to update time.';

  @override
  String get failedToGetTimezone => 'Failed to get time zone.';

  @override
  String get failedToUpdateTimezone => 'Failed to update time zone.';

  @override
  String get failedToUpdateAutomaticTime => 'Failed to update automatic time.';

  @override
  String get failedToUpdateTimeFormat => 'Failed to update time format.';

  @override
  String get failedToGetAutomaticTime => 'Failed to get automatic time status.';

  @override
  String get failedToGetSystemTime => 'Failed to get system time.';

  @override
  String get failedToGetTimeFormat => 'Failed to get time format.';

  @override
  String get somethingWentWrong => 'Something went wrong.';

  @override
  String get batterySaver => 'Battery saver';

  @override
  String get usage => 'USAGE';

  @override
  String get untilFull => 'until full';

  @override
  String get left => 'left';

  @override
  String get batteryStatus => 'Status';

  @override
  String get charging => 'Charging';

  @override
  String get discharging => 'Discharging';

  @override
  String get fullCharged => 'Fully charged';

  @override
  String get empty => 'Empty';

  @override
  String get unknown => 'Unknown';

  @override
  String get pendingCharge => 'Pending charge';

  @override
  String get pendingDischarge => 'Pending discharge';

  @override
  String get high => 'High';

  @override
  String get normal => 'Normal';

  @override
  String batteryPercentage(int percentage) {
    return '$percentage%';
  }

  @override
  String batteryHours(int count) {
    return '${count}h';
  }

  @override
  String batteryMinutes(int count) {
    return '${count}m';
  }

  @override
  String batteryTimeRemaining(String time) {
    return '$time left';
  }

  @override
  String batteryTimeUntilFull(String time) {
    return '$time until full';
  }

  @override
  String get failedToInitializeBattery =>
      'Failed to initialize battery service.';

  @override
  String get failedToGetBatteryInfo => 'Failed to get battery information.';

  @override
  String get failedToUpdateBatteryMode => 'Failed to update battery mode.';

  @override
  String get failedToGetBatteryMode => 'Failed to get battery mode.';

  @override
  String get failedToGetAvailableBatteryModes =>
      'Failed to get available battery modes.';

  @override
  String get failedToInitializeBatteryEvents =>
      'Failed to initialize battery event listener.';

  @override
  String get id => 'ID';

  @override
  String get osVersion => 'OS Version';

  @override
  String get build => 'Build';

  @override
  String get serialNumber => 'Serial number';

  @override
  String get wirelessMac => 'Wireless MAC';

  @override
  String get copiedToClipboard => 'Copied to clipboard';

  @override
  String get hostname => 'Hostname';

  @override
  String get model => 'Model';

  @override
  String get manufacturer => 'Manufacturer';

  @override
  String get operatingSystem => 'Operating system';

  @override
  String get supportUntil => 'Support until';

  @override
  String get kernel => 'Kernel';

  @override
  String get kernelBuild => 'Kernel build';

  @override
  String get firmwareVersion => 'Firmware version';

  @override
  String get firmwareVendor => 'Firmware vendor';

  @override
  String get firmwareDate => 'Firmware date';

  @override
  String get machineId => 'Machine ID';

  @override
  String get bootId => 'Boot ID';

  @override
  String get osWebsite => 'OS website';

  @override
  String get deviceNameCannotBeEmpty => 'Device name cannot be empty';

  @override
  String get deviceNameMaxLength =>
      'Device name must be less than 64 characters';

  @override
  String get hostnameMaxLength => 'Hostname must be less than 64 characters';

  @override
  String get hostnameDotError =>
      'Hostname parts cannot start or end with a dot';

  @override
  String get invalidHostname => 'Invalid hostname';

  @override
  String get hostnameHyphenError =>
      'Hostname parts cannot start or end with a hyphen';

  @override
  String get hostnameCharactersError =>
      'Only letters, numbers and hyphens are allowed';

  @override
  String get failedToGetAboutDetails =>
      'Failed to retrieve system information.';

  @override
  String get failedToUpdateDeviceName => 'Failed to update device name.';

  @override
  String get failedToUpdateHostname => 'Failed to update hostname.';

  @override
  String get output => 'Output';

  @override
  String get input => 'Input';

  @override
  String get device => 'Device';

  @override
  String get launcher => 'Launcher';

  @override
  String get hapticFeedback => 'Haptic Feedback';

  @override
  String get notification => 'Notification Sound';

  @override
  String get outputDevice => 'Output Device';

  @override
  String get inputDevice => 'Input Device';

  @override
  String get noInputDevices => 'No Input Devices';

  @override
  String get noOutputDevices => 'No Output Devices';

  @override
  String volumePercentage(int percentage) {
    return '$percentage %';
  }

  @override
  String notificationSoundName(String name) {
    return '$name';
  }

  @override
  String get failedToInitializeSound => 'Failed to initialize sound settings.';

  @override
  String get failedToGetOutputVolume => 'Failed to get output volume.';

  @override
  String get failedToUpdateOutputVolume => 'Failed to update output volume.';

  @override
  String get failedToGetOutputDevices => 'Failed to get output devices.';

  @override
  String get failedToGetSelectedOutputDevice =>
      'Failed to get selected output device.';

  @override
  String get failedToUpdateOutputDevice => 'Failed to update output device.';

  @override
  String get failedToGetInputVolume => 'Failed to get input volume.';

  @override
  String get failedToUpdateInputVolume => 'Failed to update input volume.';

  @override
  String get failedToGetInputDevices => 'Failed to get input devices.';

  @override
  String get failedToGetSelectedInputDevice =>
      'Failed to get selected input device.';

  @override
  String get failedToUpdateInputDevice => 'Failed to update input device.';

  @override
  String get failedToGetSoundSettings => 'Failed to get sound settings.';

  @override
  String get failedToUpdateSoundSettings => 'Failed to update sound settings.';

  @override
  String get languageEnglishUK => 'English - UK';

  @override
  String get languageEnglishUS => 'English - US';

  @override
  String get failedToInitializeLanguage =>
      'Failed to initialize language settings.';

  @override
  String get failedToGetLanguage =>
      'Failed to retrieve system language settings.';

  @override
  String get failedToUpdateLanguage => 'Failed to update system language.';

  @override
  String get brightness => 'Brightness';

  @override
  String get autoBrightness => 'Auto Brightness';

  @override
  String get screenOffTime => 'Screen Off Time';

  @override
  String get displaySettings => 'Display';

  @override
  String get screenOffTenSeconds => '10 seconds';

  @override
  String get screenOffThirtySeconds => '30 seconds';

  @override
  String get screenOffOneMinute => '1 minute';

  @override
  String get screenOffTwoMinutes => '2 minutes';

  @override
  String get screenOffFiveMinutes => '5 minutes';

  @override
  String get screenOffNever => 'Never';

  @override
  String get failedToGetDisplaySettings =>
      'Failed to retrieve display settings.';

  @override
  String get failedToUpdateBrightness => 'Failed to update brightness.';

  @override
  String get failedToUpdateAutoBrightness =>
      'Failed to update auto brightness.';

  @override
  String get failedToUpdateScreenTimeout => 'Failed to update screen off time.';
}

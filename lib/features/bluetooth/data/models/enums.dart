import 'package:mechanix_settings/core/constants/icons.dart';

enum BluetoothDeviceType {
  speaker,
  headphones,
  mobile,
  computer,
  tv,
  keyboard,
  mouse,
  gamepad,
  pen,
  camera,
  printer,
  unknown,
}

extension BluetoothDeviceTypeExtension on BluetoothDeviceType {
  String get icon {
    return switch (this) {
      BluetoothDeviceType.mobile => SettingIcons.mobile,
      BluetoothDeviceType.computer => SettingIcons.monitor,
      BluetoothDeviceType.headphones => SettingIcons.headphone,
      BluetoothDeviceType.speaker => SettingIcons.speaker,
      BluetoothDeviceType.tv => SettingIcons.television,
      BluetoothDeviceType.keyboard => SettingIcons.keyboard,
      BluetoothDeviceType.mouse => SettingIcons.mouse,
      BluetoothDeviceType.gamepad => SettingIcons.gamepad,
      BluetoothDeviceType.pen => SettingIcons.pen,
      BluetoothDeviceType.camera => SettingIcons.camera,
      BluetoothDeviceType.printer => SettingIcons.printer,
      BluetoothDeviceType.unknown => SettingIcons.devices,
    };
  }
}

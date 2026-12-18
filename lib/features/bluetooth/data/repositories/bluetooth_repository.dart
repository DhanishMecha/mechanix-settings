import 'package:mechanix_settings/features/bluetooth/data/models/bluetooth_adapter.dart';
import 'package:mechanix_settings/features/bluetooth/data/models/bluetooth_device.dart';

abstract class BluetoothRepository {
  Stream<bool> get powerStream;

  Stream<bool> get discoverableStream;

  Stream<bool> get scanningStream;

  Stream<List<BluetoothDevice>> get devicesStream;

  Stream<String> get localNameStream;

  Stream<List<BluetoothAdapter>> get adaptersStream;

  Future<void> init();

  Future<bool> isBluetoothEnabled();

  Future<bool> isDiscoverable();

  Future<bool> togglePower(bool enable);

  Future<void> startDiscovery();

  Future<void> stopDiscovery();

  Future<List<BluetoothDevice>> getPairedDevices();

  Future<void> pairDevice(String address);

  Future<void> connectToDevice(String address);

  Future<void> disconnectFromDevice(String address);

  Future<void> forgetDevice(String address);

  Future<String> getLocalDeviceName();

  Future<void> updateLocalDeviceName(String name);

  Future<void> setDiscoverable(bool discoverable);

  /// Works through the adapter with [address] from now on, until the app
  /// closes. Wait for one switch to finish before asking for the next.
  Future<void> useAdapter(String address);

  Future<void> close();
}

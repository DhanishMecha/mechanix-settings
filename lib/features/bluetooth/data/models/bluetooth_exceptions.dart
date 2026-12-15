class BluetoothPairingCancelledException implements Exception {
  const BluetoothPairingCancelledException();

  @override
  String toString() => 'BluetoothPairingCancelledException';
}

/// Connecting failed because the other device no longer has the pairing key:
/// it was forgotten on that side, so the two must pair again.
class BluetoothKeyMissingException implements Exception {
  const BluetoothKeyMissingException();

  @override
  String toString() => 'BluetoothKeyMissingException';
}

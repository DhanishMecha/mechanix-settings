import 'package:dbus/dbus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mechanix_settings/features/wireless/data/models/enums.dart';
import 'package:mechanix_settings/features/wireless/data/utils/network_connection_builder.dart';

void main() {
  test('an enterprise network cannot be set up here', () {
    final connection = <String, Map<String, DBusValue>>{};

    expect(
      () => NetworkConnectionBuilder.applySecuritySettings(
        connection: connection,
        security: WirelessSecurity.enterprise,
        password: 'secret',
      ),
      throwsUnsupportedError,
    );
    expect(connection, isEmpty);
  });
}

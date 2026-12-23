import 'package:flutter_test/flutter_test.dart';
import 'package:mechanix_settings/features/wireless/data/models/enums.dart';
import 'package:mechanix_settings/features/wireless/data/utils/wifi_password_validator.dart';
import 'package:mechanix_settings/l10n/app_localizations_en.dart';

void main() {
  final l10n = AppLocalizationsEn();

  for (final security in [
    WirelessSecurity.wpaPersonal,
    WirelessSecurity.wpa2Personal,
    WirelessSecurity.wpa3Personal,
  ]) {
    group('${security.name} passwords follow the WPA rules', () {
      test('8–63 characters are valid', () {
        expect(WifiPasswordValidator.isValid('12345678', security), isTrue);
        expect(
          WifiPasswordValidator.getErrorMessage('12345678', security, l10n),
          isNull,
        );
      });

      test('a short password gets the WPA error', () {
        expect(WifiPasswordValidator.isValid('1234567', security), isFalse);
        expect(
          WifiPasswordValidator.getErrorMessage('1234567', security, l10n),
          l10n.invalidWpaPassword,
        );
      });
    });
  }
}

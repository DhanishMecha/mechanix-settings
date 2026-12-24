import 'package:flutter_test/flutter_test.dart';
import 'package:mechanix_settings/features/wireless/data/utils/network_manager_utils.dart';

void main() {
  group('captivePortalUrl', () {
    final checkUri = Uri.parse('http://check.example/status');

    String urlFor(String? location) =>
        NetworkManagerUtils.captivePortalUrl(checkUri, location).toString();

    test('opens the web page the network redirects to', () {
      for (final url in [
        'http://portal.example/login?id=1',
        'https://portal.example/login',
        'http://192.168.1.1:8080/',
      ]) {
        expect(urlFor(url), url);
      }
    });

    test('resolves a relative redirect', () {
      expect(urlFor('/login'), 'http://check.example/login');
      expect(urlFor('//portal.example/login'), 'http://portal.example/login');
    });

    test('opens the check page when there is no usable redirect', () {
      for (final location in [null, '', 'http://[bad', 'http:']) {
        expect(urlFor(location), checkUri.toString(), reason: '$location');
      }
    });

    test('never opens anything but a web page', () {
      for (final location in [
        'file:///etc/passwd',
        'FILE:///etc/passwd',
        'ssh://portal.example',
        'tel:12345',
        'javascript:alert(1)',
        'someapp://open',
      ]) {
        expect(urlFor(location), checkUri.toString(), reason: location);
      }
    });
  });
}

import 'package:flutter_application_1/core/routing/initial_location.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('initialLocationFrom', () {
    test('web hash deep link is restored', () {
      expect(
        initialLocationFrom(Uri.parse('http://host/#/portal/mine/tons-out')),
        '/portal/mine/tons-out',
      );
    });

    test('bare web origin falls through to the router default', () {
      expect(initialLocationFrom(Uri.parse('http://host/')), isNull);
    });

    test('Windows working directory is not a route', () {
      expect(
        initialLocationFrom(Uri.parse(
          'file:///C:/Users/Somebody%20Someone/Music/SHOWME!/MineLink-M3/'
          'release/MineLink-M3-Windows-2026-10-17/',
        )),
        isNull,
      );
    });

    test('Android working directory is not a route', () {
      expect(initialLocationFrom(Uri.parse('file:///')), isNull);
    });

    // minelink.org/app/ (2026-12-14). The web build is served from a
    // sub-folder, so the folder is in the PATH while the route is in the
    // fragment. Reading the folder as a route sent every fresh sign-in to
    // `#/login?from=/app` and then to "That page is not here".
    test('the deployment folder of a sub-path web build is not a route', () {
      expect(initialLocationFrom(Uri.parse('https://minelink.org/app/')),
          isNull);
    });

    test('the index file of a sub-path web build is not a route', () {
      expect(
        initialLocationFrom(Uri.parse('https://minelink.org/app/index.html')),
        isNull,
      );
    });

    test('a hash deep link under a sub-path is still restored', () {
      expect(
        initialLocationFrom(
            Uri.parse('https://minelink.org/app/#/portal/mine/tons-out')),
        '/portal/mine/tons-out',
      );
    });

    test('a path-strategy deep link is still restored', () {
      expect(initialLocationFrom(Uri.parse('http://host/portal/mine?x=1')),
          '/portal/mine?x=1');
    });
  });
}

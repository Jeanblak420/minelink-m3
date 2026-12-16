// `/companies/*` and `/employees/*` had no menu entry and no guard: any
// signed-in user could type their way into the company registry or another
// company's staff grid (Phase 8, 2026-12-14). The router now asks
// [directoryRouteGate]. The pure function is tested here, and a source check
// pins that the router really asks it, since the redirect closure cannot run
// without a live Supabase (see app_access_gates_test.dart for why).
import 'dart:io';

import 'package:flutter_application_1/core/routing/app_access_gates.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const directory = [
    '/companies/buyer',
    '/companies/transporter/co-1/details',
    '/employees/co-1',
    '/employees/co-1/emp-9/details',
  ];

  for (final path in directory) {
    test('a non-admin is sent home from $path', () {
      expect(directoryRouteGate(path: path, isPlatformAdmin: false), '/home');
    });
    test('a platform admin reaches $path', () {
      expect(directoryRouteGate(path: path, isPlatformAdmin: true), isNull);
    });
  }

  test('portal routes and look-alikes are not caught', () {
    for (final path in const [
      '/home',
      '/portal/mine/employees',
      '/portal/buyer/employees/emp-1',
      '/company-profile',
      '/companies',
    ]) {
      expect(directoryRouteGate(path: path, isPlatformAdmin: false), isNull,
          reason: path);
    }
  });

  test('the router asks the gate', () {
    final src = File('lib/core/routing/app_router.dart').readAsStringSync();
    expect(src, contains('directoryRouteGate('));
  });
}

// The profile's "Company information" header reads "· reference is read-only",
// and until 2026-12-14 the reference was nowhere on the page: `Company` never
// read `reg_ref`, so the one value that header describes had been dropped on
// the way in (Phase 8). These pin both halves: the model carries it in and
// never sends it back, and the screen shows it.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:flutter_application_1/core/theme/app_theme.dart';
import 'package:flutter_application_1/features/company/models/company_model.dart';
import 'package:flutter_application_1/features/profile/screens/profile_screen.dart';

import '../../fixtures/screen_fixtures.dart';

void main() {
  group('the model', () {
    final json = {
      'id': 'c1',
      'user_id': 'u1',
      'company_name': 'Walk Buyer',
      'whatsapp_number': '+27000000000',
      'org_type': 'buyer',
      'created_at': '2026-12-14T08:00:00Z',
      'reg_ref': 'WAL003',
    };

    test('reads reg_ref', () {
      expect(Company.fromJson(json).regRef, 'WAL003');
    });

    test('never writes it back: it is issued, not edited', () {
      expect(Company.fromJson(json).toJson().containsKey('reg_ref'), isFalse);
    });

    test('copyWith keeps it', () {
      expect(Company.fromJson(json).copyWith(companyName: 'X').regRef,
          'WAL003');
    });
  });

  group('the screen', () {
    setUpAll(() async {
      SharedPreferences.setMockInitialValues({});
      await Supabase.initialize(
          url: 'http://localhost:54321', anonKey: 'profile-reference');
    });

    testWidgets('shows the company reference, read-only', (tester) async {
      tester.view.physicalSize = const Size(1280, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: companyScopeOverrides(),
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(body: ProfileScreen()),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 400));

      final field = find.byKey(const ValueKey('profile-company-reference'));
      expect(field, findsOneWidget);
      expect(
          find.descendant(of: field, matching: find.text('ROA001')),
          findsOneWidget);
      final input = tester.widget<TextField>(
          find.descendant(of: field, matching: find.byType(TextField)));
      expect(input.readOnly, isTrue);
      expect(input.enabled, isFalse);
    });
  });
}

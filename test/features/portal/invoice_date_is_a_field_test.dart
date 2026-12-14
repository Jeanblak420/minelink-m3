// Shared review F25 (2026-12-14): the Record invoice dialog took its date
// from an OutlinedButton reading "Invoice date: 14 Dec 2026" — a button in a
// form of fields, with its label baked into its value. Every other date in a
// form (fuel costs, maintenance) is an InputDecorator field with a floating
// label and a calendar suffix. Now this one is too.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/core/theme/app_theme.dart';
import 'package:flutter_application_1/features/auth/models/user_type.dart';
import 'package:flutter_application_1/features/portal/screens/buyer_loads_value_screen.dart';

import '../../fixtures/console_capture_fixtures.dart';
import '../../fixtures/portal_capture_fixtures.dart';
import '../../fixtures/screen_fixtures.dart';
import '../../test_helpers/test_supabase.dart';
import '../../test_helpers/frozen_clock.dart';

void main() {
  setUpAll(() async {
    freezeCaptureClock();
    await ensureTestSupabaseInitialized();
  });

  testWidgets('the invoice date is a labelled field, not a button',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        ...companyScopeOverrides(orgType: OrgType.buyer),
        ...consoleCaptureOverrides(),
        ...portalCaptureOverrides(),
      ],
      child: MaterialApp(
        theme: AppTheme.darkTheme,
        home: const Scaffold(body: BuyerLoadsValueScreen()),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Invoice').first);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Record invoice'), findsOneWidget);
    expect(find.byType(OutlinedButton), findsNothing);
    final field = find.byWidgetPredicate((w) =>
        w is InputDecorator && w.decoration.labelText == 'Invoice date');
    expect(field, findsOneWidget);
  });
}

// Phase 3, Driver app task — the reviewer's findings (report_driver.md),
// each pinned here as it is fixed. Same harness as
// driver_week_figures_name_their_basis_test.dart: real fonts, the capture
// fixtures, a frozen clock.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:flutter_application_1/core/design/components/ml_components.dart';
import 'package:flutter_application_1/core/theme/app_theme.dart';
import 'package:flutter_application_1/features/auth/models/user_type.dart';
import 'package:flutter_application_1/features/portal/screens/driver_app_screen.dart';

import '../../fixtures/portal_capture_fixtures.dart';
import '../../fixtures/screen_fixtures.dart';
import '../../test_helpers/real_fonts.dart';
import '../../test_helpers/frozen_clock.dart';

void main() {
  setUpAll(() async {
    freezeCaptureClock();
    await loadRealFonts();
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'http://localhost:54321',
      anonKey: 'driver-app-design-pass-test',
    );
  });

  Future<void> pumpDriver(WidgetTester tester,
      {double width = 412, double textScale = 1.0}) async {
    tester.view.physicalSize = Size(width, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        ...companyScopeOverrides(
            role: UserRole.driver, orgType: OrgType.transporter),
        ...portalCaptureOverrides(),
      ],
      child: MaterialApp(
        theme: AppTheme.darkTheme,
        home: MediaQuery(
          data: MediaQueryData(
            size: Size(width, 2600),
            textScaler: TextScaler.linear(textScale),
          ),
          child: const Scaffold(body: DriverAppScreen()),
        ),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  // #1 — the tab headers were a bold SANS title beside a decorative icon
  // well, while every other page in the product opens with MlPageHeader's
  // editorial title.
  testWidgets('the driver tabs open with the editorial page title',
      (tester) async {
    await pumpDriver(tester);
    final title = tester.widget<Text>(find.text('Dashboard').first);
    expect(title.style?.fontFamily, MlTokens.fontSerif,
        reason: '"Dashboard" is not in the editorial face');
    expect(
        find.ancestor(
            of: find.text('Dashboard').first,
            matching: find.byType(MlPageHeader)),
        findsOneWidget);
  });
}

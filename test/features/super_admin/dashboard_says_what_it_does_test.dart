// The platform dashboard carried three controls that said one thing and did
// another (Phase 8, from the retired v1.0 checklists, 2026-12-14):
//
//   * "Export report" — a quick action drawn and wired to nothing: the nav id
//     `export` resolved to no route and the tap was swallowed.
//   * "Export snapshot" — a section link that exported nothing and opened the
//     organization list.
//   * "oldest first, ordered by criticality" — a subtitle over cards that are
//     one per inbox and carry no dates, so no order could be kept.
//
// The export is proven the way an admin meets it: tap the button on the real
// screen and read what reaches the platform share sheet.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:flutter_application_1/core/theme/app_theme.dart';
import 'package:flutter_application_1/features/super_admin/data/models/company_monthly_ops_stats.dart';
import 'package:flutter_application_1/features/super_admin/screens/super_admin_dashboard_v2_screen.dart';
import 'package:flutter_application_1/features/super_admin/utils/super_admin_insights_export.dart';

import '../../fixtures/console_capture_fixtures.dart';
import '../../fixtures/console_tail_fixtures.dart';
import '../../fixtures/portal_capture_fixtures.dart';
import '../../fixtures/screen_fixtures.dart';
import '../../test_helpers/frozen_clock.dart';

const _share = MethodChannel('dev.fluttercommunity.plus/share');

void main() {
  CompanyMonthlyOpsStats co(String name, String type) => CompanyMonthlyOpsStats(
        companyId: 'id-$name',
        companyName: name,
        orgType: type,
        fleetVehicles: 0,
        drivers: 0,
        employees: 1,
        routesDistinct: 1,
        trips: 2,
        loadsCount: 2,
        tonsMoved: 61.5,
        completedWaybills: 2,
        pendingWaybills: 0,
      );

  test('the CSV has one row per company and quotes a comma in a name', () {
    final csv = orgCompaniesCsv([
      co('Iron Hills', 'mineSupplier'),
      co('Acme Steel, Ltd', 'buyer'),
      co('Roadhaul', 'transporter'),
    ]);
    final lines = csv.split('\n');
    expect(lines, hasLength(4));
    expect(lines.first, startsWith('company_id,company_name,org_type'));
    expect(lines[2], contains('"Acme Steel, Ltd",buyer'));
    expect(lines[3], contains(',61.50,'));
  });

  group('on the screen', () {
    setUpAll(() async {
      freezeCaptureClock();
      SharedPreferences.setMockInitialValues({});
      await Supabase.initialize(
          url: 'http://localhost:54321', anonKey: 'dashboard-says');
    });

    Future<void> pump(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1600, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          ...companyScopeOverrides(),
          // The render suite's console set, in its order.
          ...consoleCaptureOverrides(),
          ...portalCaptureOverrides(),
          ...consoleTailOverrides(),
          ...consoleLastOverrides(),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(body: SuperAdminDashboardV2Screen()),
        ),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
    }

    testWidgets('"Export report" hands a CSV of every company to the share sheet',
        (tester) async {
      final calls = <Map<Object?, Object?>>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(_share,
          (call) async {
        calls.add(call.arguments as Map<Object?, Object?>);
        return 'dev.fluttercommunity.plus/share/unavailable';
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(_share, null));

      await pump(tester);
      final button = find.text('Export report');
      expect(button, findsOneWidget,
          reason: 'the quick action is not on the screen, so this proves nothing');
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(calls, hasLength(1),
          reason: 'the button was tapped and nothing was shared — it is '
              'decoration again');
      final text = calls.single['text'] as String;
      expect(text.split('\n').first, startsWith('company_id,company_name'));
      expect(text.split('\n').length, greaterThan(1),
          reason: 'a report with a header and no companies');
      expect(calls.single['subject'], contains('All organizations'));
    });

    testWidgets('no control promises what it does not do', (tester) async {
      await pump(tester);
      // The section head draws its link as "<label> →", so match on
      // containment — an exact finder passes whether the label is there or
      // not, which is how the first draft of this test missed its sabotage.
      expect(find.textContaining('All organizations', findRichText: true),
          findsWidgets,
          reason: 'the registry link is not on screen, so its absence of the '
              'old label proves nothing');
      expect(find.textContaining('Export snapshot', findRichText: true),
          findsNothing);
      expect(find.textContaining('ordered by criticality'), findsNothing);
      expect(find.textContaining('oldest first'), findsNothing);
    });
  });
}

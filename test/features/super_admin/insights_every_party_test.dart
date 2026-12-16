// Buyers and mines/suppliers moved onto the v2 insights overview on
// 2026-12-14 (Jean: "move to new please"), retiring the v1
// `SuperAdminOrgInsightsScreen`. One load has a mine, a buyer and a
// transporter, so the same weighbridge row counts once on each overview —
// attributed by a DIFFERENT column each time. These pin that attribution, and
// that the transporter-only measures (fleet, drivers, utilisation) do not
// appear on a party that has no fleet as a row of zeros.
//
// They replace `org_insights_figures_test.dart`, which pinned three figures on
// the retired screen. Its "1 routes" lesson carries over (the meta line uses
// `mlCount`), and so does its rule that a measure with nothing behind it is not
// drawn as a measurement.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:flutter_application_1/core/theme/app_theme.dart';
import 'package:flutter_application_1/features/portal/models/raw_recon_row.dart';
import 'package:flutter_application_1/features/super_admin/data/models/company_monthly_ops_stats.dart';
import 'package:flutter_application_1/features/super_admin/screens/transporters_overview_v2_screen.dart';

import '../../fixtures/console_capture_fixtures.dart';
import '../../fixtures/portal_capture_fixtures.dart';
import '../../fixtures/screen_fixtures.dart';
import '../../test_helpers/real_fonts.dart';
import '../../test_helpers/frozen_clock.dart';

void main() {
  final now = DateTime(2026, 8, 20, 12);

  CompanyMonthlyOpsStats company(String name, String orgType,
          {double tons = 0, int trips = 0, int routes = 0, int fleet = 0}) =>
      CompanyMonthlyOpsStats(
        companyId: 'id-$name',
        companyName: name,
        orgType: orgType,
        fleetVehicles: fleet,
        drivers: 0,
        employees: 3,
        routesDistinct: routes,
        trips: trips,
        loadsCount: trips,
        tonsMoved: tons,
        completedWaybills: trips,
        pendingWaybills: 0,
      );

  MonthlyInsightsBundle bundle(String orgType, List<CompanyMonthlyOpsStats> cs) =>
      MonthlyInsightsBundle(
        companies: cs,
        aggregate: OrgTypeAggregateStats(
          orgType: orgType,
          companyCount: cs.length,
          activeTripsApprox: 0,
          fleetVehiclesTotal: cs.fold(0, (s, c) => s + c.fleetVehicles),
          tonsMoved: cs.fold<double>(0, (s, c) => s + c.tonsMoved),
          transactionsTotal: 0,
          completedWaybills: 0,
          pendingWaybills: 0,
        ),
      );

  // One load: hauled by Roadhaul, from Iron Hills, for Acme Steel.
  RawReconRow load(int day, double net) => RawReconRow(
        tripId: 'trip-$day',
        tripDate: DateTime(2026, 8, day, 9),
        transporterName: 'Roadhaul',
        sourceName: 'Iron Hills',
        customerName: 'Acme Steel',
        truckReg: 'ABC-$day',
        netMass: net,
        tripStatus: 'completed',
        podPhotoPath: 'pod/$day.jpg',
      );

  // All inside the first 15 days: a card's tempo strip covers days 1-15.
  final rows = [load(3, 30), load(4, 32), load(12, 28)];

  group('attribution follows the party', () {
    test('the buyer overview reads the CUSTOMER column', () {
      final d = TransportersOverviewMapper.build(
        bundle: bundle('buyer', [
          company('Acme Steel', 'buyer', tons: 90, trips: 3, routes: 1),
          company('Quiet Buyer', 'buyer', routes: 2),
        ]),
        rows: rows,
        now: now,
        party: InsightsParty.buyer,
      );
      final acme = d.transporters.firstWhere((r) => r.name == 'Acme Steel');
      // Attributed by customer name: the card's tempo carries its own loads.
      expect(acme.tempo.fold<double>(0, (s, v) => s + v), 90);
      expect(acme.lastActive, isNotNull);
      final quiet = d.transporters.firstWhere((r) => r.name == 'Quiet Buyer');
      expect(quiet.lastActive, isNull,
          reason: 'Quiet Buyer has no rows; attributing by the transporter '
              'column would have handed it nothing either, but attributing by '
              'any wrong column hands Acme nothing — see the tempo above');
    });

    test('the mine overview reads the SOURCE column', () {
      final d = TransportersOverviewMapper.build(
        bundle: bundle('mineSupplier', [
          company('Iron Hills', 'mineSupplier', tons: 90, trips: 3, routes: 1),
        ]),
        rows: rows,
        now: now,
        party: InsightsParty.mineSupplier,
      );
      expect(
          d.transporters.single.tempo.fold<double>(0, (s, v) => s + v), 90);
    });

    test('the transporter overview is unchanged by default', () {
      final d = TransportersOverviewMapper.build(
        bundle: bundle('transporter', [
          company('Roadhaul', 'transporter', tons: 90, trips: 3, fleet: 4),
        ]),
        rows: rows,
        now: now,
      );
      expect(d.listTitle, 'Top transporters');
      expect(d.fleet.title, 'Fleet distribution');
      expect(d.transporters.single.meta, isNull);
      expect(d.transporters.single.meters.first.label, 'Utilisation');
    });
  });

  group('no fleet means no fleet columns', () {
    final d = TransportersOverviewMapper.build(
      bundle: bundle('buyer', [
        company('Acme Steel', 'buyer', tons: 90, trips: 3, routes: 1),
        company('Quiet Buyer', 'buyer', routes: 2),
      ]),
      rows: rows,
      now: now,
      party: InsightsParty.buyer,
    );

    test('the card says what a buyer has, singular where singular', () {
      final meta = d.transporters.firstWhere((r) => r.name == 'Acme Steel').meta!;
      expect(meta, contains('1 route'));
      expect(meta.join(' '), isNot(contains('driver')));
      expect(meta.join(' '), isNot(contains('fleet')));
    });

    test('the donut splits tonnage, and its centre counts who moved', () {
      expect(d.fleet.title, 'Tonnage split');
      expect(d.fleet.centreCaption, 'ACTIVE');
      expect(d.fleet.slices.single.label, 'Acme Steel');
      expect(d.fleet.slices.single.count, 90);
      expect(d.fleet.utilisedPercent, 50, reason: '1 of 2 buyers moved');
    });

    test('utilisation gives way to PoD coverage', () {
      final acme = d.transporters.firstWhere((r) => r.name == 'Acme Steel');
      expect(acme.meters.map((m) => m.label), isNot(contains('Utilisation')));
      expect(acme.meters.first.label, 'PoD coverage');
      expect(acme.meters.first.percent, 100);
    });

    test('with nothing delivered, PoD coverage is absent, not 0%', () {
      final quiet = d.transporters.firstWhere((r) => r.name == 'Quiet Buyer');
      expect(quiet.meters.map((m) => m.label), isNot(contains('PoD coverage')));
    });

    test('an idle buyer is flagged by its routes, not its (absent) fleet', () {
      expect(
        d.alerts.map((a) => a.title),
        contains('Quiet Buyer has run no trips'),
      );
    });

    test('the headings name the party', () {
      expect(d.listTitle, 'Top buyers');
      expect(d.emptyListText, 'No buyer activity this month');
      expect(d.trend.stats.map((s) => s.label), contains('Buyers'));
      expect(d.trend.stats.map((s) => s.label),
          isNot(contains('Fleet on file')));
    });
  });

  group('the screen renders for every party', () {
    setUpAll(() async {
      freezeCaptureClock();
      await loadRealFonts();
      SharedPreferences.setMockInitialValues({});
      await Supabase.initialize(
        url: 'http://localhost:54321',
        anonKey: 'insights-every-party',
      );
    });

    for (final (party, title) in [
      (InsightsParty.buyer, 'Top buyers'),
      (InsightsParty.mineSupplier, 'Top mines & suppliers'),
      (InsightsParty.transporter, 'Top transporters'),
    ]) {
      testWidgets('${party.wire} renders the v2 overview', (tester) async {
        tester.view.physicalSize = const Size(1600, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(ProviderScope(
          overrides: [
            ...companyScopeOverrides(),
            ...consoleCaptureOverrides(),
            ...portalCaptureOverrides(),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: Scaffold(body: TransportersOverviewV2Screen(party: party)),
          ),
        ));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        expect(tester.takeException(), isNull);
        expect(find.text(title), findsOneWidget);
        // The card header prints its label in capitals.
        expect(find.text(party.hasFleet ? 'FLEET DISTRIBUTION' : 'TONNAGE SPLIT'),
            findsOneWidget);
      });
    }
  });
}

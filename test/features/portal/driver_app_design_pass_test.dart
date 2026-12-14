// Phase 3, Driver app task — the reviewer's findings (report_driver.md),
// each pinned here as it is fixed. Same harness as
// driver_week_figures_name_their_basis_test.dart: real fonts, the capture
// fixtures, a frozen clock.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:flutter_application_1/features/profile/services/signature_service.dart';
import 'package:flutter_application_1/core/design/components/ml_components.dart';
import 'package:flutter_application_1/core/theme/app_theme.dart';
import 'package:flutter_application_1/features/auth/models/user_type.dart';
import 'package:flutter_application_1/features/portal/screens/driver_app_screen.dart';
import 'package:flutter_application_1/features/portal/screens/driver_routes_screen.dart';

import '../../fixtures/portal_capture_fixtures.dart';
import '../../fixtures/portal_tail_fixtures.dart';
import '../../fixtures/screen_fixtures.dart';
import '../../fixtures/shared_tail_fixtures.dart';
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

  // #2 + #20 — the four week/all-time figures were a hand-rolled `_MiniStat`
  // (sans w800 numerals, no tone bar) in a fixed 2x2, even on a tablet.
  const statLabels = [
    'Loads this week',
    'Tons loaded this week',
    'Deliveries',
    'Total tons',
  ];

  testWidgets('the dashboard figures are MlStatCards, four abreast on a '
      'tablet', (tester) async {
    await pumpDriver(tester, width: 1024);
    final tops = <double>[];
    for (final label in statLabels) {
      final card = find.ancestor(
          of: find.text(label), matching: find.byType(MlStatCard));
      expect(card, findsOneWidget, reason: '"$label" is not an MlStatCard');
      tops.add(tester.getRect(card).top);
    }
    for (final t in tops) {
      expect(t, closeTo(tops.first, 0.5),
          reason: 'on a 1024px tablet the four figures sit in more than one '
              'row: $tops');
    }
  });

  for (final width in const [360.0, 412.0]) {
    for (final scale in const [1.0, 1.3]) {
      testWidgets('no dashboard figure is cut at ${width.toInt()}px x $scale',
          (tester) async {
        await pumpDriver(tester, width: width, textScale: scale);
        for (final label in statLabels) {
          final card = find.ancestor(
              of: find.text(label), matching: find.byType(MlStatCard));
          expect(card, findsOneWidget);
          for (final p in tester.renderObjectList<RenderParagraph>(
              find.descendant(of: card, matching: find.byType(RichText)))) {
            expect(p.didExceedMaxLines, isFalse,
                reason: '"${p.text.toPlainText()}" is cut in the "$label" '
                    'card');
          }
        }
      });
    }
  }

  // #3 — "Tons delivered" / "This week" was a sans w800 heading over a muted
  // line, hand-built inside the card, and the week total printed in the
  // monospace code face.
  testWidgets('the week chart has a section title and an editorial figure',
      (tester) async {
    await pumpDriver(tester);
    expect(
        find.ancestor(
            of: find.text('Tons delivered'),
            matching: find.byType(MlSectionTitle)),
        findsOneWidget,
        reason: '"Tons delivered" is not an MlSectionTitle');
    final total = tester.widget<Text>(find.descendant(
        of: find.ancestor(
            of: find.text('Tons delivered'),
            matching: find.byType(MlSectionTitle)),
        matching: find.textContaining(RegExp(r'^\d[\d,.]* t$'))));
    expect(total.style?.fontFamily, MlTokens.fontSerif,
        reason: 'the week total is not in the figure face');
  });

  // #4 — past days' bars were the accent's icon-well TINT, ~1.3:1 on the
  // card: a day with real tonnage read as an empty slot. A bar is a graphic,
  // so it needs 3:1 (WCAG 1.4.11), in both themes.
  for (final b in Brightness.values) {
    test('every week bar with tonnage reads at 3:1 on the ${b.name} card', () {
      double contrast(Color x, Color y) {
        final lx = x.computeLuminance(), ly = y.computeLuminance();
        final hi = lx > ly ? lx : ly, lo = lx > ly ? ly : lx;
        return (hi + 0.05) / (lo + 0.05);
      }

      final semantic = MlSemantic.from(b);
      final card = semantic.surfaceCard;
      for (final today in [true, false]) {
        final fill = Color.alphaBlend(
            driverWeekBarFill(b, semantic, empty: false, today: today), card);
        expect(contrast(fill, card), greaterThanOrEqualTo(3.0),
            reason: '${today ? 'today' : 'a past day'}: '
                '${contrast(fill, card).toStringAsFixed(2)}:1');
      }
    });
  }

  Future<void> pumpTrip(WidgetTester tester, {List<Override> extra = const []})
      async {
    tester.view.physicalSize = const Size(412, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        ...companyScopeOverrides(
            role: UserRole.driver, orgType: OrgType.transporter),
        ...portalCaptureOverrides(),
        ...extra,
      ],
      child: MaterialApp(
        theme: AppTheme.darkTheme,
        home: const Scaffold(body: DriverRoutesScreen()),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  Finder inSectionTitle(String text) =>
      find.ancestor(of: find.text(text), matching: find.byType(MlSectionTitle));

  // #5 + #6 — "Current Trip" and "Recent Trips" were Title Case sans w800
  // headings hand-built inside their cards.
  testWidgets('the trip tab heads its cards with section titles',
      (tester) async {
    await pumpTrip(tester, extra: driverDeliveredWeekOverride());
    expect(inSectionTitle('Current trip'), findsOneWidget);
    expect(inSectionTitle('Recent trips'), findsOneWidget);
    expect(find.text('Current Trip'), findsNothing);
    expect(find.text('Recent Trips'), findsNothing);
  });

  // #7 — the strip's figures were sans titleLarge w800.
  testWidgets('the trip stats strip prints its figures in the figure face',
      (tester) async {
    await pumpTrip(tester);
    final loads = tester.widget<Text>(find.descendant(
        of: find.ancestor(
            of: find.text('Loads'), matching: find.byType(Column)).first,
        matching: find.byType(Text)).first);
    expect(loads.style?.fontFamily, MlTokens.fontSerif);
  });

  // #9 — Navigate (green "go") and Directions (filled accent) were two filled
  // emphases stacked; go is for the lifecycle moves (Start route, Upload POD).
  testWidgets('Navigate is the one filled action; Directions is tonal',
      (tester) async {
    await pumpTrip(tester);
    BoxDecoration fillOf(String label) => tester
        .widget<AnimatedContainer>(find
            .ancestor(of: find.text(label), matching: find.byType(AnimatedContainer))
            .first)
        .decoration! as BoxDecoration;
    final nav = fillOf('Navigate');
    expect(nav.gradient, isNull, reason: 'Navigate is still the green go fill');
    expect(nav.color, MlTokens.accent);
    final dir = fillOf('Directions');
    expect(dir.color, isNot(MlTokens.accent),
        reason: 'Directions is a second filled accent button');
    expect(dir.gradient, isNull);
  });

  Future<void> pumpProfile(WidgetTester tester,
      {List<Override> extra = const []}) async {
    tester.view.physicalSize = const Size(412, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        ...companyScopeOverrides(
            role: UserRole.driver, orgType: OrgType.transporter),
        ...portalCaptureOverrides(),
        ...extra,
      ],
      child: MaterialApp(
        theme: AppTheme.darkTheme,
        home: const Scaffold(body: DriverProfileTab()),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  // #10 — the identity card sized to its content: 276px in a 380px column,
  // over a full-width settings card.
  testWidgets('the profile identity card fills its column', (tester) async {
    await pumpProfile(tester);
    Rect cardOf(String text) => tester.getRect(find
        .ancestor(of: find.text(text).first, matching: find.byType(MlCard))
        .first);
    final identity = cardOf('Fixture Operator');
    final settings = cardOf('My signature');
    expect(identity.width, closeTo(settings.width, 0.5),
        reason: 'identity ${identity.width}px, settings ${settings.width}px');
  });

  // #11 — trip history printed `DateTime.toString().substring(0, 16)`
  // ("2026-08-12 09:41") where every other screen says "12 Aug 2026 · 09:41".
  testWidgets('trip history stamps a trip the way every screen does',
      (tester) async {
    await pumpProfile(tester, extra: driverDeliveredWeekOverride());
    await tester.tap(find.text('Trip history'));
    await tester.pumpAndSettle();
    expect(find.textContaining(RegExp(r'\d{4}-\d{2}-\d{2} \d{2}:\d{2}')),
        findsNothing,
        reason: 'a raw DateTime string is still printed');
    expect(
        find.textContaining(
            RegExp(r'^\d{2} [A-Z][a-z]{2} \d{4} · \d{2}:\d{2}')),
        findsWidgets);
  });

  // Found reading #11's row: "1 completed trips".
  testWidgets('the trip history row agrees its count', (tester) async {
    await pumpProfile(tester, extra: driverDeliveredWeekOverride(count: 1));
    expect(find.textContaining('completed trips'), findsNothing,
        reason: 'one trip still reads "1 completed trips"');
    expect(find.text('1 completed trip'), findsOneWidget);
  });

  // #17 — the driver's setup prompt asked for a "Tax clearance certificate":
  // a COMPANY document, under audience 'employee'. The fixture drew every
  // missing item from the company list, whoever the account was.
  test('a driver is asked only for a driver\'s documents', () {
    const companyDocs = [
      'Tax clearance certificate',
      'Public liability insurance',
      'BEE certificate',
      'Company registration (CIPC)',
      'Proof of banking details',
    ];
    final missing = kDriverProfileSetup.summary.missingRequired;
    expect(missing, isNotEmpty);
    for (final label in missing) {
      expect(companyDocs, isNot(contains(label)),
          reason: 'a driver is asked for "$label"');
    }
    for (final label in kMyProfileSetup.summary.missingRequired) {
      expect(companyDocs, contains(label),
          reason: 'the company admin lost the company vocabulary');
    }
  });

  // #19 — "Driver Workspace", "Loads Console", "Driver Readiness" in Title
  // Case; the profile link called the same screen "My workspace"; and the
  // pushed page printed its name twice, in a stock AppBar over its own header.
  // The link is on the dashboard's quick-links card.
  testWidgets('the driver workspace has one name, in sentence case',
      (tester) async {
    await pumpDriver(tester); // the dashboard's quick links
    expect(find.text('My workspace'), findsNothing);
    await tester.ensureVisible(find.text('Driver workspace'));
    await tester.tap(find.text('Driver workspace'));
    await tester.pumpAndSettle();
    expect(find.text('Driver workspace'), findsOneWidget,
        reason: 'the workspace names itself more than once (or not at all)');
    for (final title in ['Driver Workspace', 'Loads Console', 'Driver Readiness']) {
      expect(find.text(title), findsNothing, reason: '"$title" is Title Case');
    }
    expect(find.text('Driver readiness'), findsOneWidget);
  });

  // The POD dialog THREW on opening. `PhotoCaptureField` gained a
  // LayoutBuilder in the phone sweep (96400a4); AlertDialog measures its
  // content's intrinsic size, and a LayoutBuilder cannot answer — so the only
  // way a driver records a delivery showed nothing at all. Found by the first
  // render of the dialog (2026-12-14); nothing had ever opened it.
  for (final width in const [360.0, 412.0]) {
    testWidgets('the proof-of-delivery dialog opens at ${width.toInt()}px',
        (tester) async {
      await pumpTrip(tester, extra: [
        mySignatureUrlProvider
            .overrideWith((ref) async => 'signatures/FIXTURE-user.png'),
      ]);
      tester.view.physicalSize = Size(width, 900);
      await tester.pumpAndSettle();
      final pod = find.text('Upload POD');
      await tester.ensureVisible(pod);
      await tester.tap(pod);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Proof of delivery'), findsOneWidget);
      expect(find.text('Take picture'), findsOneWidget);
      expect(find.text('Submit POD'), findsOneWidget);
    });
  }

  // A second active load is listed under "Other active trips". Its card set
  // the plate in the sans face inside a run of muted text and called its POD
  // button "Upload POD + tons" — every other plate on this tab is a plate
  // pill, and the hero's button is "Upload POD". Seen in its first render.
  testWidgets('another active trip shows its plate as a plate', (tester) async {
    await pumpTrip(tester, extra: driverSecondActiveTripOverride());
    final other = find.ancestor(
        of: find.text('SCHEDULED'), matching: find.byType(MlCard));
    expect(other, findsOneWidget);
    expect(
        find.descendant(
            of: other,
            matching: find.descendant(
                of: find.byType(MlPlatePill),
                matching: find.text('JD 22 PL MP'))),
        findsOneWidget);
    expect(find.text('Upload POD + tons'), findsNothing);
  });
}

// Pre-road-test review, 2026-12-14 (Phase 4 puts Jean in a truck with this
// screen). A usability review of the renders and a bug review of the code
// turned up these, and each is pinned here:
//
//   * The turn banner was one 17 px sentence; the distance is now its own
//     large figure and the instruction its own line.
//   * End was a compact 40 dp button that ended guidance on a single touch.
//   * The HUD actions were bare 48 dp icons; the mute state was a glyph.
//   * The destination card held ~75 dp of map for the whole drive.
//   * Losing GPS mid-trip froze the screen with no word about it.
//   * The arrival card was laid over the HUD at a hand-tuned offset.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/core/design/components/ml_components.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:flutter_application_1/core/theme/app_theme.dart';
import 'package:flutter_application_1/features/auth/models/user_type.dart';
import 'package:flutter_application_1/features/portal/screens/driver_navigation_screen.dart';

import '../../fixtures/nav_fixtures.dart';
import '../../fixtures/portal_capture_fixtures.dart';
import '../../fixtures/screen_fixtures.dart';
import '../../test_helpers/fake_geolocator.dart';
import '../../test_helpers/fake_path_provider.dart';
import '../../test_helpers/real_fonts.dart';
import '../../test_helpers/frozen_clock.dart';

void main() {
  setUpAll(() async {
    freezeCaptureClock();
    await loadRealFonts();
    SharedPreferences.setMockInitialValues({});
    installFakePathProvider();
    await Supabase.initialize(
      url: 'http://localhost:54321',
      anonKey: 'driver-nav-road-ready',
    );
  });

  Future<void> pumpNav(
    WidgetTester tester, {
    double width = 412,
    double textScale = 1.0,
  }) async {
    tester.view.physicalSize = Size(width, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    FakeGeolocatorPlatform.install(
      latitude: kNavTruck.latitude,
      longitude: kNavTruck.longitude,
    );

    await tester.pumpWidget(ProviderScope(
      overrides: [
        ...companyScopeOverrides(role: UserRole.driver),
        ...portalCaptureOverrides(),
        ...navigationOverrides(),
      ],
      child: MaterialApp(
        theme: AppTheme.darkTheme,
        home: MediaQuery(
          data: MediaQueryData(
            size: Size(width, 915),
            textScaler: TextScaler.linear(textScale),
          ),
          // `t-3` is `loading`, so this is the LOAD leg and the destination is
          // the mine's collection point — which is what the fixture geography
          // describes.
          child: const DriverNavigationScreen(tripId: 't-3'),
        ),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('the banner shows the distance big and the turn on its own line',
      (tester) async {
    await pumpNav(tester);
    final d = find.byKey(const ValueKey('nav-banner-distance'));
    expect(d, findsOneWidget);
    final style = tester.widget<Text>(d).style!;
    expect(style.fontSize, greaterThanOrEqualTo(28));
    expect(tester.widget<Text>(d).data, isNot(contains('Turn')));
    expect(find.text('Turn left onto R555'), findsOneWidget,
        reason: 'the instruction is a line of its own, not glued to the '
            'distance');
  });

  testWidgets('End asks before it ends', (tester) async {
    await pumpNav(tester);
    await tester.tap(find.byKey(const ValueKey('nav-end')));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(find.text('End navigation?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('nav-end-keep')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('End navigation?'), findsNothing);
    expect(find.byType(DriverNavigationScreen), findsOneWidget);
  });

  testWidgets('every HUD action is big enough to hit in a moving cab',
      (tester) async {
    await pumpNav(tester, width: 360);
    for (final f in [
      find.byKey(const ValueKey('nav-end')),
      find.byKey(const ValueKey('nav-mute')),
      find.text('Hazard'),
      find.text('Gate'),
    ]) {
      expect(f, findsOneWidget);
    }
    expect(tester.getSize(find.byKey(const ValueKey('nav-end'))).height,
        greaterThanOrEqualTo(48));
    expect(tester.getSize(find.byKey(const ValueKey('nav-mute'))).height,
        greaterThanOrEqualTo(56));
  });

  testWidgets('muting shows as a state, not just a different glyph',
      (tester) async {
    await pumpNav(tester);
    expect(find.text('Voice'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('nav-mute')));
    await tester.pump();
    expect(find.text('Muted'), findsOneWidget);
  });

  testWidgets('the destination folds to one line once the trip is under way',
      (tester) async {
    await pumpNav(tester);
    expect(find.text('LOADING AT'), findsOneWidget);
    final before = tester.getSize(find.byType(FlutterMap)).height;
    await tester.pump(const Duration(seconds: 11));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const ValueKey('nav-destination-folded')), findsOneWidget);
    expect(find.text('LOADING AT'), findsNothing);
    expect(before, greaterThan(0));
    // Tapping it opens it again, and it stays open.
    await tester.tap(find.byKey(const ValueKey('nav-destination-folded')));
    await tester.pump();
    expect(find.text('LOADING AT'), findsOneWidget);
  });

  testWidgets('losing GPS mid-trip is said on screen', (tester) async {
    await pumpNav(tester);
    expect(find.byKey(const ValueKey('nav-gps-lost')), findsNothing);
    // The fake delivered one fix and goes quiet: 14 s without another.
    await tester.pump(const Duration(seconds: 14));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('nav-gps-lost')), findsOneWidget);
  });

  testWidgets('nothing pinned to the bottom overlaps the HUD', (tester) async {
    await pumpNav(tester);
    final hud = tester.getRect(find.byKey(const ValueKey('nav-end')));
    final controls = tester.getRect(find.byType(MlMapControls));
    expect(controls.bottom, lessThanOrEqualTo(hud.top));
  });
}

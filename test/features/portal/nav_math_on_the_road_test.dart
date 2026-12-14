// Pre-road-test review, 2026-12-14 (Phase 4 needs Jean in a truck). Each test
// here is a failure a real drive would have hit; none of them can show on the
// emulator's straight-line `geo fix` drives.
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'package:flutter_application_1/features/portal/utils/nav_math.dart';

void main() {
  group('RouteTracker', () {
    // An out-and-back road: east 1.1 km to a gate, then back west along the
    // same road, 20 m north of the outbound lane. The mine entry and exit on
    // the same road is exactly this shape.
    final outAndBack = [
      const LatLng(0, 0),
      const LatLng(0, 0.01),
      const LatLng(0.00018, 0.01),
      const LatLng(0.00018, 0),
    ];

    test('keeps progress on the pass the truck is driving, not the nearer one',
        () {
      final t = RouteTracker(outAndBack);
      // Drive the outbound leg to the turn, then come back.
      for (final lng in [0.001, 0.004, 0.008, 0.0099]) {
        t.project(LatLng(0, lng));
      }
      t.project(const LatLng(0.00018, 0.0099));
      // Halfway back, sitting on the RETURN lane. A global nearest-segment
      // search snaps this to the outbound lane (18 m away vs 2 m — fine) but
      // the real trap is a fix with a few metres of error between the lanes:
      final p = t.project(const LatLng(0.00008, 0.005)); // between the lanes
      expect(p.traveledM, greaterThan(1113 + 15),
          reason: 'the truck is on the way back; progress must not jump '
              'back to the outbound pass');
    });

    test('projects a long route without rescanning it every fix', () {
      // 20 000 points ~ a 2 000 km haul. A full scan per fix is what froze the
      // UI; the tracker must answer from a window.
      final pts = [for (var i = 0; i < 20000; i++) LatLng(0, i * 0.001)];
      final t = RouteTracker(pts);
      final sw = Stopwatch()..start();
      for (var i = 0; i < 2000; i++) {
        t.project(LatLng(0.0001, i * 0.001 + 0.0005));
      }
      sw.stop();
      expect(sw.elapsedMilliseconds, lessThan(1500));
      expect(t.project(const LatLng(0.0001, 1.9995)).traveledM,
          closeTo(1999.5 * 111.32, 400));
    });

    test('falls back to a full search when the truck is far off the window',
        () {
      final pts = [for (var i = 0; i < 500; i++) LatLng(0, i * 0.001)];
      final t = RouteTracker(pts);
      t.project(const LatLng(0, 0.001));
      // Jumps ahead (a reroute joining the route far down, or a cold start).
      final p = t.project(const LatLng(0, 0.4));
      expect(p.offRouteM, lessThan(5));
      expect(p.traveledM, closeTo(0.4 * 111320, 200));
    });
  });

  group('ArrivalDetector', () {
    test('passing a pin at highway speed is not arriving', () {
      final a = ArrivalDetector();
      for (var i = 0; i < 4; i++) {
        a.update(distanceM: 110, accuracyM: 8, speedKmh: 90);
      }
      expect(a.arrived, isFalse);
    });

    test('a single noisy fix is not arriving', () {
      final a = ArrivalDetector();
      a.update(distanceM: 90, accuracyM: 8, speedKmh: 10);
      expect(a.arrived, isFalse);
      a.update(distanceM: 600, accuracyM: 8, speedKmh: 10);
      a.update(distanceM: 90, accuracyM: 8, speedKmh: 10);
      expect(a.arrived, isFalse);
    });

    test('slowing in at the gate is arriving', () {
      final a = ArrivalDetector();
      a.update(distanceM: 110, accuracyM: 10, speedKmh: 12);
      a.update(distanceM: 80, accuracyM: 10, speedKmh: 6);
      expect(a.arrived, isTrue);
    });

    test('a fix with 200 m accuracy cannot decide arrival', () {
      final a = ArrivalDetector();
      for (var i = 0; i < 3; i++) {
        a.update(distanceM: 100, accuracyM: 200, speedKmh: 0);
      }
      expect(a.arrived, isFalse);
    });

    test('driving away again clears it', () {
      final a = ArrivalDetector();
      a.update(distanceM: 50, accuracyM: 5, speedKmh: 3);
      a.update(distanceM: 40, accuracyM: 5, speedKmh: 3);
      expect(a.arrived, isTrue);
      a.update(distanceM: 450, accuracyM: 5, speedKmh: 40);
      expect(a.arrived, isFalse);
    });
  });

  group('off-route', () {
    test('a poor fix is not proof of a wrong turn', () {
      expect(isOffRouteFix(80, accuracyM: 120), isNull,
          reason: 'cannot tell, so do not reroute');
    });
    test('the threshold widens with the fix error', () {
      expect(isOffRouteFix(60, accuracyM: 35), isFalse); // 2 x 35 = 70
      expect(isOffRouteFix(80, accuracyM: 35), isTrue);
      expect(isOffRouteFix(55, accuracyM: 5), isTrue); // floor of 50
    });
  });
}

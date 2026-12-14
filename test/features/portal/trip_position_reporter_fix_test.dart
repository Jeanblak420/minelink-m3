// Road-test review, 2026-12-14. The reporter re-sent its last fix every 30 s
// whatever its age, and every ping gets a fresh server timestamp — so in a
// cutting or a pit with no signal the live map showed the truck PARKED while
// it drove. And one hung `getCurrentPosition` held `_sending` true forever.
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

import 'package:flutter_application_1/features/portal/services/trip_position_reporter.dart';

Position _fix({double accuracy = 8}) => Position(
      latitude: -25.7,
      longitude: 28.2,
      timestamp: DateTime.utc(2026, 12, 14, 10),
      accuracy: accuracy,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 90,
      headingAccuracy: 0,
      speed: 20,
      speedAccuracy: 0,
    );

void main() {
  final now = DateTime.utc(2026, 12, 14, 10, 5);

  test('a fresh, credible fix is sent', () {
    expect(
      pingableFix(_fix(), receivedAt: now.subtract(const Duration(seconds: 5)), now: now),
      isNotNull,
    );
  });

  test('a fix older than a minute is not sent as if it were live', () {
    expect(
      pingableFix(_fix(), receivedAt: now.subtract(const Duration(seconds: 75)), now: now),
      isNull,
    );
  });

  test('a fix with 150 m of error is not sent', () {
    expect(
      pingableFix(_fix(accuracy: 150), receivedAt: now, now: now),
      isNull,
    );
  });

  test('the one-off position request cannot hang the reporter', () {
    expect(TripPositionReporter.fixTimeout, lessThanOrEqualTo(const Duration(seconds: 15)));
  });
}

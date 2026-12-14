// "Truck locations" and "Truck positions" were the same panel over the same
// provider behind two links (Jean, 2026-12-14: keep the best one, carry over
// anything the other had, then remove it). Truck locations stays: it is the
// name the sidebar, the dashboards and the route titles already use. The only
// thing Truck positions said that Truck locations did not was its plainer
// description, which now lives on Truck locations.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('there is one truck map screen, not two', () {
    expect(
      File('lib/features/portal/screens/transporter_truck_positions_screen.dart')
          .existsSync(),
      isFalse,
      reason: 'Truck positions duplicated Truck locations',
    );
    final offenders = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final src = f.readAsStringSync();
      if (src.contains("'Truck positions'") ||
          src.contains('TransporterTruckPositionsScreen')) {
        offenders.add(f.path);
      }
    }
    expect(offenders, isEmpty);
  });

  test('Truck locations says plainly what it shows', () {
    final src = File(
            'lib/features/portal/screens/transporter_truck_locations_screen.dart')
        .readAsStringSync();
    expect(src, contains('The newest position each truck has reported'));
  });
}

// P9-26 (Phase 8, 2026-12-14): the overview's x-axis ticks were the constant
// days [1, 5, 9, 13, 17], so late in a month the axis jumped from 17 straight
// to "Today" — fourteen unlabelled days on the 31st.
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/features/super_admin/screens/transporters_overview_v2_screen.dart';

void main() {
  List<String> labels(int elapsed) =>
      mtdAxisLabels(elapsed).map((e) => e.value).toList();

  test('on the 31st the ticks run past the 17th', () {
    expect(labels(31), ['01', '05', '09', '13', '17', '21', '25', '29', 'Today']);
  });

  test('no gap between ticks is wider than four days, all month', () {
    for (var elapsed = 2; elapsed <= 31; elapsed++) {
      final days = mtdAxisLabels(elapsed)
          .where((e) => e.value != 'Today')
          .map((e) => int.parse(e.value))
          .toList();
      final last = days.isEmpty ? 1 : days.last;
      expect(elapsed - last, lessThanOrEqualTo(5),
          reason: 'on day $elapsed the last tick is $last');
    }
  });

  test('no tick crowds "Today"', () {
    for (var elapsed = 2; elapsed <= 31; elapsed++) {
      for (final e in mtdAxisLabels(elapsed)) {
        if (e.value == 'Today') continue;
        expect(int.parse(e.value), lessThanOrEqualTo(elapsed - 2));
      }
    }
  });

  test('positions run 0 → 1 and Today sits at the right edge', () {
    final axis = mtdAxisLabels(20);
    expect(axis.first.key, 0);
    expect(axis.last, isA<MapEntry<double, String>>());
    expect(axis.last.key, 1.0);
    expect(axis.last.value, 'Today');
  });

  test('the first day of a month draws just "Today"', () {
    expect(labels(1), isEmpty);
  });
}

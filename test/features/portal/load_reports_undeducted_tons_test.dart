// A load the server could not take off any stockpile must not be confirmed as
// "Stockpile deducted".
//
// Measured 2026-08-23 on trip 0d9c6792: 34.2 t recorded, no
// stockpile_transactions row, and the controller was told "Stockpile deducted".
// Since 20261214100000 `record_truck_load` stamps the shortfall on the trip as
// metadata.undeducted_tons; the client reads it off the returned row and says
// which outcome happened.

import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/features/portal/screens/load_controller_screen.dart';
import 'package:flutter_application_1/features/portal/services/lifecycle_service.dart';

void main() {
  group('LifecycleService.undeductedTonsOf', () {
    test('reads the stamp off the trip row the RPC returns', () {
      expect(
        LifecycleService.undeductedTonsOf({
          'id': 't-1',
          'metadata': {'truck_reg': 'AB12CDGP', 'undeducted_tons': 34.2},
        }),
        34.2,
      );
    });

    test('numeric arrives as a string from some PostgREST paths', () {
      expect(
        LifecycleService.undeductedTonsOf({
          'metadata': {'undeducted_tons': '12.500'},
        }),
        12.5,
      );
    });

    test('a single-row list is read the same as the row', () {
      expect(
        LifecycleService.undeductedTonsOf([
          {
            'metadata': {'undeducted_tons': 3},
          },
        ]),
        3,
      );
    });

    test('a fully deducted load reads 0', () {
      expect(
        LifecycleService.undeductedTonsOf({
          'metadata': {'truck_reg': 'AB12CDGP'},
        }),
        0,
      );
      expect(LifecycleService.undeductedTonsOf(null), 0);
      expect(LifecycleService.undeductedTonsOf(const []), 0);
    });
  });

  group('loadSavedMessage', () {
    test('a covered load says the stockpile was deducted', () {
      final m = loadSavedMessage(
        reg: 'AB12CDGP',
        netTons: 34.2,
        buyerLabel: 'AB buyer',
        undeductedTons: 0,
      );
      expect(m, contains('Stockpile deducted for AB buyer'));
    });

    test('an uncovered load never says "deducted"', () {
      final m = loadSavedMessage(
        reg: 'AB12CDGP',
        netTons: 34.2,
        buyerLabel: 'AB buyer',
        undeductedTons: 34.2,
      );
      expect(m, isNot(contains('Stockpile deducted')));
      expect(m, contains('No stockpile for AB buyer had stock to deduct'));
    });

    test('a partly covered load names the shortfall', () {
      final m = loadSavedMessage(
        reg: 'AB12CDGP',
        netTons: 34.2,
        buyerLabel: 'AB buyer',
        undeductedTons: 4.2,
      );
      expect(m, isNot(contains('Stockpile deducted')));
      expect(m, contains('4.20 t could not be taken off a stockpile'));
    });
  });
}

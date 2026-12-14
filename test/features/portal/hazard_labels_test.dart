// Driver review #16: "Blasting Zone", "Slow Haulage", "Road Closure" — Title
// Case in a product that writes labels in sentence case, and spelled out
// twice (the model and the report sheet), free to drift apart.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/core/theme/app_theme.dart';
import 'package:flutter_application_1/features/portal/models/mine_hazard.dart';
import 'package:flutter_application_1/features/portal/widgets/hazard_report_sheet.dart';

void main() {
  test('hazard types are named in sentence case, in one place', () {
    expect(MineHazard.labelFor('blasting'), 'Blasting zone');
    expect(MineHazard.labelFor('pothole'), 'Pothole');
    expect(MineHazard.labelFor('slow_haulage'), 'Slow haulage');
    expect(MineHazard.labelFor('road_closure'), 'Road closure');
    expect(MineHazard.labelFor('rockfall'), 'rockfall',
        reason: 'an unknown wire string is shown as it came');
  });

  testWidgets('the report sheet offers the same names', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.darkTheme,
      home: const Scaffold(body: SingleChildScrollView(child: HazardReportSheet())),
    ));
    // A dropdown: only the selected type shows until it is opened.
    await tester.tap(find.text(MineHazard.labelFor('pothole')));
    await tester.pumpAndSettle();
    for (final wire in MineHazard.typeWires) {
      expect(find.text(MineHazard.labelFor(wire)), findsWidgets,
          reason: '${MineHazard.labelFor(wire)} is not offered');
    }
    expect(find.textContaining(RegExp(r'\b(Zone|Haulage|Closure)\b')),
        findsNothing);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_application_1/core/theme/app_theme.dart';
import 'package:flutter_application_1/features/super_admin/widgets/insights_v2/minelink_charts.dart';
import 'package:flutter_application_1/features/super_admin/widgets/insights_v2/minelink_screens_core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../test_helpers/real_fonts.dart';

/// Transporter review #3 (2026-08-23), also mine and buyer: the three portal
/// dashboards drew a multi-hue donut with NO legend, so green, blue and amber
/// meant nothing on the page. The reference (docs/design-reference.md, "Donut")
/// pairs it with a name/value list and a colour dot.
void main() {
  setUpAll(loadRealFonts);

  const segments = [
    MlDonutSegment('On route', 2, Colors.blue),
    MlDonutSegment('Available', 1, Colors.green),
    MlDonutSegment('In service', 0, Colors.orange),
  ];

  Future<void> pump(WidgetTester tester, double width, {double scale = 1}) {
    return tester.pumpWidget(MaterialApp(
      theme: AppTheme.darkTheme,
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(scale)),
        child: Scaffold(
          body: Center(
            child: SizedBox(
              width: width,
              height: 232,
              child: const MlDonut(
                segments: segments,
                trackColor: Colors.black12,
                legend: true,
              ),
            ),
          ),
        ),
      ),
    ));
  }

  testWidgets('every segment is named with its value', (tester) async {
    await pump(tester, 600);
    for (final s in ['On route', 'Available', 'In service']) {
      expect(find.text(s), findsOneWidget, reason: s);
    }
    expect(find.text('2'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
  });

  testWidgets('wide: the legend sits beside the ring, not under it',
      (tester) async {
    await pump(tester, 600);
    final ring = tester.getRect(find.byType(CustomPaint).last);
    final label = tester.getRect(find.text('On route'));
    expect(label.left, greaterThan(ring.right));
  });

  testWidgets('phone card: the ring keeps its full size', (tester) async {
    await pump(tester, 380);
    final ring = tester.getRect(find.byType(CustomPaint).last);
    expect(ring.width, closeTo(160, 0.5));
    expect(tester.getRect(find.text('On route')).left, greaterThan(ring.right));
  });

  for (final width in [280.0, 360.0, 600.0]) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('fits 232px tall at ${width}px × $scale', (tester) async {
        await pump(tester, width, scale: scale);
        expect(tester.takeException(), isNull);
      });
    }
  }
}

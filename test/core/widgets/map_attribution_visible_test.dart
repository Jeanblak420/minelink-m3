// Driver review #15: the map credit's (i) button was flutter_map's default
// `Colors.black` — invisible on every dark map in the product (five of them).
// OpenStreetMap's licence asks for the credit; a credit nobody can find is not
// one. It is an icon a person must locate, so it needs 3:1 (WCAG 1.4.11).
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/core/theme/app_theme.dart';
import 'package:flutter_application_1/core/widgets/osm_tile_layer.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  for (final b in Brightness.values) {
    testWidgets('the map credit button can be seen on the ${b.name} map',
        (tester) async {
      late Color ground;
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.build(b),
        home: Builder(builder: (context) {
          ground = mlMapBackground(context);
          return FlutterMap(
            options: MapOptions(backgroundColor: ground),
            children: [mlMapAttribution()],
          );
        }),
      ));
      await tester.pump();
      final icon = tester.widget<Icon>(find.byIcon(Icons.info_outlined));
      final ratio = _contrast(icon.color ?? Colors.black, ground);
      expect(ratio, greaterThanOrEqualTo(3.0),
          reason: 'the (i) is ${ratio.toStringAsFixed(2)}:1 on the map');
    });
  }
}

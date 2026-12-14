// Shared review F29 (2026-12-14): the vehicle form's two sections opened with
// a private `_SectionHeader` — a hand-drawn 36px well in a w700 titleSmall —
// and the second well was `scheme.tertiary`, violet, a hue that means nothing
// in MineLink (§5: colour carries status through MlTone, never decoration).
// Both now open with the system's MlSectionTitle.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/core/design/components/ml_components.dart';
import 'package:flutter_application_1/core/theme/app_theme.dart';
import 'package:flutter_application_1/features/fleet/models/fleet_vehicle_model.dart';
import 'package:flutter_application_1/features/fleet/widgets/edit_vehicle_dialog.dart';

import '../../test_helpers/real_fonts.dart';

void main() {
  setUpAll(loadRealFonts);

  testWidgets('both vehicle sections use the system section title',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        navigatorKey: key,
        theme: AppTheme.darkTheme,
        home: const Scaffold(body: SizedBox.expand()),
      ),
    ));
    unawaited(showDialog<void>(
      context: key.currentContext!,
      builder: (_) => EditVehicleDialog(
        companyId: 'company-1',
        vehicle: FleetVehicle(
          id: 'veh-1',
          companyId: 'company-1',
          createdAt: DateTime(2026, 3, 4),
          vehicleRegistrationNumber: 'S6W001GP',
          sealPoints: 2,
        ),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    for (final t in ['Registration', 'Vehicle / truck details']) {
      expect(find.widgetWithText(MlSectionTitle, t), findsOneWidget,
          reason: '"$t" is not an MlSectionTitle');
    }
  });
}

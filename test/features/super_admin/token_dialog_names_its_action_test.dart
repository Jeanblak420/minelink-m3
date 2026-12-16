// P9-21 (Phase 8, 2026-12-14): the token dialog's last button read "Confirm"
// on a step titled "Review & Confirm", so nothing on it said a serial token
// was about to be issued. It is named for its action now.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/features/super_admin/widgets/token_generator_dialog.dart';

void main() {
  testWidgets('the review step offers "Generate token", not "Confirm"',
      (tester) async {
    await tester.pumpWidget(const ProviderScope(
      child: MaterialApp(
        home: Scaffold(
          body: TokenGeneratorDialog(
            organizationId: 'org-1',
            organizationName: 'Roadhaul Logistics',
            currentSeatLimit: 5,
          ),
        ),
      ),
    ));
    await tester.enterText(find.widgetWithText(TextField, 'Valid days'), '365');
    await tester.enterText(find.widgetWithText(TextField, 'Seat limit'), '10');
    await tester.tap(find.text('Review'));
    await tester.pump();

    expect(find.text('Review the token'), findsOneWidget,
        reason: 'did not reach the review step, so this proves nothing');
    expect(find.text('Generate token'), findsOneWidget);
    expect(find.text('Confirm'), findsNothing);
  });
}

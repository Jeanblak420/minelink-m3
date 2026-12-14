// The owner's "Platform requests" panel (shared review F10, 2026-12-14): a
// stock Card that sized itself to its content inside the profile's column,
// a hand-set bold titleMedium heading, and stock OutlinedButtons — beside
// sections that are MlCard + MlSectionTitle + MlButton.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/core/design/components/ml_components.dart';
import 'package:flutter_application_1/core/theme/app_theme.dart';
import 'package:flutter_application_1/features/profile/widgets/company_token_requests_panel.dart';

import '../../test_helpers/real_fonts.dart';

void main() {
  setUpAll(loadRealFonts);

  for (final width in const [412.0, 1280.0]) {
    testWidgets('the panel is the product\'s card, full width, at '
        '${width.toInt()}px', (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [CompanyTokenRequestsPanel(companyId: 'c-1')],
              ),
            ),
          ),
        ),
      ));
      await tester.pump();

      expect(find.byType(Card), findsNothing);
      expect(find.byType(OutlinedButton), findsNothing);
      expect(
          find.ancestor(
              of: find.text('Platform requests'),
              matching: find.byType(MlSectionTitle)),
          findsOneWidget);
      expect(find.byType(MlButton), findsNWidgets(3));
      final card = tester.getRect(find.byType(MlCard).first);
      expect(card.width, closeTo(width - 32, 1),
          reason: 'the panel shrank to its content');
    });
  }
}

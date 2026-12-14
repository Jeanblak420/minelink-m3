// Account setup (shared review F5 F6, 2026-12-14): the page opened on its
// progress card with no page header, the completion figure was a w800
// headlineMedium in the sans, and EVERY row's action was a primary cyan
// button — "Update" on a complete item shouted as loud as "Add" on a
// missing one.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/core/design/components/ml_components.dart';
import 'package:flutter_application_1/core/theme/app_theme.dart';
import 'package:flutter_application_1/features/profile_setup/screens/profile_setup_screen.dart';

import '../../fixtures/screen_fixtures.dart';
import '../../test_helpers/real_fonts.dart';

void main() {
  setUpAll(loadRealFonts);

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 2000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [profileSetupOverride()],
      child: MaterialApp(
        theme: AppTheme.darkTheme,
        home: const Scaffold(body: ProfileSetupScreen()),
      ),
    ));
    await tester.pump();
  }

  testWidgets('the page opens with its editorial header', (tester) async {
    await pump(tester);
    expect(find.byType(MlPageHeader), findsOneWidget);
  });

  testWidgets('the completion figure is set in the figure face',
      (tester) async {
    await pump(tester);
    final pct = find.textContaining(RegExp(r'^\d+%$'));
    expect(pct, findsOneWidget);
    expect(tester.widget<Text>(pct).style?.fontFamily,
        MlTokens.fontSerif);
  });

  testWidgets('a complete item is not offered as loudly as a missing one',
      (tester) async {
    await pump(tester);
    final update = find.ancestor(
        of: find.text('Update'), matching: find.byType(MlButton));
    final add = find.ancestor(of: find.text('Add'), matching: find.byType(MlButton));
    expect(update, findsWidgets);
    expect(add, findsWidgets);
    // A primary MlButton is the one filled with the brand accent.
    bool filledAccent(Finder button) => tester
        .widgetList<AnimatedContainer>(
            find.descendant(of: button, matching: find.byType(AnimatedContainer)))
        .any((c) =>
            c.decoration is BoxDecoration &&
            (c.decoration! as BoxDecoration).color == MlTokens.accent);
    for (var i = 0; i < update.evaluate().length; i++) {
      expect(filledAccent(update.at(i)), isFalse,
          reason: '"Update" on a complete item is a primary button');
    }
    expect(filledAccent(add.first), isTrue);
  });
}

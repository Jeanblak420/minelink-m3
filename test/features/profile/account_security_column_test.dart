// Account & security (shared review F13, 2026-12-14): the page header ran the
// full content width while the three cards below it sat in a centred 560px
// column — so on a desktop the title began 400px to the left of the first
// card it introduces.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/core/design/components/ml_components.dart';
import 'package:flutter_application_1/core/theme/app_theme.dart';
import 'package:flutter_application_1/features/profile/widgets/change_password_section.dart';
import 'package:flutter_application_1/features/profile/screens/account_security_screen.dart';

import '../../fixtures/portal_capture_fixtures.dart';
import '../../fixtures/portal_tail_fixtures.dart';
import '../../fixtures/shared_tail_fixtures.dart';
import '../../test_helpers/real_fonts.dart';
import '../../test_helpers/test_supabase.dart';
import '../../test_helpers/frozen_clock.dart';

void main() {
  setUpAll(() async {
    freezeCaptureClock();
    await ensureTestSupabaseInitialized();
    await loadRealFonts();
  });

  testWidgets('the header sits on the same column as the cards',
      (tester) async {
    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        ...portalCaptureOverrides(),
        ...portalTailOverrides(),
        ...sharedTailOverrides(),
      ],
      child: MaterialApp(
        theme: AppTheme.darkTheme,
        home: const Scaffold(body: AccountSecurityScreen()),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    final header = tester.getRect(find.byType(MlPageHeader));
    final card = tester.getRect(find.byType(ChangePasswordSection));
    expect(header.left, closeTo(card.left, 1),
        reason: 'header at ${header.left}, cards at ${card.left}');
    expect(header.right, closeTo(card.right, 1));
  });
}

// The auth pages are one family with the sign-in screen (shared review
// F1 F2 F4, 2026-12-14).
//
// /forgot-password and /reset-password ran on `AuthShell`, whose wide-screen
// rail was a hand-made COPY of the sign-in's `MlBrandPanel` in flat sans —
// no gold serif accent, no mono figures — with a left-aligned title under a
// centred mark, and no Cyber House credit, which Jean asked for on the login
// side. The WhatsApp-code and forced-password screens did not use the shell at
// all: a stock AppBar (OTP) and a bare page, each with a hand-set w800 title.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_application_1/core/design/components/ml_build_credit.dart';
import 'package:flutter_application_1/core/theme/app_theme.dart';
import 'package:flutter_application_1/features/auth/screens/mandatory_password_change_screen.dart';
import 'package:flutter_application_1/features/auth/screens/whatsapp_otp_screen.dart';
import 'package:flutter_application_1/features/auth/widgets/auth_shell.dart';
import 'package:flutter_application_1/features/auth/widgets/signin/minelink_signin_brand.dart';

import '../../test_helpers/real_fonts.dart';
import '../../test_helpers/test_supabase.dart';

void main() {
  setUpAll(() async {
    await ensureTestSupabaseInitialized();
    await loadRealFonts();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> pump(WidgetTester tester, Widget home, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(theme: AppTheme.darkTheme, home: home),
    ));
    await tester.pump();
  }

  const shell = AuthShell(
    title: 'Forgot your password?',
    subtitle: 'We will send you a link.',
    child: SizedBox(height: 40),
  );

  testWidgets('on a wide screen the brand side IS the sign-in brand panel',
      (tester) async {
    await pump(tester, shell, const Size(1440, 900));
    expect(find.byType(MlBrandPanel), findsOneWidget);
  });

  for (final size in const [Size(1440, 900), Size(412, 915)]) {
    testWidgets('the title is centred and the credit is there '
        'at ${size.width.toInt()}px', (tester) async {
      await pump(tester, shell, size);
      final title = tester.widget<Text>(find.text('Forgot your password?'));
      expect(title.textAlign, TextAlign.center);
      expect(find.byType(MlBuildCredit), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the WhatsApp code screen is an auth page', (tester) async {
    await pump(tester,
        const WhatsAppOtpScreen(whatsappNumber: '+27821234567'),
        const Size(412, 915));
    expect(find.byType(AuthShell), findsOneWidget);
    expect(find.byType(AppBar), findsNothing);
  });

  testWidgets('the forced-password screen is an auth page', (tester) async {
    await pump(tester, const MandatoryPasswordChangeScreen(),
        const Size(412, 915));
    expect(find.byType(AuthShell), findsOneWidget);
  });
}

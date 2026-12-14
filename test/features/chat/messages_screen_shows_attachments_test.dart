// The full Messages screen drew ONLY `content` (shared review F16,
// 2026-12-14). A file sent from the dock has empty content, so on /messages it
// arrived as an empty bubble — the tare slip a load controller sent, gone —
// and a reply showed no trace of what it answered. The dock drew both all
// along; there were two bubbles and only one knew about attachments.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/core/theme/app_theme.dart';
import 'package:flutter_application_1/features/chat/screens/messages_screen.dart';
import 'package:flutter_application_1/features/chat/widgets/chat_attachment.dart';

import '../../fixtures/portal_capture_fixtures.dart';
import '../../fixtures/portal_tail_fixtures.dart';
import '../../fixtures/screen_fixtures.dart';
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

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1600, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        ...companyScopeOverrides(),
        ...portalCaptureOverrides(),
        ...portalTailOverrides(),
        ...sharedTailOverrides(),
      ],
      child: MaterialApp(
        theme: AppTheme.darkTheme,
        home: const Scaffold(body: MessagesScreen()),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  testWidgets('an attachment is drawn, not an empty bubble', (tester) async {
    await pump(tester);
    expect(find.byType(ChatAttachment), findsWidgets);
    expect(find.text('tare-slip-CK84RTGP.pdf'), findsWidgets);
  });

  testWidgets('a reply shows what it answers', (tester) async {
    await pump(tester);
    // m-3b quotes m-1 ("Morning — is CK 84 RT GP still booked…"): the
    // quote names the person who sent the original.
    expect(find.textContaining('Replying to'), findsWidgets);
  });

  // Shared review F18: the same two lists were "Chats | People" here and
  // "Conversations | Contacts" in the dock, which is on every screen.
  testWidgets('the tabs are named as the dock names them', (tester) async {
    await pump(tester);
    expect(find.text('Conversations'), findsOneWidget);
    expect(find.text('Contacts'), findsOneWidget);
    expect(find.text('Chats'), findsNothing);
    expect(find.text('People'), findsNothing);
  });
}

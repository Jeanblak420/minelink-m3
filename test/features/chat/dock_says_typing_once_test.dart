// A thread said "Thandi Mokoena is typing…" twice at once: as the header's
// subtitle AND as the animated row below the last bubble (shared review F22,
// 2026-12-14). The row stays — it sits where the message will land and it
// moves; the header goes back to saying what it says the rest of the time,
// which is whether the other person is online.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/core/theme/app_theme.dart';
import 'package:flutter_application_1/features/chat/widgets/chat_dock.dart';

import '../../fixtures/screen_fixtures.dart';
import '../../fixtures/shared_tail_fixtures.dart';
import '../../test_helpers/test_supabase.dart';

void main() {
  setUpAll(ensureTestSupabaseInitialized);

  testWidgets('someone typing is announced once', (tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        ...companyScopeOverrides(),
        ...sharedTailOverrides(),
        ...chatDockOverrides(typing: const {'Thandi Mokoena'}),
      ],
      child: MaterialApp(
        theme: AppTheme.darkTheme,
        home: const ChatDock(child: Scaffold(body: SizedBox.expand())),
      ),
    ));
    await tester.tap(find.byKey(const ValueKey('chat-dock-launcher')));
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Thandi Mokoena').first);
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('is typing'), findsOneWidget);
  });
}

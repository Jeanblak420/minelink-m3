// Shared review F19 (2026-12-14): a FutureBuilder shows its waiting state for
// at least one frame even when its future finished long ago, so a bubble
// rebuilt after a scroll flashed its spinner again, and whichever frame a
// render caught decided whether a golden showed a spinner or a file chip.
// Once an attachment has resolved, it draws on the first frame.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/core/theme/app_theme.dart';
import 'package:flutter_application_1/features/chat/models/messaging_models.dart';
import 'package:flutter_application_1/features/chat/services/attachment_url.dart';
import 'package:flutter_application_1/features/chat/widgets/chat_attachment.dart';

void main() {
  tearDown(clearAttachmentUrlCache);

  final message = ChatMessage(
    id: 'm',
    chatRoomId: 'r',
    content: '',
    senderId: 's',
    senderName: 'S',
    timestamp: DateTime.utc(2026, 12, 14),
    fileUrl: 'https://example.invalid/tare-slip.pdf',
    fileType: 'pdf',
    fileName: 'tare-slip.pdf',
  );

  testWidgets('a resolved attachment draws on the first frame, no spinner',
      (tester) async {
    expect(settledAttachmentUrl(message.fileUrl).known, isFalse);
    await tester.runAsync(() => resolveAttachmentUrlCached(message.fileUrl));
    expect(settledAttachmentUrl(message.fileUrl).known, isTrue);

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.darkTheme,
      home: Scaffold(
          body: ChatAttachment(message: message, fg: Colors.white)),
    ));
    // ONE frame — no pump(duration), no settle.
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byIcon(Icons.download_rounded), findsOneWidget);
  });

  test('signing out forgets what was settled', () async {
    await resolveAttachmentUrlCached(message.fileUrl);
    clearAttachmentUrlCache();
    expect(settledAttachmentUrl(message.fileUrl).known, isFalse);
  });

  testWidgets('the chip is the same height loading and resolved',
      (tester) async {
    Future<double> heightOf() async {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
            body: Align(
                alignment: Alignment.topLeft,
                child: ChatAttachment(message: message, fg: Colors.white))),
      ));
      return tester.getSize(find.byType(ChatAttachment)).height;
    }

    final loading = await heightOf();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.runAsync(() => resolveAttachmentUrlCached(message.fileUrl));
    await tester.pumpWidget(const SizedBox());
    final resolved = await heightOf();
    expect(find.byIcon(Icons.download_rounded), findsOneWidget);
    expect(resolved, loading);
  });
}

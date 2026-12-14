// Shared review F27 (2026-12-14): the slide-over's title was one line and
// ellipsised, so 'Record load — CK 84 RT GP' on a 380px panel at a raised
// text scale lost the plate — the one part of the title that says WHICH
// truck the panel is about. Two lines before it gives up.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/core/design/components/ml_components.dart';
import 'package:flutter_application_1/core/theme/app_theme.dart';

import '../../test_helpers/real_fonts.dart';

void main() {
  setUpAll(loadRealFonts);

  testWidgets('a long slide-over title wraps instead of losing its end',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    const title = 'Record load — CK 84 RT GP · Iron Hills Mining';
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.darkTheme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: const TextScaler.linear(1.3)),
        child: child!,
      ),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => showMlSlideOver<void>(context,
                title: title, child: const SizedBox()),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final p = tester.renderObject<RenderParagraph>(find.text(title));
    expect(p.didExceedMaxLines, isFalse, reason: 'the title was cut off');
  });
}

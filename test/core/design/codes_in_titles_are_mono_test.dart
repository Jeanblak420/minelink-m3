// Shared review F26 (2026-12-14): registration plates and document numbers
// were set in the sans inside dialog titles — 'Edit CK 84 RT GP',
// 'Waybill TRP-…' — while every table, pill and card in the product sets
// codes in JetBrains Mono (§5.3), because 0/O and 1/I are exactly what a
// weighbridge clerk must not misread. Read from the source of every titled
// site the review named, so a new interpolated title cannot slip back.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/core/design/components/ml_components.dart';
import 'package:flutter_application_1/core/theme/app_theme.dart';

void main() {
  testWidgets('MlCodedTitle sets the words in the title face and the code '
      'in mono', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.darkTheme,
      home: const Scaffold(
          body: MlCodedTitle(label: 'Edit', code: 'CK 84 RT GP')),
    ));
    final rich = tester.widget<RichText>(find.byType(RichText).first);
    final spans = <TextSpan>[];
    rich.text.visitChildren((s) {
      if (s is TextSpan && (s.text ?? '').isNotEmpty) spans.add(s);
      return true;
    });
    final code = spans.firstWhere((s) => s.text!.contains('CK 84'));
    final words = spans.firstWhere((s) => s.text!.contains('Edit'));
    expect(code.style?.fontFamily, MlTokens.fontMono);
    expect(words.style?.fontFamily, isNot(MlTokens.fontMono));
  });

  test('no dialog title interpolates a code into plain text', () {
    final offenders = <String>[];
    final pattern = RegExp(
        r"""title: (const )?(Text\()?'[^']*\$\{?[\w.!]*(vehicleRegistrationNumber|referenceNumber|\.reg\b|waybillNumber)""");
    for (final f in Directory('lib/features')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (!pattern.hasMatch(lines[i])) continue;
        // showMlSlideOver keeps a plain `title:` as the barrier's spoken
        // label; what it DRAWS comes from `titleCode:` beside it.
        final near = lines.skip(i).take(4).join('\n');
        if (near.contains('titleCode:')) continue;
        offenders.add('${f.path}:${i + 1}');
      }
    }
    expect(offenders, isEmpty);
  });
}

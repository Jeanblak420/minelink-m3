import 'package:flutter/material.dart';

import 'package:flutter_application_1/core/design/tokens/m3/ml_typography.dart';

/// A title that names a record by its code — "Edit CK 84 RT GP",
/// "Waybill TRP-20261214-0042" — with the words in the surrounding title face
/// and the code in JetBrains Mono, as every table, pill and card already sets
/// codes (§5.3; shared review F26, 2026-12-14). 0/O and 1/I are exactly what
/// somebody reading a plate off a dialog must not confuse.
///
/// Takes the style the title would otherwise have (DefaultTextStyle — an
/// AlertDialog's title style when used as `title:`), so it drops in wherever a
/// `Text` title was.
class MlCodedTitle extends StatelessWidget {
  const MlCodedTitle({
    super.key,
    required this.label,
    required this.code,
    this.separator = ' ',
    this.style,
    this.maxLines,
  });

  /// The words: "Edit", "Record load", "Waybill".
  final String label;

  /// The code. Empty or blank renders the label alone.
  final String? code;

  /// Between them: ' ' by default, ' — ' where the label is a phrase.
  final String separator;

  /// Overrides the inherited title style for the words.
  final TextStyle? style;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final base = style ?? DefaultTextStyle.of(context).style;
    final c = code?.trim() ?? '';
    return Text.rich(
      TextSpan(
        style: base,
        children: [
          TextSpan(text: label),
          if (c.isNotEmpty) ...[
            TextSpan(text: separator),
            TextSpan(
              text: c,
              style: context.mlText.code(
                color: base.color,
                size: (base.fontSize ?? 18) * 0.92,
                weight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
    );
  }
}

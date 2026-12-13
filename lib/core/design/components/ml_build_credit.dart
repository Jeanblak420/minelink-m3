import 'package:flutter/material.dart';

import 'package:flutter_application_1/core/design/tokens/ml_tokens.dart';

/// "Designed & Developed with ♥ by Cyber House".
///
/// Requested by Jean on 2026-12-14 for the foot of the app: the sign-in screen
/// and the signed-in shell. The marketing site at minelink.org carries the same
/// line in its footer (`SiteFooter.dc.html`, `.ml-ft__credit`). Keep the wording
/// identical in both places.
///
/// Plain text on purpose. There is no link: cyberhouse.co.za served a bare
/// directory listing when this was added, and a credit that opens that is
/// worse than one that opens nothing.
class MlBuildCredit extends StatelessWidget {
  const MlBuildCredit({
    super.key,
    this.fontSize = 12,
    this.textColor,
    this.nameColor,
  });

  final double fontSize;

  /// The muted words. Defaults to the theme's `onSurfaceVariant`.
  final Color? textColor;

  /// "Cyber House". Defaults to the theme's `onSurface`.
  final Color? nameColor;

  static const String label = 'Designed & Developed with love by Cyber House';

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = textColor ?? scheme.onSurfaceVariant;
    final strong = nameColor ?? scheme.onSurface;

    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Text.rich(
        TextSpan(
          children: [
            const TextSpan(text: 'Designed & Developed with '),
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Icon(
                Icons.favorite_rounded,
                size: fontSize + 1,
                color: MlTokens.red500,
              ),
            ),
            const TextSpan(text: ' by '),
            TextSpan(
              text: 'Cyber House',
              style: TextStyle(color: strong, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        textAlign: TextAlign.center,
        style: TextStyle(
          fontFamily: MlTokens.fontSans,
          fontSize: fontSize,
          height: 1.4,
          color: muted,
        ),
      ),
    );
  }
}

/// The signed-in shell's footer strip: the credit, centred, on a hairline.
class MlShellFooter extends StatelessWidget {
  const MlShellFooter({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.5)),
        ),
      ),
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Center(child: MlBuildCredit(fontSize: 11)),
      ),
    );
  }
}

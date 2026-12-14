import 'package:flutter/material.dart';
import 'package:flutter_application_1/core/theme/app_theme.dart';
import 'package:flutter_application_1/core/design/tokens/ml_tokens.dart';
import 'package:flutter_application_1/core/design/components/ml_build_credit.dart';
import 'package:flutter_application_1/core/widgets/minelink_logo.dart';
import 'package:flutter_application_1/core/design/tokens/ml_auth_tokens.dart';
import 'package:flutter_application_1/features/auth/widgets/signin/minelink_signin_brand.dart';

/// MineLink auth chrome for every page beside the sign-in screen: forgot
/// password, reset password, the WhatsApp code and the forced password
/// change. Auth is always dark regardless of the app theme.
///
/// ONE FAMILY WITH THE SIGN-IN (shared review F1 F2 F4, 2026-12-14). The wide
/// layout mounts the sign-in's own [MlBrandPanel] at the same 46/54 split —
/// it used to be a hand-made copy in flat sans (no gold serif accent, no mono
/// figures) — and the title is set in the sign-in card's voice, centred under
/// the centred mark. The Cyber House credit sits at the foot, as on the
/// sign-in. Pinned by test/features/auth/auth_shell_family_test.dart.
class AuthShell extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;
  final Widget? footer;
  final bool showBackButton;
  final VoidCallback? onBack;

  const AuthShell({
    super.key,
    required this.title,
    required this.subtitle,
    required this.child,
    this.footer,
    this.showBackButton = false,
    this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    // Force dark styling for the whole auth surface (mock): controls, text
    // and MlSemantic all resolve dark inside this subtree.
    return Theme(
      data: AppTheme.darkTheme,
      child: Builder(builder: _buildShell),
    );
  }

  Widget _buildShell(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = MlSemantic.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 980;

    final form = SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 32),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showBackButton)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: onBack,
                  icon: const Icon(Icons.chevron_left_rounded, size: 18),
                  label: const Text('Back'),
                  style: TextButton.styleFrom(
                    foregroundColor: semantic.textMuted,
                    padding: EdgeInsets.zero,
                  ),
                ),
              ),
            const SizedBox(height: 8),
            // Chain-link mark headers the form (full logo on phones, where
            // there is no brand rail).
            Center(
              child: wide
                  ? const MineLinkMark(size: 140, onDark: true)
                  : const MineLinkLogo(height: 132, onDark: true),
            ),
            const SizedBox(height: 26),
            // The sign-in card's title voice ("Welcome back"), centred.
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: MlAuth.sans,
                fontSize: 25,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.75,
                color: MlAuth.inkHi,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontSize: 14,
                height: 1.6,
                color: MlAuth.shellInkMid,
              ),
            ),
            const SizedBox(height: 28),
            child,
            if (footer != null) ...[
              const SizedBox(height: 28),
              footer!,
            ],
            const SizedBox(height: 32),
            const MlBuildCredit(
              fontSize: 11,
              textColor: MlAuth.inkXlo,
              nameColor: MlAuth.inkHi,
            ),
          ],
        ),
      ),
    );

    return Scaffold(
      backgroundColor: MlAuth.shellSurface,
      body: wide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Expanded(flex: 46, child: MlBrandPanel()),
                Expanded(flex: 54, child: Center(child: form)),
              ],
            )
          : Center(child: form),
    );
  }
}

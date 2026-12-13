import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_application_1/core/design/tokens/m3/ml_typography.dart';
import 'package:flutter_application_1/features/auth/providers/auth_state.dart';
import 'package:flutter_application_1/features/auth/widgets/auth_shell.dart';
import 'package:flutter_application_1/core/utils/validators.dart';
import 'package:flutter_application_1/core/routing/app_router.dart';
import 'package:flutter_application_1/core/utils/logger.dart';
import 'package:flutter_application_1/core/design/components/ml_components.dart';

/// Sets a new password after a recovery email.
///
/// Two ways in, because the email carries both (recovery template, 2026-12-14):
///
/// * **the link** — `#/reset-password?token_hash=…`, which passes [tokenHash].
///   Only the new password is asked for.
/// * **the code** — the 8 digits printed in the same email, typed here. This is
///   the only way in on Android and Windows, where no link can open the app.
///   [email] pre-fills the address when the user arrives from "Check your
///   email".
///
/// The recovery is verified once and then remembered for this screen: the
/// token is single-use, so a password the server rejects (too weak, same as
/// the old one) must be retried without verifying again.
class ResetPasswordScreen extends ConsumerStatefulWidget {
  final String? tokenHash;
  final String? email;

  const ResetPasswordScreen({super.key, this.tokenHash, this.email});

  bool get usesLink => tokenHash != null && tokenHash!.isNotEmpty;

  @override
  ConsumerState<ResetPasswordScreen> createState() =>
      _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  static const _expiredMessage =
      'This reset link or code is invalid or has expired. Please request a new one.';

  final _logger = LoggerFactory.getLogger('ResetPasswordScreen');
  final _formKey = GlobalKey<FormState>();
  late final _emailController = TextEditingController(text: widget.email);
  final _codeController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _isLoading = false;
  bool _verified = false;
  String? _errorMessage;
  bool _resetSuccess = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _codeController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final auth = ref.read(authStateProvider.notifier);
    try {
      if (!_verified) {
        await auth.verifyPasswordRecovery(
          tokenHash: widget.tokenHash,
          email: _emailController.text,
          code: _codeController.text,
        );
        _verified = true;
      }
      await auth.setNewPassword(_passwordController.text);
      _logger.i('Password reset successful');
      if (mounted) setState(() => _resetSuccess = true);
    } catch (e) {
      _logger.w('Password reset failed: ${e.runtimeType}');
      if (mounted) setState(() => _errorMessage = _messageFor(e));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// A fixed sentence for every failure — never the server's own text.
  String _messageFor(Object e) {
    if (e is TimeoutException) {
      return 'MineLink took too long to answer. Check your connection and try again.';
    }
    if (!_verified) return _expiredMessage;
    final raw = e.toString().toLowerCase();
    if (raw.contains('different from the old')) {
      return 'Your new password must be different from your old one.';
    }
    if (raw.contains('weak') || raw.contains('at least')) {
      return 'That password is too weak. Please choose a stronger one.';
    }
    return 'Your password could not be changed. Please try again.';
  }

  @override
  Widget build(BuildContext context) {
    return AuthShell(
      title: _resetSuccess ? 'Password updated' : 'Create a new password',
      subtitle: _resetSuccess
          ? 'Your password has been changed and you are signed in.'
          : widget.usesLink
          ? 'Choose a strong password for your account.'
          : 'Enter the 8-digit code from the email we sent you, then choose a new password.',
      showBackButton: true,
      onBack: () => AppRouter.router.go('/login'),
      child: _resetSuccess ? _buildSuccessMessage() : _buildForm(),
    );
  }

  Widget _buildForm() {
    final showExpiredAction = _errorMessage == _expiredMessage;
    return Form(
      key: _formKey,
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!widget.usesLink) ...[
              TextFormField(
                controller: _emailController,
                enabled: !_verified,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                enableSuggestions: false,
                validator: Validators.validateEmail,
                autofillHints: const [AutofillHints.email],
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _codeController,
                enabled: !_verified,
                decoration: const InputDecoration(
                  labelText: 'Code from the email',
                  prefixIcon: Icon(Icons.pin_outlined),
                ),
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(10),
                ],
                validator: (value) {
                  final v = value?.trim() ?? '';
                  if (v.length < 6) return 'Enter the code from the email';
                  return null;
                },
                autofillHints: const [AutofillHints.oneTimeCode],
              ),
              const SizedBox(height: 16),
            ],
            TextFormField(
              controller: _passwordController,
              decoration: InputDecoration(
                labelText: 'New password',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  tooltip: _obscurePassword ? 'Show password' : 'Hide password',
                  icon: Icon(
                    _obscurePassword ? Icons.visibility_off : Icons.visibility,
                  ),
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                ),
              ),
              obscureText: _obscurePassword,
              validator: Validators.validatePassword,
              autofillHints: const [AutofillHints.newPassword],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _confirmPasswordController,
              decoration: InputDecoration(
                labelText: 'Confirm new password',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  tooltip: _obscureConfirmPassword
                      ? 'Show password'
                      : 'Hide password',
                  icon: Icon(
                    _obscureConfirmPassword
                        ? Icons.visibility_off
                        : Icons.visibility,
                  ),
                  onPressed: () => setState(
                    () => _obscureConfirmPassword = !_obscureConfirmPassword,
                  ),
                ),
              ),
              obscureText: _obscureConfirmPassword,
              onFieldSubmitted: (_) => _isLoading ? null : _submit(),
              validator: (value) {
                if (value != _passwordController.text) {
                  return 'Passwords do not match';
                }
                return null;
              },
              autofillHints: const [AutofillHints.newPassword],
            ),
            const SizedBox(height: 24),
            if (_errorMessage != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Column(
                  children: [
                    Text(
                      _errorMessage!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    if (showExpiredAction)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: TextButton(
                          onPressed: () =>
                              AppRouter.router.go('/forgot-password'),
                          child: const Text('Request a new email'),
                        ),
                      ),
                  ],
                ),
              ),
            MlButton.primary(
              label: _isLoading ? 'Saving…' : 'Set new password',
              expand: true,
              onPressed: _isLoading ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSuccessMessage() {
    final semantic = MlSemantic.of(context);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const MlIconWell(
          icon: Icons.check_circle_outline,
          tone: MlTone.done,
          size: 64,
        ),
        const SizedBox(height: 16),
        Text(
          'Use your new password the next time you sign in.',
          textAlign: TextAlign.center,
          style: context.mlText.bodyLarge.copyWith(color: semantic.textBody),
        ),
        const SizedBox(height: 24),
        // `/login` with a session is the router's "where does this user
        // belong" address: it applies every gate and lands on their dashboard.
        MlButton.primary(
          label: 'Continue to MineLink',
          expand: true,
          onPressed: () => AppRouter.router.go('/login'),
        ),
      ],
    );
  }
}

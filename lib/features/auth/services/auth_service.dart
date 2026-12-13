import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_application_1/core/config/supabase_config.dart';
import 'package:flutter_application_1/core/services/cache_service.dart';
import 'package:flutter_application_1/core/utils/error_handler.dart';
import 'package:flutter_application_1/core/utils/logger.dart';
import 'package:flutter_application_1/features/auth/models/user_type.dart';
import 'package:flutter_application_1/features/auth/utils/whatsapp_identity.dart';

class AuthService {
  /// [client] is for tests; the app always uses [SupabaseConfig.client].
  AuthService({SupabaseClient? client})
      : _supabase = client ?? SupabaseConfig.client;

  final SupabaseClient _supabase;
  final _logger = LoggerFactory.getLogger('AuthService');

  String _buildDisplayName(UserType userType, Map<String, dynamic> profile) {
    if (userType.isCompany) {
      return (profile['company_name'] as String? ?? '').trim();
    }

    final firstName = (profile['first_name'] as String? ?? '').trim();
    final lastName = (profile['last_name'] as String? ?? '').trim();
    return '$firstName $lastName'.trim();
  }

  Future<void> _completeSignup({
    required UserType userType,
    required Map<String, dynamic> profile,
  }) async {
    if (userType.isCompany) {
      await _supabase.rpc(
        'complete_company_signup',
        params: {
          'company_name': profile['company_name'],
          'whatsapp_number': profile['whatsapp_number'],
          'org_type': profile['org_type'],
          'ceo_first_name': profile['ceo_first_name'],
          'ceo_last_name': profile['ceo_last_name'],
        },
      );
      return;
    }

    await _supabase.rpc(
      'complete_employee_signup',
      params: {
        'first_name': profile['first_name'],
        'last_name': profile['last_name'],
        'whatsapp_number': profile['whatsapp_number'],
        'is_south_african_citizen': profile['is_south_african_citizen'] ?? true,
        'id_number': profile['id_number'],
        'passport_or_workers_permit': profile['passport_or_workers_permit'],
        'license_document': profile['license_document'],
      },
    );
  }

  Future<AuthResponse> signUp({
    required String email,
    required String password,
    required UserType userType,
    required Map<String, dynamic> profile,
  }) async {
    try {
      _logger.i('Starting signup process for ${userType.name}');
      _logger.d('Profile data: $profile');

      if (userType == UserType.employee) {
        await CacheService.clearEmployeeCache();
      }

      final displayName = _buildDisplayName(userType, profile);

      final response = await _supabase.auth.signUp(
        email: email,
        password: password,
        data: {'user_type': userType.name, 'display_name': displayName},
      );

      if (response.user == null) {
        throw Exception(
          'Failed to create user account. Please try again with a different email.',
        );
      }

      await _completeSignup(userType: userType, profile: profile);

      _logger.i('Signup completed successfully');
      return response;
    } catch (e) {
      final errorString = e.toString().toLowerCase();
      if (errorString.contains('already registered') ||
          errorString.contains('user_already_exists') ||
          errorString.contains('email already exists') ||
          errorString.contains(
            'duplicate key value violates unique constraint',
          )) {
        throw Exception(
          'This email is already registered. Please use a different email or try logging in.',
        );
      }

      if (e is AuthException) {
        throw Exception(e.message);
      }

      _logger.e('Signup error: $e');
      throw _handleError(e);
    }
  }

  /// How long any single auth call may take before it is reported as a failure.
  ///
  /// Without it, a stalled auth service leaves the sign-in button reading
  /// **"Signing in…" forever** — no error, no way to retry, nothing to tell the
  /// user whether their password was even wrong. Observed on 2026-08-16:
  /// `POST /auth/v1/token?grant_type=password` sat `pending` indefinitely while
  /// the screen said "Signing in…".
  ///
  /// Twenty seconds is generous for an auth round trip on a bad mobile
  /// connection — which the drivers this ships to will be on — and short enough
  /// that the user gets an answer rather than a spinner.
  static const authTimeout = Duration(seconds: 20);

  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    try {
      return await _supabase.auth
          .signInWithPassword(
            email: email.trim().toLowerCase(),
            password: password,
          )
          .timeout(authTimeout);
    } on TimeoutException {
      // Deliberately NOT "wrong password". The request never got an answer, so
      // the one thing we know is that we do not know — and telling somebody
      // their password is wrong when it may be right sends them off resetting a
      // credential that works.
      throw Exception(
        'Signing in is taking longer than expected. Check your connection and '
        'try again — your password has not been rejected.',
      );
    } catch (e) {
      throw _handleError(e);
    }
  }

  /// Signs in with a WhatsApp number and password.
  ///
  /// The number names the account through its phone (Supabase's password
  /// grant takes `phone` as well as `email`), which works for EVERY account
  /// whose WhatsApp sign-in is set up — including one whose email is a real
  /// address, which number sign-in used to miss entirely (2026-10-24, the
  /// login-methods work). Only when that is refused does it fall back to the
  /// placeholder `wa-<digits>@wa.mineralguide.com`, the older way an account
  /// created from a number was named. A wrong password is therefore tried
  /// twice; both answers are the same "invalid credentials".
  Future<AuthResponse> signInWithWhatsappNumber({
    required String whatsappNumber,
    required String password,
  }) async {
    final phone = whatsappToE164(whatsappNumber);
    final placeholder = whatsappAuthEmail(whatsappNumber);
    if (phone.isEmpty || placeholder.isEmpty) {
      throw Exception('Enter your email address or WhatsApp number.');
    }
    try {
      try {
        return await _supabase.auth
            .signInWithPassword(phone: phone, password: password)
            .timeout(authTimeout);
      } on AuthException catch (e) {
        // Anything other than "those credentials don't match" (rate limit,
        // server fault) is the real answer; a second attempt would hide it.
        final refused = e.code == 'invalid_credentials' ||
            e.message.toLowerCase().contains('invalid login credentials');
        if (!refused) rethrow;
        return await _supabase.auth
            .signInWithPassword(email: placeholder, password: password)
            .timeout(authTimeout);
      }
    } on TimeoutException {
      throw Exception(
        'Signing in is taking longer than expected. Check your connection and '
        'try again — your password has not been rejected.',
      );
    } catch (e) {
      throw _handleError(e);
    }
  }

  /// Sends a WhatsApp OTP to [whatsappNumber] via Supabase phone auth.
  /// Supabase generates the code and fires the Send-SMS hook, which delivers
  /// it over WhatsApp via the Meta Cloud API (configured in Edge Function).
  ///
  /// [shouldCreateUser] is false: these accounts are created only by the admin
  /// flow, so an unknown number must NOT silently create a new account
  /// (prevents account enumeration / accidental signups).
  Future<void> sendWhatsappOtp(String whatsappNumber) async {
    final phone = whatsappToE164(whatsappNumber);
    if (phone.isEmpty) {
      throw Exception('Enter a valid WhatsApp number.');
    }
    try {
      await _supabase.auth
          .signInWithOtp(phone: phone, shouldCreateUser: false)
          .timeout(authTimeout);
    } on TimeoutException {
      // Rethrown with its TYPE intact. `_handleError` would wrap it in a plain
      // Exception, and `friendlyError` — which is what the screens call — keys
      // its good sentence ("The server took too long to respond") off the type.
      // Wrapping it costs the user the one message that says what happened.
      rethrow;
    } catch (e) {
      throw _handleError(e);
    }
  }

  /// Verifies the WhatsApp OTP [token] for [whatsappNumber], establishing a
  /// session on success.
  Future<AuthResponse> verifyWhatsappOtp({
    required String whatsappNumber,
    required String token,
  }) async {
    final phone = whatsappToE164(whatsappNumber);
    try {
      return await _supabase.auth
          .verifyOTP(phone: phone, token: token.trim(), type: OtpType.sms)
          .timeout(authTimeout);
    } on TimeoutException {
      rethrow;
    } catch (e) {
      throw _handleError(e);
    }
  }

  Future<void> signOut() async {
    try {
      // A sign-out that hangs is worse than one that fails: the user is
      // trying to LEAVE, often on somebody else's device. The local session is
      // cleared either way by `onAuthStateChange`, so an unanswered request
      // must not hold them on screen.
      await _supabase.auth.signOut().timeout(authTimeout);
    } on TimeoutException {
      rethrow;
    } catch (e) {
      throw _handleError(e);
    }
  }

  /// Sends the recovery email.
  ///
  /// No `redirectTo`: the recovery template (Supabase Auth config, set
  /// 2026-12-14) builds its own link from the Site URL and `{{ .TokenHash }}`
  /// — `https://minelink.org/app/#/reset-password?token_hash=…&type=recovery`
  /// — and prints the 8-digit `{{ .Token }}` beside it. A token hash is
  /// verified by [verifyPasswordRecovery] in whatever browser opens it, so the
  /// link works on a different device from the one that asked for it, which
  /// the old PKCE `?code=` redirect could never do. The code is what the
  /// Android and Windows apps use: they have no address a link could open.
  Future<void> resetPassword(String email) async {
    try {
      await _supabase.auth
          .resetPasswordForEmail(email.trim())
          .timeout(authTimeout);
    } on TimeoutException {
      rethrow;
    } catch (e) {
      throw _handleError(e);
    }
  }

  /// Proves the recovery, from the emailed link ([tokenHash]) or from the
  /// emailed code ([email] + [code]). On success the user is signed in, which
  /// is what lets [setNewPassword] run.
  ///
  /// Deliberately separate from [setNewPassword]: the token is single-use, so
  /// verifying again after a rejected password would fail with "expired" and
  /// send the user back for a new email for no reason.
  Future<void> verifyPasswordRecovery({
    String? tokenHash,
    String? email,
    String? code,
  }) async {
    final AuthResponse response;
    try {
      if (tokenHash != null && tokenHash.isNotEmpty) {
        response = await _supabase.auth
            .verifyOTP(type: OtpType.recovery, tokenHash: tokenHash)
            .timeout(authTimeout);
      } else {
        response = await _supabase.auth
            .verifyOTP(
              type: OtpType.recovery,
              email: (email ?? '').trim(),
              token: (code ?? '').replaceAll(RegExp(r'\s'), ''),
            )
            .timeout(authTimeout);
      }
    } on TimeoutException {
      rethrow;
    } catch (_) {
      throw Exception(
        'This reset link or code is invalid or has expired. Please request a new one.',
      );
    }
    if (response.session == null) {
      throw Exception(
        'This reset link or code is invalid or has expired. Please request a new one.',
      );
    }
  }

  /// Sets the signed-in user's password. Call after [verifyPasswordRecovery].
  Future<void> setNewPassword(String newPassword) async {
    try {
      await _supabase.auth
          .updateUser(UserAttributes(password: newPassword))
          .timeout(authTimeout);
    } on TimeoutException {
      rethrow;
    } catch (e) {
      throw _handleError(e);
    }
  }

  Future<UserType?> getUserType(String userId) async {
    try {
      final profile = await _supabase
          .from('profiles')
          .select('user_type')
          .eq('id', userId)
          .maybeSingle();

      final profileUserType = profile?['user_type'] as String?;
      if (profileUserType == UserType.company.name) {
        return UserType.company;
      }
      if (profileUserType == UserType.employee.name) {
        return UserType.employee;
      }

      final companyResults = await _supabase
          .from('companies')
          .select('id')
          .eq('user_id', userId);
      if (companyResults.isNotEmpty) {
        return UserType.company;
      }

      final employeeResults = await _supabase
          .from('employees')
          .select('id')
          .eq('user_id', userId);
      if (employeeResults.isNotEmpty) {
        return UserType.employee;
      }

      return null;
    } catch (e) {
      _logger.e('Error determining user type: ${e.toString()}');
      return null;
    }
  }

  Exception _handleError(dynamic error) {
    final errorMessage = ErrorHandler.getErrorMessage(error);
    return Exception(errorMessage);
  }

  Future<bool> checkIfUserExists(String email) async {
    try {
      final response = await _supabase.rpc(
        'check_email_registered',
        params: {'target_email': email.trim().toLowerCase()},
      );
      return response == true;
    } catch (e) {
      _logger.w('Error checking whether email exists: $e');
      return false;
    }
  }
}

final authServiceProvider = Provider<AuthService>((ref) => AuthService());

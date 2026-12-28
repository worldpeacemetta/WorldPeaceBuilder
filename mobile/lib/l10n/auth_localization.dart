import 'package:supabase_flutter/supabase_flutter.dart';

import 'app_localizations.dart';

/// Keep recognized server failures actionable without displaying raw backend text.
String localizedAuthError(AppLocalizations l10n, AuthException error,
    {required bool signingUp}) {
  if (error.message.startsWith('Username not found.')) {
    return l10n.usernameNotFoundTrySigningInWithYourEmail;
  }
  final minimum = RegExp(r'at least (\d+) characters', caseSensitive: false)
      .firstMatch(error.message);
  if (error is AuthWeakPasswordException ||
      error.code == 'weak_password' ||
      minimum != null) {
    final messages = <String>[];
    final length = int.tryParse(minimum?.group(1) ?? '');
    final reasons =
        error is AuthWeakPasswordException ? error.reasons : <String>[];
    if (length != null && length > 0) {
      messages.add(l10n.authPasswordMinimum(length));
    } else if (reasons.contains('length')) {
      messages.add(l10n.authPasswordLonger);
    }
    if (reasons.contains('characters')) {
      messages.add(l10n.authPasswordCharacters);
    }
    if (reasons.contains('pwned')) {
      messages.add(l10n.authPasswordCompromised);
    }
    return messages.isEmpty ? l10n.authWeakPassword : messages.join(' ');
  }
  return switch (error.code) {
    'invalid_credentials' => l10n.authInvalidCredentials,
    'email_not_confirmed' => l10n.authEmailNotConfirmed,
    'user_already_exists' || 'email_exists' => l10n.authAccountExists,
    'email_address_invalid' ||
    'email_address_not_authorized' =>
      l10n.authInvalidEmail,
    'signup_disabled' => l10n.authSignupDisabled,
    'over_email_send_rate_limit' ||
    'over_request_rate_limit' =>
      l10n.authRateLimited,
    'user_banned' => l10n.authAccountUnavailable,
    _ => signingUp ? l10n.authSignupFailed : l10n.authenticationFailed,
  };
}

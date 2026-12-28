import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:macrotracker_mobile/l10n/auth_localization.dart';
import 'package:macrotracker_mobile/l10n/app_localizations_en.dart';
import 'package:macrotracker_mobile/l10n/app_localizations_fr.dart';

void main() {
  final french = AppLocalizationsFr();
  final english = AppLocalizationsEn();
  test('password minimum remains actionable in both languages', () {
    const error = AuthException('Password should be at least 8 characters.',
        code: 'weak_password');
    expect(localizedAuthError(french, error, signingUp: true),
        'Utilisez un mot de passe d’au moins 8 caractères.');
    expect(localizedAuthError(english, error, signingUp: true),
        'Use a password with at least 8 characters.');
    const legacy = AuthException('Password should be at least 6 characters.');
    expect(localizedAuthError(french, legacy, signingUp: true),
        contains('6 caractères'));
  });
  test('weak password reasons explain required changes', () {
    final error = AuthWeakPasswordException(
        message: 'Weak password',
        statusCode: '422',
        reasons: ['length', 'characters', 'pwned']);
    final text = localizedAuthError(french, error, signingUp: true);
    expect(text, contains('plus long'));
    expect(text, contains('types de caractères'));
    expect(text, contains('fuite de données'));
  });
  test('recognized email and sign-in failures have specific messages', () {
    for (final (code, fragment) in [
      ('email_not_confirmed', 'Confirmez'),
      ('email_exists', 'déjà'),
      ('invalid_credentials', 'incorrect'),
      ('over_request_rate_limit', 'Patientez')
    ]) {
      expect(
          localizedAuthError(
              french, AuthException('Raw server text', code: code),
              signingUp: true),
          contains(fragment));
    }
  });
  test('unknown errors preserve the sign-up or sign-in context', () {
    const error = AuthException('Untranslated unknown backend text',
        code: 'future_error');
    expect(localizedAuthError(french, error, signingUp: true),
        'Impossible de créer votre compte. Réessayez.');
    expect(localizedAuthError(french, error, signingUp: false),
        french.authenticationFailed);
  });
}

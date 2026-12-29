import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:macrotracker_mobile/providers/auth_provider.dart' as account;
import 'package:macrotracker_mobile/screens/auth_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macrotracker_mobile/l10n/localization.dart';
import 'package:macrotracker_mobile/providers/settings_provider.dart';
import 'package:macrotracker_mobile/screens/onboarding/onboarding_screen.dart';
import 'package:macrotracker_mobile/screens/password_recovery.dart';
import 'package:macrotracker_mobile/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  for (final dark in [false, true]) {
    for (final reset in [false, true]) {
      testWidgets('recovery palette dark=$dark reset=$reset', (tester) async {
        await tester.pumpWidget(ProviderScope(
            child: MaterialApp(
                theme: dark ? AppTheme.dark : AppTheme.light,
                home: PasswordRecovery(reset: reset))));
        final theme = Theme.of(tester.element(find.byType(FilledButton)));
        expect(theme.scaffoldBackgroundColor,
            Color(dark ? 0xFF221A17 : 0xFFF7EFE2));
        expect(
            theme.colorScheme.primary, Color(dark ? 0xFFF39579 : 0xFFA93625));
      });
    }
  }

  testWidgets('invalid emails do not request recovery', (tester) async {
    await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: PasswordRecovery())));
    await tester.tap(find.text('Send link'));
    await tester.pump();
    expect(find.text('Invalid email address'), findsOneWidget);
  });

  testWidgets('welcome language switches before the first question',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    http.Request? signup;
    await Supabase.initialize(
        httpClient: MockClient((request) async {
          signup = request;
          return http.Response(
              '{"id":"test","aud":"authenticated","created_at":"2026-01-01T00:00:00Z"}',
              200);
        }),
        url: 'https://example.test',
        anonKey: 'test-key',
        authOptions: const FlutterAuthClientOptions(
            detectSessionInUri: false,
            autoRefreshToken: false,
            localStorage: EmptyLocalStorage()));
    addTearDown(() => Supabase.instance.dispose());
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final container = ProviderContainer();
    addTearDown(container.dispose);
    Widget host(Widget screen) => UncontrolledProviderScope(
        container: container,
        child: Consumer(
            builder: (_, ref, child) => MaterialApp(
                theme: AppTheme.light,
                debugShowCheckedModeBanner: false,
                locale: Locale(ref.watch(settingsProvider).language),
                supportedLocales: AppLocalizations.supportedLocales,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                home: screen)));
    await tester.pumpWidget(host(const AuthScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Français'));
    await tester.pumpAndSettle();
    expect(find.text('Mon journal alimentaire'), findsOneWidget);
    expect(find.text('Mot de passe oublié ?'), findsOneWidget);
    await account.signUp(
        username: 'camille',
        email: 'camille@example.test',
        password: 'test-password',
        language: container.read(settingsProvider).language);
    expect(jsonDecode(signup!.body)['data']['language'], 'fr');
    expect(signup!.url.queryParameters['redirect_to'],
        'com.worldpeacemetta.macrotracker://confirm');
    await tester.pumpWidget(host(const OnboardingScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Bien manger,\nà votre façon.'), findsOneWidget);
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.text('Get started'), findsOneWidget);
    await tester.tap(find.text('Français'));
    await tester.pumpAndSettle();
    expect(find.text('Get started'), findsNothing);
    expect(
        find.text(
            AppLocalizations.of(tester.element(find.byType(OnboardingScreen)))
                .getStarted),
        findsOneWidget);
  });
}

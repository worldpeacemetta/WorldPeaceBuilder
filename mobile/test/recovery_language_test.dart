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
    await Supabase.initialize(
        url: 'https://example.test',
        anonKey: 'test-key',
        authOptions: const FlutterAuthClientOptions(
            detectSessionInUri: false,
            autoRefreshToken: false,
            localStorage: EmptyLocalStorage()));
    addTearDown(() => Supabase.instance.dispose());
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(ProviderScope(
        child: Consumer(
            builder: (_, ref, child) => MaterialApp(
                theme: AppTheme.light,
                debugShowCheckedModeBanner: false,
                locale: Locale(ref.watch(settingsProvider).language),
                supportedLocales: AppLocalizations.supportedLocales,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                home: const OnboardingScreen()))));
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

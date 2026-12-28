import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macrotracker_mobile/theme.dart';
import 'package:macrotracker_mobile/l10n/localization.dart';
import 'package:macrotracker_mobile/widgets/biometric_lock.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Only a successful biometric prompt reveals a protected session',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'atable.biometricUnlock.account': true,
    });
    const channel = MethodChannel('atable/biometrics');
    final messenger = tester.binding.defaultBinaryMessenger;
    var authenticated = false;
    messenger.setMockMethodCallHandler(channel, (_) async => authenticated);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: BiometricLock(
        userId: 'account',
        signOut: () async {},
        onUnlocked: () {},
        child: const Scaffold(body: Text('Private journal')),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Private journal'), findsNothing);

    authenticated = true;
    await tester.tap(find.text('Unlock with fingerprint'));
    await tester.pumpAndSettle();
    expect(find.text('Private journal'), findsOneWidget);
  });
  testWidgets(
      'native prompt receives French text even when Android uses English',
      (tester) async {
    SharedPreferences.setMockInitialValues(
        {'atable.biometricUnlock.account': true});
    const channel = MethodChannel('atable/biometrics');
    final messenger = tester.binding.defaultBinaryMessenger;
    Map<dynamic, dynamic>? prompt;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'authenticate') prompt = call.arguments as Map;
      return false;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        theme: AppTheme.light,
        home: BiometricLock(
            userId: 'account',
            signOut: () async {},
            onUnlocked: () {},
            child: const Scaffold())));
    await tester.pumpAndSettle();
    expect(prompt, {'title': 'Déverrouiller À Table', 'cancel': 'Annuler'});
    expect(find.text('Déverrouiller par empreinte digitale'), findsWidgets);
  });
}

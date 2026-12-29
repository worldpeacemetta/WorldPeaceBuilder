import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macrotracker_mobile/screens/auth_screen.dart';
import 'package:macrotracker_mobile/theme.dart';
import 'package:macrotracker_mobile/widgets/at_table.dart';

void main() {
  testWidgets('À Table branding appears on sign-in', (tester) async {
    const updates = MethodChannel('atable/updates');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(updates, (_) async {
      return {'version': '1.0.9', 'code': 11};
    });
    addTearDown(() => messenger.setMockMethodCallHandler(updates, null));

    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(theme: AppTheme.light, home: const AuthScreen()),
    ));

    expect(find.text('À Table'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Sign In'), findsOneWidget);
    expect(tester.widget<Text>(find.text('À Table')).style?.fontFamily,
        'Instrument Serif');
    final scaffold = tester.element(find.byType(Scaffold));
    expect(Theme.of(scaffold).scaffoldBackgroundColor,
        AtTable.theme(AppTheme.light).scaffoldBackgroundColor);

    await tester.pumpAndSettle();
    final buildLabel = find.text('Version 1.0.9 · Build 11');
    expect(buildLabel, findsOneWidget);

    await tester.tap(find.text("Forgot password?"));
    await tester.pumpAndSettle();
    expect(find.text("Send link"), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text("Don't have an account? Sign up"));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Email'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Create Account'), findsOneWidget);

    expect(buildLabel, findsOneWidget);

    await tester.tap(find.text('Already have an account? Sign in'));
    await tester.pumpAndSettle();
    expect(buildLabel, findsOneWidget);
    expect(find.widgetWithText(TextField, 'Username or email'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Sign In'), findsOneWidget);
  });
}

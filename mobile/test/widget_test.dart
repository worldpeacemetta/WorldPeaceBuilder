import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macrotracker_mobile/screens/auth_screen.dart';
import 'package:macrotracker_mobile/theme.dart';

void main() {
  testWidgets('À Table branding appears on sign-in', (tester) async {
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(theme: AppTheme.light, home: const AuthScreen()),
    ));

    expect(find.text('À Table'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);
  });
}

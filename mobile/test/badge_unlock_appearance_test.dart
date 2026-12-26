import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macrotracker_mobile/models/badge.dart';
import 'package:macrotracker_mobile/providers/badges_provider.dart';
import 'package:macrotracker_mobile/theme.dart';
import 'package:macrotracker_mobile/widgets/at_table_badge.dart';
import 'package:macrotracker_mobile/widgets/badge_unlock_dialog.dart';
import 'package:macrotracker_mobile/widgets/badge_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _BadgesFixture extends BadgesNotifier {
  _BadgesFixture(super.ref);

  int dismissed = 0;

  @override
  Future<void> load() async {}

  @override
  void popQueue() => dismissed++;
}

void main() {
  testWidgets('Unlock retains confetti and motion in À table and Classic', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://example.test',
      anonKey: 'test-key',
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: false,
        localStorage: EmptyLocalStorage(),
      ),
    );
    addTearDown(() => Supabase.instance.dispose());
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    late _BadgesFixture fixture;
    final badge = kBadges.firstWhere((def) => def.stringId == 'recipe_first');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          badgesProvider.overrideWith((ref) => fixture = _BadgesFixture(ref))
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: [
                  for (final atTable in [true, false])
                    TextButton(
                      onPressed: () => showBadgeUnlockDialog(context, badge,
                          atTable: atTable),
                      child: Text(atTable ? 'Open À table' : 'Open Classic'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    for (final atTable in [true, false]) {
      await tester.tap(find.text(atTable ? 'Open À table' : 'Open Classic'));
      await tester.pump();
      expect(find.byType(ScaleTransition), findsWidgets);
      final confetti = find.byKey(const ValueKey('badge-unlock-confetti'));
      final start = tester.widget<CustomPaint>(confetti).painter!;
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.widget<CustomPaint>(confetti).painter!.shouldRepaint(start),
          isTrue);
      await tester.pumpAndSettle();
      expect(find.text('Home Chef'), findsOneWidget);
      expect(find.byType(atTable ? AtTableBadge : BadgeWidget), findsOneWidget);
      expect(find.textContaining(badge.desc), findsOneWidget);
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(confetti, findsNothing);
    }
    expect(fixture.dismissed, 2);
    expect(tester.takeException(), isNull);
  });
}

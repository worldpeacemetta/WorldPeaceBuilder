import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:macrotracker_mobile/models/badge.dart';
import 'package:macrotracker_mobile/models/entry.dart';
import 'package:macrotracker_mobile/models/food.dart';
import 'package:macrotracker_mobile/providers/badges_provider.dart';
import 'package:macrotracker_mobile/providers/entries_provider.dart';
import 'package:macrotracker_mobile/providers/log_history_provider.dart';
import 'package:macrotracker_mobile/providers/visual_style_provider.dart';
import 'package:macrotracker_mobile/screens/daily_log/day_detail_screen.dart';
import 'package:macrotracker_mobile/screens/daily_log/log_history_screen.dart';
import 'package:macrotracker_mobile/theme.dart';
import 'package:macrotracker_mobile/widgets/at_table_badge.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  testWidgets('À table shows scaled totals under each meal name', (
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
    await tester.binding.setSurfaceSize(const Size(430, 960));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final visualStyle = StateProvider((ref) => VisualStyle.atTable);
    final container = ProviderContainer(
      overrides: [
        visualStyleProvider.overrideWith((ref) => ref.watch(visualStyle)),
        entriesProvider.overrideWith(_DayEntries.new),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const DayDetailScreen(date: '2026-12-17'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final breakfast = find.text('Breakfast');
    final calories = find.text('460 kcal');
    final protein = find.text('Protein 28 g', findRichText: true);
    final macroBreakdown = find.text('Macro Breakdown');
    expect(find.text('Daily energy'), findsNothing);
    expect(
      tester.getTopLeft(find.text('Log food')).dy,
      lessThan(tester.getTopLeft(macroBreakdown).dy),
    );
    expect(
      tester.getTopLeft(macroBreakdown).dy,
      lessThan(tester.getTopLeft(breakfast).dy),
    );
    expect(protein, findsOneWidget);
    expect(find.text('·  Carbs 54 g', findRichText: true), findsOneWidget);
    expect(find.text('·  Fat 14 g', findRichText: true), findsOneWidget);
    expect(find.text('Protein 10 g', findRichText: true), findsOneWidget);
    expect(
      tester.getTopLeft(protein).dy,
      greaterThan(tester.getTopLeft(breakfast).dy),
    );
    expect(
      tester.getTopLeft(calories).dx,
      greaterThan(tester.getTopLeft(breakfast).dx),
    );

    for (final title in ['Meal Breakdown', 'Top Contributors', 'Macro Split']) {
      await tester.drag(find.byType(PageView), const Offset(-400, 0));
      await tester.pumpAndSettle();
      expect(find.text(title), findsOneWidget);
    }
    expect(find.text('Logged'), findsOneWidget);
    expect(find.text('Today'), findsNothing);

    expect(tester.takeException(), isNull);
    await tester.binding.setSurfaceSize(const Size(780, 960));
    container.read(visualStyle.notifier).state = VisualStyle.classic;
    await tester.pumpAndSettle();
    expect(protein, findsNothing);
    expect(find.textContaining('BREAKFAST'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Journal Today shows meal totals before opening the day', (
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
    await tester.binding.setSurfaceSize(const Size(430, 960));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, __) => const LogHistoryScreen()),
        GoRoute(
          path: '/log/:date',
          builder: (_, __) => const Scaffold(body: Text('Opened day')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          entriesProvider.overrideWith(_DayEntries.new),
          recentBadgesProvider.overrideWithValue([kBadges.first]),
          earnedBadgeCountProvider.overrideWithValue(1),
          loggedDatesProvider.overrideWith((_) async => const <String>[]),
        ],
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    final breakfast = find.text('Breakfast');
    final calories = find.text('460 kcal');
    final foodNames = find.text('Yogurt, Granola');
    final protein = find.text('Protein 28 g', findRichText: true);
    expect(protein, findsOneWidget);
    expect(find.text('·  Carbs 54 g', findRichText: true), findsOneWidget);
    expect(find.text('·  Fat 14 g', findRichText: true), findsOneWidget);
    expect(find.text('Protein 10 g', findRichText: true), findsOneWidget);
    expect(
      tester.getTopLeft(protein).dy,
      greaterThan(tester.getTopLeft(foodNames).dy),
    );
    expect(
      tester.getTopLeft(calories).dx,
      greaterThan(tester.getTopLeft(breakfast).dx),
    );

    final badge = tester.widget<AtTableBadge>(find.byType(AtTableBadge));
    expect(badge.def, kBadges.first);
    expect(badge.locked, isFalse);
    expect(find.widgetWithText(AppBar, 'À Table'), findsOneWidget);
    await tester.tap(breakfast);
    await tester.pumpAndSettle();
    expect(find.text('Opened day'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _DayEntries extends EntriesNotifier {
  _DayEntries(Ref ref, String date) : super(date, ref);

  @override
  Future<void> fetch() async {
    state = const AsyncData([
      Entry(
        id: 'a',
        date: '2026-12-17',
        foodId: 'yogurt',
        qty: 200,
        meal: 'breakfast',
        food: Food(
          id: 'yogurt',
          userId: 'test',
          name: 'Yogurt',
          unit: 'per100g',
          kcal: 80,
          protein: 10,
          carbs: 6,
          fat: 2,
        ),
      ),
      Entry(
        id: 'b',
        date: '2026-12-17',
        foodId: 'granola',
        qty: 1,
        meal: 'breakfast',
        food: Food(
          id: 'granola',
          userId: 'test',
          name: 'Granola',
          unit: 'perServing',
          kcal: 300,
          protein: 8,
          carbs: 42,
          fat: 10,
        ),
      ),
      Entry(
        id: 'c',
        date: '2026-12-17',
        foodId: 'sandwich',
        qty: 1,
        meal: 'lunch',
        food: Food(
          id: 'sandwich',
          userId: 'test',
          name: 'Sandwich',
          unit: 'perServing',
          kcal: 200,
          protein: 10,
          carbs: 25,
          fat: 5,
        ),
      ),
    ]);
  }
}

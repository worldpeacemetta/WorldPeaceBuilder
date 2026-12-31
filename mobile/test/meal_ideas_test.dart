import 'package:macrotracker_mobile/l10n/localization.dart';
import 'package:macrotracker_mobile/screens/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:macrotracker_mobile/core/utils.dart';
import 'package:macrotracker_mobile/models/entry.dart';
import 'package:macrotracker_mobile/models/food.dart';
import 'package:macrotracker_mobile/providers/entries_provider.dart';
import 'package:macrotracker_mobile/providers/foods_provider.dart';
import 'package:macrotracker_mobile/providers/settings_provider.dart';
import 'package:macrotracker_mobile/providers/smart_insight_provider.dart';
import 'package:macrotracker_mobile/screens/dashboard/widgets/meal_inspiration.dart';
import 'package:macrotracker_mobile/widgets/add_entry_sheet.dart';
import 'package:macrotracker_mobile/widgets/at_table.dart';
import 'package:macrotracker_mobile/theme.dart';

Food food(String id) => Food(
    id: id,
    userId: 'u',
    name: id,
    unit: 'per100g',
    kcal: 150,
    protein: 10,
    carbs: 15,
    fat: 5);
Entry entry(int day, String id, [String meal = 'dinner', double qty = 100]) =>
    Entry(
        id: '$day-$id',
        foodId: id,
        food: food(id),
        date: '2025-01-${day.toString().padLeft(2, "0")}',
        loggedAt: DateTime(2025, 1, day, meal == 'dinner' ? 20 : 9),
        meal: meal,
        qty: qty);
final history = [
  for (int i = 1; i <= 14; i++) ...[
    entry(i, 'Rice'),
    entry(i, 'Side ${i % 4}'),
    entry(i, 'Toast', 'breakfast')
  ],
];

final completionHistory = [
  for (int day = 1; day <= 14; day++) ...[
    entry(day, 'Rice'),
    entry(day, 'Side ${day.isEven ? 0 : 1}'),
    entry(day, 'Toast', 'breakfast', day.isEven ? 200 : 100),
  ],
];

List<InsightItem> complete({
  List<Entry>? history,
  List<Entry> entries = const [],
  double rice = 100,
  AppSettings settings = const AppSettings(),
}) =>
    completionIdeas(
      history: history ?? completionHistory,
      entries: entries,
      draft: [(food: food('Rice'), qty: rice)],
      settings: settings,
      today: todayISO(),
      meal: 'dinner',
    );

class _Entries extends EntriesNotifier {
  _Entries(Ref ref, String day) : super(day, ref);
  @override
  Future<void> fetch() async {
    state = const AsyncData([]);
  }

  List<MealPortion> saved = [];
  @override
  Future<bool> addMeal(String meal, List<MealPortion> portions) async {
    saved = portions;
    return true;
  }
}

class _Foods extends FoodsNotifier {
  _Foods(super.ref);
  @override
  Future<void> fetch() async {
    state = const AsyncData([]);
  }
}

void main() {
  for (final fr in [true, false]) {
    testWidgets(
        'integrated navigation keeps its size and groups actions after Profile (fr=$fr)',
        (tester) async {
      final day = todayISO();
      final ideas = rankMeals(history, day, [], const AppSettings());
      final enabled = StateProvider<bool>((_) => false);
      final container = ProviderContainer(overrides: [
        dailyIdeasProvider(day).overrideWith(
            (ref) => ref.watch(enabled) ? ideas : SmartInsightResult.empty),
      ]);
      addTearDown(container.dispose);
      await tester.binding.setSurfaceSize(const Size(320, 740));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          locale: Locale(fr ? 'fr' : 'en'),
          theme: AtTable.theme(fr ? AppTheme.dark : AppTheme.light),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(
              bottomNavigationBar: TableNavBar(
                  currentIndex: fr ? 1 : 3,
                  onTabSelected: (_) {},
                  onAddFood: () {})),
        ),
      ));
      await tester.pumpAndSettle();
      final capsule = find.descendant(
          of: find.byType(TableNavBar), matching: find.byType(BackdropFilter));
      final initial = tester.getRect(capsule);
      double addX() => tester.getCenter(find.byIcon(Icons.add)).dx;
      final star = find.byTooltip(
          fr ? 'Idées de repas personnalisées' : 'Personalized meal ideas');
      expect(star, findsNothing);
      expect(addX(), closeTo(initial.right - 30, .5));
      container.read(enabled.notifier).state = true;
      await tester.pumpAndSettle();
      expect(star, findsOneWidget);
      expect(initial.contains(tester.getCenter(star)), isTrue);
      expect(tester.getRect(capsule), initial);
      final shifted = addX();
      expect(shifted, closeTo(initial.right - 84, .5));
      expect(
          shifted,
          greaterThan(
              tester.getCenter(find.byIcon(Icons.person_outline_rounded)).dx));
      expect(tester.getCenter(star).dx - shifted, closeTo(54, .5));
      container.read(enabled.notifier).state = false;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 125));
      expect(addX(), inExclusiveRange(shifted, initial.right - 30));
      expect(tester.getRect(capsule), initial);
      await tester.pumpAndSettle();
      expect(addX(), closeTo(initial.right - 30, .5));
      expect(star, findsNothing);
    });
  }

  test('snacks avoid dinner foods and keep other options', () {
    final result = rankMeals(
        [
          for (var day = 1; day <= 14; day++)
            entry(day, day.isEven ? 'Baguette' : 'Pear', 'snack'),
        ],
        '2025-01-15',
        [entry(15, 'Baguette')],
        const AppSettings());
    expect(result.suggestions['snack']!.single.items.single.food.id, 'Pear');
  });

  test('typical same-day logging times adjust the upcoming meal', () {
    final result = rankMeals(history, todayISO(), [], const AppSettings());
    expect(result.typicalMinutes['dinner'], 1200);
    final at = DateTime(2026, 1, 1, 17, 30);
    expect(suggestedMeal(at: at), 'dinner');
    expect(suggestedMeal(at: at, typical: result.typicalMinutes), 'snack');
    expect(result.suggestions['dinner']!.first.occurrences, 4);
  });

  test('ideas require 14 days, skip logged meals and respect feedback', () {
    const settings = AppSettings();
    final date = todayISO();
    expect(rankMeals(history.skip(3).toList(), date, [], settings).available,
        isFalse);
    final meals =
        rankMeals(history, date, [entry(15, 'Toast', 'breakfast')], settings)
            .suggestions;
    expect(meals['breakfast'], isEmpty);
    expect(meals['dinner'], hasLength(3));
    final key = meals['dinner']!.first.comboKey;
    final blocked = settings.copyWith(blockedCombos: {'dinner::$key'});
    expect(
        rankMeals(history, date, [], blocked)
            .suggestions['dinner']!
            .any((m) => m.comboKey == key),
        isFalse);
    expect(
        rankMeals(history, date, [], settings.copyWith(mealIdeas: false))
            .available,
        isFalse);
  });
  test('independent preferences persist and completion excludes existing foods',
      () {
    final settings =
        AppSettings.fromJson(const AppSettings(mealIdeas: false).toJson());
    expect(settings.mealIdeas, isFalse);
    final mostlySideZero = completionHistory
        .map((e) => e.foodId == 'Side 1' && e.loggedAt!.day <= 5
            ? entry(e.loggedAt!.day, 'Side 0')
            : e)
        .toList();
    expect(
      complete(
        history: mostlySideZero,
        entries: [entry(15, 'Side 1', 'dinner', 25)],
        settings: settings,
      ).map((item) => item.food.id),
      ['Side 0'],
    );
    expect(
        complete(settings: settings.copyWith(mealCompletion: false)), isEmpty);
  });

  test('completion stays quiet for typical or poorly documented meals', () {
    expect(complete(), hasLength(2));
    expect(complete(rice: 200), isEmpty);
    final mostlyRice = completionHistory
        .where(
          (e) => !e.foodId.startsWith('Side') || e.loggedAt!.day <= 5,
        )
        .toList();
    expect(complete(history: mostlyRice), isEmpty);
    final sparse = completionHistory
        .where(
          (e) => e.meal == 'breakfast' || e.loggedAt!.day <= 4,
        )
        .toList();
    expect(complete(history: sparse), isEmpty);
    expect(
        complete(entries: [entry(15, 'Large lunch', 'lunch', 1200)]), isEmpty);
  });

  test('well-covered near-target days break a tie between frequent pairings',
      () {
    const settings = AppSettings(
      maintenanceGoals: MacroGoals(kcal: 450, protein: 30, carbs: 45, fat: 15),
    );
    expect(complete().first.food.id, 'Side 0');
    expect(complete(settings: settings).first.food.id, 'Side 1');
  });

  testWidgets(
      'browse, edit and log an idea, then opt out and use completion independently',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
        url: 'https://example.test',
        anonKey: 'test-key',
        authOptions: const FlutterAuthClientOptions(
            autoRefreshToken: false, localStorage: EmptyLocalStorage()));
    addTearDown(() => Supabase.instance.dispose());
    final day = todayISO();
    final container = ProviderContainer(overrides: [
      entriesProvider.overrideWith(_Entries.new),
      foodsProvider.overrideWith(_Foods.new),
      suggestionHistoryProvider(day)
          .overrideWith((_) async => completionHistory),
    ]);
    addTearDown(container.dispose);
    await tester.binding.setSurfaceSize(const Size(320, 740));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
            theme: AtTable.theme(AppTheme.dark),
            locale: const Locale('fr'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: Scaffold(body: MealIdeasButton(date: day)))));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Idées de repas personnalisées'));
    await tester.pumpAndSettle();
    expect(find.text('Idées de repas'), findsOneWidget);
    expect(find.text('Ce repas'), findsOneWidget);
    expect(find.byType(AnimatedFractionallySizedBox), findsNWidgets(8));
    Navigator.of(tester.element(find.byType(BottomSheet))).pop();
    await tester.pumpAndSettle();
    await tester.binding.setSurfaceSize(const Size(390, 844));
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
            theme: AtTable.theme(AppTheme.light),
            home: Scaffold(
                body: Consumer(
                    builder: (context, ref, _) => SizedBox(
                        width: 330,
                        child: Column(children: [
                          MealInspiration(date: day),
                          MealIdeasButton(date: day),
                          TextButton(
                              onPressed: () => showAddEntrySheet(
                                  context, ref, day,
                                  initialMeal: 'dinner',
                                  preselectedFood: food('Rice')),
                              child: const Text('Start')),
                        ])))))));
    await tester.pumpAndSettle();
    Future<void> tap(String label) async {
      await tester.ensureVisible(find.text(label).first);
      await tester.tap(find.text(label).first);
      await tester.pumpAndSettle();
    }

    expect(find.byType(MealInspiration), findsOneWidget);
    await tester.tap(find.byTooltip('Personalized meal ideas'));
    await tester.pumpAndSettle();
    await tap('Dinner');

    final side = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.byWidgetPredicate(
          (w) => w is Text && (w.data?.startsWith('Side ') ?? false)),
    );
    String selectedSide() => tester.widget<Text>(side).data!;
    final original = selectedSide();
    await tester.tap(find.byTooltip('Another idea →'));
    await tester.pumpAndSettle();
    expect(selectedSide(), isNot(original));
    await tester.fling(find.text('Rice'), const Offset(220, 0), 900);
    await tester.pumpAndSettle();
    expect(selectedSide(), original);
    await tap('Rice');
    await tester.enterText(find.byType(TextField).last, '200');
    await tester.pumpAndSettle();
    await tap('Update portion');
    expect(find.text('After dinner'), findsOneWidget);
    await tap('Log dinner · 450 kcal');
    final editor = container.read(entriesProvider(day).notifier) as _Entries;
    expect(editor.saved.first.qty, 200);
    await container
        .read(settingsProvider.notifier)
        .setSuggestions(ideas: false);
    await tester.pumpAndSettle();
    expect(find.byType(MealInspiration), findsOneWidget);
    expect(find.byTooltip('Personalized meal ideas'), findsNothing);
    await tap('Start');
    await tap('Add to meal');
    expect(find.text('Review meal'), findsOneWidget);
    expect(find.textContaining('Side '), findsOneWidget);
    expect(editor.saved.first.qty, 200);
  });
}

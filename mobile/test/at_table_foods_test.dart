import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:macrotracker_mobile/models/entry.dart';
import 'package:macrotracker_mobile/models/food.dart';
import 'package:macrotracker_mobile/providers/compare_provider.dart';
import 'package:macrotracker_mobile/providers/entries_provider.dart';
import 'package:macrotracker_mobile/providers/foods_provider.dart';
import 'package:macrotracker_mobile/providers/visual_style_provider.dart';
import 'package:macrotracker_mobile/screens/food_db/food_db_screen.dart';
import 'package:macrotracker_mobile/theme.dart';
import 'package:macrotracker_mobile/widgets/add_entry_sheet.dart';
import 'package:macrotracker_mobile/widgets/barcode_scanner_sheet.dart';

const _oats = Food(
  id: 'oats',
  userId: 'test',
  name: 'Rolled oats',
  brand: 'Mill House',
  unit: 'per100g',
  kcal: 370,
  protein: 13,
  carbs: 60,
  fat: 7,
  category: 'grains',
);

const _porridge = Food(
  id: 'porridge',
  userId: 'test',
  name: 'Morning porridge',
  unit: 'perServing',
  kcal: 222,
  protein: 7.8,
  carbs: 36,
  fat: 4.2,
  category: 'homeRecipe',
  components: [Ingredient(foodId: 'oats', quantity: 60)],
  instructions: 'Simmer gently, then serve warm.',
);

void main() {
  testWidgets('Pantry keeps swipe actions, search, recipe comparison and Classic available',
      (tester) async {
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
    await tester.binding.setSurfaceSize(const Size(420, 970));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final successfulDelete = Completer<bool>();
    var deleteAttempts = 0;
    final visualStyle = StateProvider((ref) => VisualStyle.atTable);
    final container = ProviderContainer(overrides: [
      foodsProvider.overrideWith((ref) => _TestFoods(
            ref,
            confirmDelete: () async {
              if (++deleteAttempts == 1) return false;
              return successfulDelete.future;
            },
          )),
      visualStyleProvider.overrideWith((ref) => ref.watch(visualStyle)),
      entriesProvider.overrideWith(_TestEntries.new),
      foodEntriesProvider.overrideWith((_, __) async => const <Entry>[]),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(theme: AppTheme.light, home: const FoodDbScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('My pantry.'), findsOneWidget);

    final oats = find.text('Rolled oats');
    final edit = find.widgetWithText(FilledButton, 'Edit');
    final delete = find.widgetWithText(FilledButton, 'Delete');
    expect(edit, findsNothing);
    expect(delete, findsNothing);

    await tester.drag(oats, const Offset(-160, 0));
    await tester.pumpAndSettle();
    expect(edit.hitTestable(), findsOneWidget);
    expect(delete.hitTestable(), findsOneWidget);
    await tester.tap(edit);
    await tester.pumpAndSettle();
    expect(find.text('Edit Food'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    await tester.drag(oats, const Offset(-160, 0));
    await tester.pumpAndSettle();
    await tester.tap(delete);
    await tester.pumpAndSettle();
    expect(find.text('Delete food?'), findsOneWidget);
    expect(find.text('Remove “Rolled oats” from your pantry?'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Cancel'), findsOneWidget);
    expect(delete.hitTestable(), findsOneWidget);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Cancel'));
    await tester.pumpAndSettle();
    expect(oats, findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Mill House');
    await tester.pumpAndSettle();
    expect(find.text('Rolled oats'), findsOneWidget);
    expect(find.text('Morning porridge'), findsNothing);
    await tester.drag(oats, const Offset(-160, 0));
    await tester.pumpAndSettle();
    await tester.tap(delete);
    await tester.pumpAndSettle();
    await tester.tap(delete);
    await tester.pumpAndSettle();
    expect(find.text('Could not confirm the deletion. Try again.'), findsOneWidget);
    expect(container.read(foodsProvider).value?.map((food) => food.id),
        [_oats.id, _porridge.id]);

    await tester.tap(delete);
    await tester.pump();
    expect(find.text('Deleting…'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Deleted'), findsNothing);
    successfulDelete.complete(true);
    await tester.pump();
    expect(find.text('Deleted'), findsOneWidget);
    expect(find.byKey(const ValueKey('at-table-traced-check')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 650));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(oats, findsNothing);
    expect(container.read(foodsProvider).value?.map((food) => food.id),
        [_porridge.id]);
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Recipes'));
    await tester.pumpAndSettle();
    expect(find.text('New recipe'), findsOneWidget);
    expect(find.text('Rolled oats'), findsNothing);

    await tester.tap(find.text('Morning porridge'));
    await tester.pumpAndSettle();
    expect(find.text('Portion & goals'), findsOneWidget);
    expect(find.text('1 srv'), findsOneWidget);
    expect(find.text('Log recipe'), findsOneWidget);
    await tester.tap(find.text('Add to compare'));
    await tester.pumpAndSettle();
    expect(container.read(compareProvider).single.id, _porridge.id);
    await tester.tap(find.byTooltip('Edit recipe'));
    await tester.pumpAndSettle();
    expect(find.text('Edit Recipe'), findsOneWidget);
    expect(find.text('Recipe name *'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    container.read(visualStyle.notifier).state = VisualStyle.classic;
    await tester.pumpAndSettle();
    expect(find.text('Food Database'), findsOneWidget);
    expect(find.text('Morning porridge'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A meal draft retains portions and retries the same batch',
      (tester) async {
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
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final requests = <(String, String, List<MealPortion>)>[];
    final retry = Completer<bool>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          foodsProvider.overrideWith(_TestFoods.new),
          entriesProvider.overrideWith(
              (ref, date) => _MealTestEntries(ref, date, requests, retry.future)),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => TextButton(
                onPressed: () => showAddEntrySheet(
                  context,
                  ref,
                  '2026-12-17',
                  initialMeal: 'breakfast',
                ),
                child: const Text('Open picker'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open picker'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rolled oats'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '45');
    await tester.tap(find.text('Add another food'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Morning porridge'));
    await tester.pumpAndSettle();
    expect(find.text('Breakfast'), findsOneWidget);
    await tester.tap(find.text('Add to meal'));
    await tester.pumpAndSettle();
    expect(find.text('Review meal'), findsOneWidget);
    expect(find.text('45 g'), findsOneWidget);
    expect(find.text('1 serv.'), findsOneWidget);
    await tester.tap(find.text('Log 2 foods'));
    await tester.pumpAndSettle();
    expect(requests, hasLength(1));
    expect(requests.single.$1, '2026-12-17');
    expect(requests.single.$2, 'breakfast');
    expect(requests.single.$3.map((item) => item.qty), [45.0, 1.0]);
    final ids = requests.single.$3.map((item) => item.id).toList();
    expect(ids.toSet(), hasLength(2));
    await tester.tap(find.text('Retry save'));
    await tester.pump();
    expect(requests, hasLength(2));
    expect(requests.last.$3.map((item) => item.id), ids);
    expect(find.text('Logging…'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Meal logged'), findsNothing);
    retry.complete(true);
    await tester.pump();
    expect(find.text('Meal logged'), findsOneWidget);
    expect(find.byKey(const ValueKey('at-table-traced-check')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 650));
    await tester.pumpAndSettle();
    expect(find.text('Review meal'), findsNothing);
  });

  testWidgets('Food picker opens the scanner directly and accepts its result',
      (tester) async {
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
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [foodsProvider.overrideWith(_TestFoods.new)],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => TextButton(
                onPressed: () => showAddEntrySheet(context, ref, '2026-12-17'),
                child: const Text('Open picker'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open picker'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Mill House');
    await tester.pumpAndSettle();
    expect(find.text('Rolled oats'), findsOneWidget);
    expect(find.text('Morning porridge'), findsNothing);

    Future<void> openScanner() async {
      await tester.tap(find.text('Scan barcode'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byType(BarcodeScannerSheet), findsOneWidget);
    }

    await openScanner();
    Navigator.of(tester.element(find.byType(BarcodeScannerSheet))).pop();
    await tester.pumpAndSettle();
    expect(find.text('Rolled oats'), findsOneWidget);

    await openScanner();
    Navigator.of(tester.element(find.byType(BarcodeScannerSheet))).pop({
      'name': 'Scanned cereal',
      'brand': 'Scanned brand',
      'kcal': 324,
      'protein': 12,
      'carbs': 40,
      'fat': 3,
      'unit': 'per100g',
    });
    await tester.pumpAndSettle();
    expect(find.text('Scanned cereal'), findsOneWidget);
    expect(find.text('Scanned brand'), findsOneWidget);
    expect(find.byType(BarcodeScannerSheet), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

class _TestFoods extends FoodsNotifier {
  _TestFoods(super.ref, {this.confirmDelete});

  final Future<bool> Function()? confirmDelete;

  @override
  Future<void> fetch() async {
    state = const AsyncData([_oats, _porridge]);
  }

  @override
  Future<bool> deleteFood(String id) async {
    final confirm = confirmDelete;
    if (confirm != null && !await confirm()) return false;
    state = AsyncData(state.requireValue.where((food) => food.id != id).toList());
    return true;
  }
}

class _TestEntries extends EntriesNotifier {
  _TestEntries(Ref ref, String date) : super(date, ref);

  @override
  Future<void> fetch() async {
    state = const AsyncData(<Entry>[]);
  }
}

class _MealTestEntries extends _TestEntries {
  _MealTestEntries(Ref ref, this.date, this.requests, this.retry)
      : super(ref, date);

  final String date;
  final List<(String, String, List<MealPortion>)> requests;
  final Future<bool> retry;

  @override
  Future<bool> addMeal(String meal, List<MealPortion> portions) async {
    requests.add((date, meal, portions));
    if (requests.length == 1) return false;
    return retry;
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macrotracker_mobile/models/food.dart';
import 'package:macrotracker_mobile/providers/foods_provider.dart';
import 'package:macrotracker_mobile/theme.dart';
import 'package:macrotracker_mobile/widgets/add_food_sheet.dart';
import 'package:macrotracker_mobile/widgets/at_table_traced_check.dart';

class FakeFoods extends FoodsNotifier {
  FakeFoods(super.ref);

  Map<String, dynamic>? saved;

  @override
  Future<void> fetch() async => state = const AsyncData([]);

  @override
  Future<Food?> addFood(Map<String, dynamic> data) async {
    saved = data;
    return Food.fromJson({...data, 'id': 'demo', 'user_id': 'demo'});
  }
}

void main() {
  testWidgets(
      'scanned macros convert from the source and confirm before logging',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    late FakeFoods foods;
    Food? toLog;
    await tester.pumpWidget(ProviderScope(
      overrides: [foodsProvider.overrideWith((ref) => foods = FakeFoods(ref))],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
            body: Consumer(
          builder: (context, ref, _) => TextButton(
            onPressed: () => showAddFoodSheet(
              context,
              ref,
              scannedData: {
                'name': 'Demo oats',
                'unit': 'per100g',
                'kcal': 247.546,
                'protein': 12.35,
                'carbs': 40.55,
                'fat': 3.25,
              },
              onFoodCreated: (food) => toLog = food,
            ),
            child: const Text('Open scanned item'),
          ),
        )),
      ),
    ));
    Future<void> tap(String label) async {
      final target = find.text(label).first;
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    Finder field(String label) => find.byWidgetPredicate(
          (w) => w is TextField && w.decoration?.labelText == label,
        );
    String value(String label) =>
        tester.widget<TextField>(field(label)).controller!.text;

    await tap('Open scanned item');
    expect(value('Calories (kcal)'), '247.55');
    await tap('Per serving');
    expect(value('Calories (kcal)'), isEmpty);
    expect(
        tester
            .widget<ElevatedButton>(
                find.widgetWithText(ElevatedButton, 'Save Food'))
            .onPressed,
        isNull);
    await tester.enterText(field('Serving size (g)'), '35,5');
    await tester.pumpAndSettle();
    expect(value('Calories (kcal)'), '87.88');
    expect(value('Protein (g)'), '4.38');

    // Android overview can leave the app inactive while retaining its IME inset.
    final formList = find.byType(ListView);
    final fullBottom = tester.getBottomLeft(formList).dy;
    tester.view.viewInsets = FakeViewPadding(
      bottom: 300 * tester.view.devicePixelRatio,
    );
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(formList).dy, lessThan(fullBottom));

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(formList).dy, closeTo(fullBottom, 1));
    expect(value('Serving size (g)'), '35,5');

    await tester.ensureVisible(field('Serving size (g)'));
    await tester.enterText(field('Serving size (g)'), '50');
    await tester.pumpAndSettle();
    expect(value('Calories (kcal)'), '123.77');
    expect(tester.getBottomLeft(formList).dy, lessThan(fullBottom));
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    await tap('Per 100 g');
    expect(value('Calories (kcal)'), '247.55');
    await tap('Per serving');
    expect(value('Calories (kcal)'), '123.77');
    await tap('Save Food');
    expect(foods.saved?['serving_size'], 50);
    expect(foods.saved?['kcal'], 123.77);
    expect(toLog, isNull);
    expect(find.text('Added to library'), findsOneWidget);
    expect(find.byType(AtTableTracedCheck), findsOneWidget);
    await tap('Continue to log');
    expect(toLog?.kcal, 123.77);
  });
}

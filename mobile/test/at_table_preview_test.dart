import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:macrotracker_mobile/models/entry.dart';
import 'package:macrotracker_mobile/models/food.dart';
import 'package:macrotracker_mobile/providers/entries_provider.dart';
import 'package:macrotracker_mobile/providers/settings_provider.dart';
import 'package:macrotracker_mobile/screens/dashboard/dashboard_screen.dart';
import 'package:macrotracker_mobile/screens/dashboard/widgets/meal_inspiration.dart';
import 'package:macrotracker_mobile/theme.dart';
import 'package:macrotracker_mobile/widgets/activity_rings_panel.dart';
import 'package:macrotracker_mobile/widgets/at_table.dart';
import 'package:macrotracker_mobile/widgets/at_table_traced_check.dart';
import 'package:macrotracker_mobile/widgets/food_saved_sheet.dart';

void main() {
  testWidgets('Meal inspiration repeats after seven local calendar dates',
      (tester) async {
    Future<String> render(DateTime date) async {
      final iso = date.toIso8601String().substring(0, 10);
      await tester.pumpWidget(
        MaterialApp(
          theme: AtTable.theme(AppTheme.light),
          home: Scaffold(body: MealInspiration(date: iso)),
        ),
      );
      return (tester.widget<Image>(find.byType(Image)).image as AssetImage)
          .assetName;
    }

    final images = <String>[];
    for (var index = 0; index < 7; index++) {
      images.add(await render(DateTime(2026, 12, 14 + index, 10)));
    }
    expect(images.toSet(), hasLength(7));
    expect(images, contains('assets/at_table/mediterranean-bowl.jpg'));
    expect(await render(DateTime(2026, 12, 14, 23)), images.first);
    expect(await render(DateTime(2026, 12, 21)), images.first);
    for (final name in images) {
      final bytes = await rootBundle.load(name);
      expect(bytes.lengthInBytes, greaterThan(0));
    }
  });

  testWidgets('À table food confirmation preserves log and finish actions',
      (tester) async {
    const food = Food(
      id: 'toast',
      userId: 'test',
      name: 'Avocado toast',
      unit: 'perServing',
      kcal: 250,
      fat: 10,
      carbs: 30,
      protein: 8,
    );
    bool? logNow;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                logNow = await showFoodSavedSheet(context, food, atTable: true);
              },
              child: const Text('Open confirmation'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open confirmation'));
    await tester.pumpAndSettle();
    expect(find.text('Added to library'), findsOneWidget);
    expect(find.byType(AtTableTracedCheck), findsOneWidget);
    expect(find.text('Avocado toast'), findsOneWidget);
    expect(find.text('Per serving'), findsOneWidget);
    expect(find.text('250 kcal'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(logNow, false);

    await tester.tap(find.text('Open confirmation'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log now'));
    await tester.pumpAndSettle();
    expect(logNow, true);
  });

  testWidgets('Dashboard restores scroll and the Daily Energy display choice',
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
    await tester.binding.setSurfaceSize(const Size(780, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final showing = ValueNotifier(true);
    addTearDown(showing.dispose);
    final bucket = PageStorageBucket();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [entriesProvider.overrideWith(_TestEntries.new)],
        child: MaterialApp(
          theme: AppTheme.light,
          home: PageStorage(
            bucket: bucket,
            child: ValueListenableBuilder<bool>(
              valueListenable: showing,
              builder: (_, visible, __) =>
                  visible ? const DashboardScreen() : const SizedBox(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final appBar = find.byType(AppBar);
    final appName = find.descendant(of: appBar, matching: find.text('À Table'));
    final subtitle = find.descendant(
      of: appBar,
      matching: find.text('Food & Macro Journal'),
    );
    expect(appName, findsOneWidget);
    expect(subtitle, findsOneWidget);
    expect(tester.getTopLeft(subtitle).dy, greaterThan(tester.getTopLeft(appName).dy));
    expect(find.text('À table.'), findsNothing);
    await tester.tap(find.byTooltip('Previous day'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextButton, 'Today'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Today'));
    await tester.pumpAndSettle();
    expect(find.text('À table.'), findsNothing);
    final list = find.byType(ListView);
    await tester.drag(list, const Offset(0, -180));
    await tester.pumpAndSettle();
    double scrollOffset() => tester
        .state<ScrollableState>(find
            .descendant(
              of: list,
              matching: find.byType(Scrollable),
            )
            .first)
        .position
        .pixels;
    final savedOffset = scrollOffset();
    expect(savedOffset, greaterThan(0));

    Future<void> reopen() async {
      showing.value = false;
      await tester.pumpAndSettle();
      showing.value = true;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    await reopen();
    expect(scrollOffset(), closeTo(savedOffset, 1));
    expect(find.byType(ActivityRingsPanel), findsNothing);

    await tester.ensureVisible(find.text('Rings'));
    final energyBalance = find.text('2,000 kcal remaining');
    expect(energyBalance, findsOneWidget);
    expect(find.text('0 / 150 g'), findsOneWidget);
    await tester.tap(find.text('Rings'));
    await tester.pumpAndSettle();
    expect(find.byType(ActivityRingsPanel), findsOneWidget);
    expect(energyBalance, findsOneWidget);
    expect(find.text('0 / 150 g'), findsOneWidget);
    expect(find.text('Daily activity rings'), findsNothing);

    await reopen();
    expect(find.byType(ActivityRingsPanel), findsOneWidget);
    await tester.tap(find.text('Bars'));
    await tester.pumpAndSettle();
    await reopen();
    expect(find.byType(ActivityRingsPanel), findsNothing);
  });

  testWidgets('Energy summary distinguishes missing and exceeded goals',
      (tester) async {
    Future<void> render(MacroGoals goals) => tester.pumpWidget(
          MaterialApp(
            theme: AtTable.theme(AppTheme.light),
            home: Scaffold(
              body: SizedBox(
                width: 280,
                child: AtTableEnergy(
                  totals: const MacroValues(
                      kcal: 1480, protein: 92, carbs: 170, fat: 48),
                  goals: goals,
                ),
              ),
            ),
          ),
        );
    await render(const MacroGoals(kcal: 1000));
    expect(find.text('480 kcal above goal'), findsOneWidget);
    expect(find.text('92 / 150 g'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await render(const MacroGoals(kcal: 0));
    expect(find.text('kcal logged'), findsOneWidget);
    expect(find.textContaining('above goal'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

class _TestEntries extends EntriesNotifier {
  _TestEntries(Ref ref, String date) : super(date, ref);

  @override
  Future<void> fetch() async {
    state = const AsyncData(<Entry>[]);
  }
}

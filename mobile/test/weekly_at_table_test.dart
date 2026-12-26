import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macrotracker_mobile/core/utils.dart';
import 'package:macrotracker_mobile/models/food.dart';
import 'package:macrotracker_mobile/providers/date_provider.dart';
import 'package:macrotracker_mobile/providers/entries_provider.dart';
import 'package:macrotracker_mobile/screens/dashboard/widgets/weekly_nutrition_chart.dart';
import 'package:macrotracker_mobile/theme.dart';
import 'package:macrotracker_mobile/widgets/at_table.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  testWidgets('À table weekly chart switches nutrients, day, amounts and week',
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
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final semantics = tester.ensureSemantics();
    final days = weekDates(todayISO());
    await tester.pumpWidget(ProviderScope(
      overrides: [
        macroTotalsProvider.overrideWith((_, date) {
          if (date == days[0])
            return const MacroValues(kcal: 1275, protein: 41);
          if (date == days[1])
            return const MacroValues(kcal: 1540, protein: 64);
          return const MacroValues();
        }),
      ],
      child: MaterialApp(
        theme: AtTable.theme(AppTheme.light),
        home: Scaffold(
          body: Consumer(
            builder: (_, ref, __) => ListView(
              children: [
                WeeklyNutritionChart(
                  date: ref.watch(dashboardDateProvider),
                  atTable: true,
                ),
              ],
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    Finder selectedTotal(String macro) => find.ancestor(
          of: find.text(macro).last,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Semantics && widget.properties.selected == true,
          ),
        );

    expect(find.text('Weekly Nutrition'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'Mon, .*1,275 kcal')), findsOneWidget);
    expect(selectedTotal('Calories'), findsOneWidget);
    await tester.tap(find.text('Protein').last);
    await tester.pumpAndSettle();
    expect(
      tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Protein')).selected,
      isTrue,
    );
    expect(selectedTotal('Calories'), findsNothing);
    expect(selectedTotal('Protein'), findsOneWidget);
    final tuesday = find.bySemanticsLabel(RegExp(r'Tue, .*64 g'));
    expect(tuesday, findsOneWidget);
    await tester.tap(tuesday);
    await tester.pumpAndSettle();
    expect(find.textContaining('Tue,'), findsOneWidget);
    expect(find.textContaining('64 g', findRichText: true), findsOneWidget);
    await tester.tap(find.text('Remaining'));
    await tester.pumpAndSettle();
    expect(tuesday, findsNothing);
    expect(selectedTotal('Protein'), findsOneWidget);
    await tester.tap(find.text('Fat').last);
    await tester.pumpAndSettle();
    expect(
      tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Fat')).selected,
      isTrue,
    );
    expect(selectedTotal('Protein'), findsNothing);
    expect(selectedTotal('Fat'), findsOneWidget);
    final weekLabel = weekRangeLabel(todayISO());
    await tester.tap(find.byTooltip('Previous week'));
    await tester.pumpAndSettle();
    expect(find.text(weekLabel), findsNothing);
    await tester.tap(find.byTooltip('Next week'));
    await tester.pumpAndSettle();
    expect(find.text(weekLabel), findsOneWidget);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });
}

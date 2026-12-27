import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:macrotracker_mobile/providers/log_history_provider.dart';
import 'package:macrotracker_mobile/models/food.dart';
import 'package:macrotracker_mobile/providers/settings_provider.dart';
import 'package:macrotracker_mobile/providers/weekly_report_provider.dart';
import 'package:macrotracker_mobile/screens/dashboard/widgets/weekly_review_notice.dart';
import 'package:macrotracker_mobile/theme.dart';
import 'package:macrotracker_mobile/widgets/at_table.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:macrotracker_mobile/widgets/weekly_report_sheet.dart';
import 'package:macrotracker_mobile/widgets/weekly_review_at_table.dart';

void main() {
  testWidgets(
    'Weekly Review filters trends and compares totals or percentages',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      SharedPreferences.setMockInitialValues({});
      final report = WeeklyReportData(
        weekStart: '2025-12-08',
        weekEnd: '2025-12-14',
        days: List.generate(
          7,
          (i) => DayReport(
            date: '2025-12-${(8 + i).toString().padLeft(2, '0')}',
            modeLabel: 'Maintenance',
            totals: const MacroValues(kcal: 2000, protein: 130),
            goals: const MacroGoals(
              kcal: 2000,
              protein: 120,
              carbs: 200,
              fat: 65,
            ),
            logged: i < 6,
          ),
        ),
        avgActual: const MacroValues(
          kcal: 2000,
          protein: 130,
          carbs: 168,
          fat: 15,
        ),
        avgGoal: const MacroValues(
          kcal: 2000,
          protein: 120,
          carbs: 200,
          fat: 65,
        ),
        daysHitKcal: 6,
        daysHitProtein: 6,
        daysHitCarbs: 0,
        daysHitFat: 0,
        cumulativeBalance: const [0, 0, 0, 0, 0, 0, 0],
        totalSurplus: 0,
        kcalBySlot: const {'breakfast': 2200},
        proteinBySlot: const {'breakfast': 150},
        weekdayAvg: const MacroValues(kcal: 2000),
        weekendAvg: const MacroValues(kcal: 2000),
        weekdayLogged: 5,
        weekendLogged: 1,
        prevWeekAvg: const MacroValues(kcal: 1600, protein: 120, carbs: 200),
        prevWeekLogged: 5,
        uniqueFoodsCount: 12,
        topFoodName: 'Greek yogurt',
        topFoodFrequency: 5,
        weightEntries: const [],
        hadPerfectDay: false,
        proteinEveryLoggedDay: true,
        allDaysLogged: false,
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            loggedDatesProvider.overrideWith(
              (ref) async => ['2025-12-07', '2025-12-08', '2025-12-09'],
            ),
            weeklyReportProvider.overrideWith((ref, week) async => report),
          ],
          child: MaterialApp(
            theme: AtTable.theme(AppTheme.light),
            home: Scaffold(
              body: Column(
                children: [
                  WeeklyReviewNotice(mondayISO: report.weekStart),
                  Builder(
                    builder: (context) => TextButton(
                      onPressed: () => Navigator.of(context).push<void>(
                        MaterialPageRoute(
                          builder: (_) => const WeeklyReportsScreen(),
                        ),
                      ),
                      child: const Text('Open history'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await tester.pumpAndSettle();
      final notice = find.text('Weekly review is ready');
      expect(notice, findsOneWidget);
      await tap(notice);
      expect(find.text('Weekly Review'), findsOneWidget);
      await tap(find.byTooltip('Close weekly review'));

      await tap(find.byTooltip('Dismiss weekly review'));
      expect(notice, findsNothing);
      final preferences = await SharedPreferences.getInstance();
      expect(
        preferences.getString('weekly_report_dismissed'),
        report.weekStart,
      );

      await tap(find.text('Open history'));
      expect(find.text('Weekly Reports'), findsOneWidget);
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.byType(BackButton), findsOneWidget);
      expect(find.text('Latest review'), findsOneWidget);
      expect(find.text('2/7 days logged · 2025'), findsOneWidget);
      expect(find.byType(WeeklyReviewCover), findsOneWidget);
      await tap(find.text('Dec 8 – Dec 14'));
      expect(find.text('Day by day'), findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, 'Overview'), findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, 'Trends'), findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, 'Meals'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('weekly-goals-met-badge')),
        findsOneWidget,
      );
      await tap(find.text('14'));
      expect(find.text('No meals logged'), findsOneWidget);
      await tap(find.text('Trends'));
      await tap(find.widgetWithText(ChoiceChip, 'Protein'));
      await tester.scrollUntilVisible(
        find.text('%'),
        180,
        scrollable: find.descendant(
          of: find.byType(AtTableWeeklyReview),
          matching: find.byType(Scrollable),
        ),
      );
      expect(find.text('+400 kcal'), findsOneWidget);
      await tap(find.text('%'));
      expect(find.text('+25%'), findsOneWidget);
      expect(find.text('-16%'), findsOneWidget);
      expect(find.text('—'), findsOneWidget);
      await tap(find.text('Meals'));
      expect(find.text('Meal Spotlight'), findsOneWidget);
      await tap(find.text('Protein'));
      expect(find.text('150 g'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}

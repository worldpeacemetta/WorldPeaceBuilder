import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macrotracker_mobile/core/utils.dart';
import 'package:macrotracker_mobile/providers/settings_provider.dart';
import 'package:macrotracker_mobile/providers/visual_style_provider.dart';
import 'package:macrotracker_mobile/screens/profile/body_stats_screen.dart';
import 'package:macrotracker_mobile/screens/profile/daily_goals_screen.dart';
import 'package:macrotracker_mobile/screens/profile/general_screen.dart';
import 'package:macrotracker_mobile/screens/profile/profile_screen.dart';
import 'package:macrotracker_mobile/providers/foods_provider.dart';
import 'package:macrotracker_mobile/theme.dart';
import 'package:macrotracker_mobile/widgets/at_table.dart';
import 'package:macrotracker_mobile/widgets/mode_pill.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://example.test',
      anonKey: 'test-key',
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: false,
        localStorage: EmptyLocalStorage(),
      ),
    );
  });

  tearDown(() => Supabase.instance.dispose());

  testWidgets('Guided tour can be opened and declined from Profile',
      (tester) async {
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(theme: AppTheme.light, home: const ProfileScreen()),
    ));
    await tester.pumpAndSettle();
    final tour = find.text('Guided tour');
    await tester.scrollUntilVisible(tour, 200);
    await tester.pumpAndSettle();
    await tester.tap(tour);
    await tester.pumpAndSettle();
    expect(find.text('Start the tour'), findsOneWidget);
    await tester.tap(find.text('Maybe later'));
    await tester.pumpAndSettle();
    expect(tour, findsOneWidget);
  });

  testWidgets('Suggestions can be toggled separately and hidden meals restored',
      (tester) async {
    final container = ProviderContainer(overrides: [
      foodListProvider.overrideWithValue(const []),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(theme: AppTheme.light, home: const ProfileScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await container.read(settingsProvider.notifier).setComboBlocked('dinner','rice');
    Future<void> tap(String label) async {
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }
    await tap('Suggestions');
    await tap('Personalized meal ideas');
    expect(container.read(settingsProvider).mealIdeas, isFalse);
    expect(container.read(settingsProvider).mealCompletion, isTrue);
    await tap('Meal completion');
    expect(container.read(settingsProvider).mealCompletion, isFalse);
    await tap('Restore');
    expect(container.read(settingsProvider).blockedCombos, isEmpty);
    final reloaded=ProviderContainer();
    addTearDown(reloaded.dispose);
    reloaded.read(settingsProvider);
    await tester.pumpAndSettle();
    expect(reloaded.read(settingsProvider).mealIdeas, isFalse);
    expect(reloaded.read(settingsProvider).mealCompletion, isFalse);
  });

  testWidgets('General shows theme choices with À table fixed', (tester) async {
    SharedPreferences.setMockInitialValues(
        {'mt_mobile_visual_style': 'classic'});
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(theme: AppTheme.light, home: const GeneralScreen()),
      ),
    );
    await tester.pumpAndSettle();
    final appearance = find.text('Appearance');
    await tester.ensureVisible(appearance);
    await tester.tap(appearance);
    await tester.pumpAndSettle();
    expect(find.text('Classic'), findsNothing);
    expect(find.text('System default'), findsOneWidget);
    final drawer = find.byType(BottomSheet);
    final cream = AtTable.theme(AppTheme.light).extension<AppColorScheme>()!.bg;
    expect(tester.widget<BottomSheet>(drawer).backgroundColor, cream);
    await tester.fling(find.text('Appearance').last, const Offset(0, 240), 900);
    await tester.pumpAndSettle();
    expect(drawer, findsNothing);

    final language = find.text('Language');
    await tester.ensureVisible(language);
    await tester.tap(language);
    await tester.pumpAndSettle();
    expect(find.text('Français'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(drawer, findsNothing);
    expect(container.read(visualStyleProvider), VisualStyle.atTable);
  });

  testWidgets('Android Profile shows the installed build and opens release notes in a drawer',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    const channel = MethodChannel('atable/updates');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'installed');
      return {'version': '1.0.10', 'code': 12};
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    try {
      await tester.pumpWidget(ProviderScope(
        child: MaterialApp(theme: AppTheme.light, home: const ProfileScreen()),
      ));
      await tester.pumpAndSettle();
      final footer = find.text('À Table · Food & Macro Journal\n1.0.10 · Build 12');
      await tester.scrollUntilVisible(footer, 250);
      await tester.pumpAndSettle();
      expect(footer, findsOneWidget);
      expect(find.text('About'), findsNothing);

      await tester.ensureVisible(find.text('What’s New'));
      await tester.tap(find.text('What’s New'));
      await tester.pumpAndSettle();
      final drawer = find.byType(BottomSheet);
      expect(find.descendant(of: drawer, matching: find.text('What’s New')),
          findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(drawer, findsNothing);
      expect(footer, findsOneWidget);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('Daily Goals applies today and preserves past and future modes',
      (tester) async {
    final today = todayISO();
    final date = DateTime.parse(today);
    String day(int offset) =>
        isoDate(DateTime(date.year, date.month, date.day + offset));

    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child:
            MaterialApp(theme: AppTheme.light, home: const DailyGoalsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    final notifier = container.read(settingsProvider.notifier);
    await notifier.update(const AppSettings(
      cuttingGoals: MacroGoals(kcal: 1800),
      dualRestGoals: MacroGoals(kcal: 2100),
      bulkingGoals: MacroGoals(kcal: 2650),
    ));
    await notifier.setDateOverride(day(-2), 'cutting', 'train');
    await notifier.setDateOverride(day(2), 'bulking', 'train');
    await tester.pumpAndSettle();

    Future<void> chooseRestDay() async {
      await tester.tap(find.text('Active goal mode'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Train / Rest Days'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rest Day').last);
      await tester.pumpAndSettle();
      expect(
          container.read(settingsProvider).modeLabelForDate(today), 'Cutting');
    }

    await chooseRestDay();
    await tester.tap(find.byTooltip('Close goal mode'));
    await tester.pumpAndSettle();
    expect(container.read(settingsProvider).modeLabelForDate(today), 'Cutting');

    await chooseRestDay();
    await tester.ensureVisible(find.text('Apply from today'));
    await tester.tap(find.text('Apply from today'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Goal mode applied'), findsOneWidget);
    expect(find.byKey(const ValueKey('at-table-traced-check')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 650));
    await tester.pumpAndSettle();

    final settings = container.read(settingsProvider);
    expect(settings.setupMode, 'maintenance');
    expect(settings.modeLabelForDate(day(-3)), 'Maintenance');
    expect(settings.modeLabelForDate(day(-1)), 'Cutting');
    expect(settings.goalsForDate(day(-1)).kcal, 1800);
    expect(settings.modeLabelForDate(today), 'Rest Day');
    expect(settings.goalsForDate(today).kcal, 2100);
    expect(settings.modeLabelForDate(day(1)), 'Rest Day');
    expect(settings.modeLabelForDate(day(2)), 'Bulking');
    expect(settings.goalsForDate(day(2)).kcal, 2650);
    expect(find.text('Targets — Rest Day'), findsOneWidget);
  });

  for (final (screen, label, confirmation, result) in const [
    (DailyGoalsScreen(), 'Save Goals', 'Goals saved', SettingsSaveResult.saved),
    (
      BodyStatsScreen(),
      'Save',
      'Information saved',
      SettingsSaveResult.savedLocally
    ),
  ]) {
    testWidgets('$label confirms only after persistence succeeds',
        (tester) async {
      final write = Completer<SettingsSaveResult>();
      final container = ProviderContainer(overrides: [
        settingsProvider.overrideWith((ref) => _PendingSettings(write.future)),
      ]);
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(theme: AppTheme.light, home: screen),
        ),
      );
      await tester.pumpAndSettle();
      final button = find.text(label);
      await tester.scrollUntilVisible(
        button,
        150,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.tap(button);
      await tester.pump();
      expect(find.text('Saving…'), findsOneWidget);
      expect(find.text(confirmation), findsNothing);

      write.complete(result);
      await tester.pump();
      final check = find.byKey(const ValueKey('at-table-traced-check'));
      if (result == SettingsSaveResult.saved) {
        expect(find.text(confirmation), findsOneWidget);
        expect(check, findsOneWidget);
        await tester.pump(const Duration(milliseconds: 650));
      } else {
        expect(check, findsNothing);
        expect(find.textContaining('Could not sync'), findsOneWidget);
      }
      await tester.pumpAndSettle();
      expect(button, findsOneWidget);
    });
  }

  testWidgets('À table schedules a mode starting on the selected day',
      (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    const date = '2026-12-17';
    const previousDate = '2026-12-16';
    const followingDate = '2026-12-18';
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: Center(child: ModePill(date: date))),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Maintenance'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Train / Rest Days'));
    await tester.pumpAndSettle();
    final restDay = find.text('Rest Day');
    await tester.ensureVisible(restDay);
    await tester.tap(restDay);
    await tester.tap(find.text('Save goal mode'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Goal mode saved'), findsOneWidget);
    expect(find.byKey(const ValueKey('at-table-traced-check')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 650));
    await tester.pumpAndSettle();
    expect(find.text('Goal mode saved'), findsNothing);
    expect(container.read(settingsProvider).modeLabelForDate(date), 'Rest Day');
    expect(container.read(settingsProvider).modeLabelForDate(previousDate),
        'Maintenance');
    expect(container.read(settingsProvider).modeLabelForDate(followingDate),
        'Rest Day');

    await tester.tap(restDay);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove scheduled change'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(container.read(settingsProvider).hasDateOverride(date), isFalse);
    expect(find.text('Scheduled change removed'), findsOneWidget);
    expect(find.byKey(const ValueKey('at-table-traced-check')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 650));
    await tester.pumpAndSettle();
    expect(find.text('Scheduled change removed'), findsNothing);
    expect(find.text('Maintenance'), findsOneWidget);
  });
}

class _PendingSettings extends SettingsNotifier {
  _PendingSettings(this.result);
  final Future<SettingsSaveResult> result;

  @override
  Future<SettingsSaveResult> update(AppSettings updated) => result;
}

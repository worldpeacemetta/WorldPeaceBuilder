import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/app_brand.dart';
import '../../core/utils.dart';
import '../../models/food.dart';
import '../../providers/date_provider.dart';
import '../../providers/entries_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/visual_style_provider.dart';
import '../../theme.dart';
import '../../widgets/add_entry_sheet.dart';
import '../../widgets/at_table.dart';
import '../../widgets/activity_rings_panel.dart';
import '../../widgets/mode_pill.dart';

import 'widgets/food_logging_card.dart';
import 'widgets/meal_inspiration.dart';
import 'widgets/weekly_nutrition_chart.dart';
import 'widgets/weekly_review_notice.dart';
import 'widgets/weight_trend_card.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen>
    with WidgetsBindingObserver {
  String _today = todayISO();
  Timer? _midnight;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleMidnight();
  }

  @override
  void dispose() {
    _midnight?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkDate();
  }

  void _scheduleMidnight() {
    _midnight?.cancel();
    final now = DateTime.now();
    final nextDay = DateTime(now.year, now.month, now.day + 1);
    _midnight = Timer(nextDay.difference(now), _checkDate);
  }

  void _checkDate() {
    final today = todayISO();
    if (today != _today) {
      final wasViewingToday = ref.read(dashboardDateProvider) == _today;
      setState(() => _today = today);
      if (wasViewingToday) ref.read(dashboardDateProvider.notifier).state = today;
    }
    _scheduleMidnight();
  }

  @override
  Widget build(BuildContext context) {
    final date    = ref.watch(dashboardDateProvider);
    final totals  = ref.watch(macroTotalsProvider(date));
    final goals   = ref.watch(settingsProvider).goalsForDate(date);
    final isToday = date == _today;
    final today = DateTime.parse(_today);
    final reportMonday = isoDate(
      DateTime(today.year, today.month, today.day - today.weekday - 6),
    );

    if (ref.watch(visualStyleProvider) == VisualStyle.atTable) {
      return Theme(
        data: AtTable.theme(Theme.of(context)),
        child: _AtTableDashboard(
          date: date,
          isToday: isToday,
          reportMonday: reportMonday,
          totals: totals,
          goals: goals,
        ),
      );
    }

    final cs = AppColorScheme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Dashboard'),
            Row(
              children: [
                Text(
                  formatDateFull(date),
                  style: TextStyle(fontSize: 12, color: cs.textMuted, fontWeight: FontWeight.w400),
                ),
                const SizedBox(width: 8),
                ModePill(date: date),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.chevron_left),
            onPressed: () {
              final dt = DateTime.parse(date).subtract(const Duration(days: 1));
              ref.read(dashboardDateProvider.notifier).state =
                  '${dt.year.toString().padLeft(4,'0')}-${dt.month.toString().padLeft(2,'0')}-${dt.day.toString().padLeft(2,'0')}';
            },
          ),
          if (!isToday)
            TextButton(
              onPressed: () => ref.read(dashboardDateProvider.notifier).state = todayISO(),
              child: const Text('Today', style: TextStyle(fontSize: 12)),
            ),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            onPressed: isToday
                ? null
                : () {
                    final dt = DateTime.parse(date).add(const Duration(days: 1));
                    ref.read(dashboardDateProvider.notifier).state =
                        '${dt.year.toString().padLeft(4,'0')}-${dt.month.toString().padLeft(2,'0')}-${dt.day.toString().padLeft(2,'0')}';
                  },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        children: [
          WeeklyReviewNotice(
            key: ValueKey(reportMonday),
            mondayISO: reportMonday,
          ),

          // Concentric rings
          Card(
            margin: EdgeInsets.zero,
            child: ActivityRingsPanel(totals: totals, goals: goals),
          ),
          const SizedBox(height: 16),

          // Avg per Meal (rolling period × macro)
          const FoodLoggingCard(),
          const SizedBox(height: 16),

          // Weekly Nutrition (multi-macro toggle)
          WeeklyNutritionChart(date: date),
          const SizedBox(height: 16),

          // Weight Trend
          const WeightTrendCard(),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

// ── Weekly report Monday banner ───────────────────────────────────────────────

class _AtTableDashboard extends ConsumerWidget {
  const _AtTableDashboard({
    required this.date,
    required this.isToday,
    required this.reportMonday,
    required this.totals,
    required this.goals,
  });

  final String date;
  final bool isToday;
  final String reportMonday;
  final MacroValues totals;
  final MacroGoals goals;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColorScheme.of(context);
    final entries = ref.watch(entriesProvider(date));
    final dateState = ref.read(dashboardDateProvider.notifier);
    final ringsShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(21),
      side: BorderSide(color: colors.border),
    );

    void shiftDate(int days) {
      final current = DateTime.parse(date);
      dateState.state = isoDate(
        DateTime(current.year, current.month, current.day + days),
      );
    }

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 64,
        title: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              appName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AtTable.display(context, 31),
            ),
            Text(
              appSubtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: colors.textMuted,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        titleSpacing: 20,
      ),
      body: ListView(
        key: const PageStorageKey('at-table-dashboard-scroll'),
        padding: EdgeInsets.fromLTRB(20, 6, 20,
            24 + MediaQuery.paddingOf(context).bottom),
        children: [
          WeeklyReviewNotice(
            key: ValueKey(reportMonday),
            mondayISO: reportMonday,
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  formatDateFull(date),
                  style: TextStyle(color: colors.textMuted),
                ),
              ),
              IconButton(
                tooltip: 'Previous day',
                onPressed: () => shiftDate(-1),
                icon: const Icon(Icons.chevron_left),
              ),
              IconButton(
                tooltip: 'Next day',
                onPressed: isToday ? null : () => shiftDate(1),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          if (!isToday)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    formatDateDisplay(date),
                    style: AtTable.display(context, 58),
                  ),
                ),
                TextButton(
                  onPressed: () => dateState.state = todayISO(),
                  child: const Text('Today'),
                ),
              ],
            ),
          const SizedBox(height: 8),
          Align(alignment: Alignment.centerLeft, child: ModePill(date: date)),
          const SizedBox(height: 15),
          if (isToday) ...[
            TodayInspiration(date: date),
            const SizedBox(height: 17),
          ],
          entries.when(
            data: (_) => AtTableEnergy(totals: totals, goals: goals),
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 22),
              child: LinearProgressIndicator(),
            ),
            error: (_, __) => TextButton(
              onPressed: () => ref.read(entriesProvider(date).notifier).fetch(),
              child: const Text('Could not load daily totals. Retry'),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => showAddEntrySheet(context, ref, date),
            icon: const Icon(Icons.add),
            label: const Text('Log food'),
            style:
                FilledButton.styleFrom(minimumSize: const Size.fromHeight(49)),
          ),
          if (!isToday)
            TextButton(
              onPressed: () => context.push('/log/$date'),
              child: const Text('Open this day in the journal'),
            ),
          const SizedBox(height: 20),
          // Store expansion state separately from the ListView scroll offset.
          ExpansionTile(
            key: const PageStorageKey('at-table-dashboard-activity-rings'),
            title: Text('Daily activity rings', style: AtTable.display(context, 29)),
            tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            childrenPadding: const EdgeInsets.only(bottom: 5),
            backgroundColor: colors.card,
            collapsedBackgroundColor: colors.card,
            shape: ringsShape,
            collapsedShape: ringsShape,
            clipBehavior: Clip.antiAlias,
            children: [
              ActivityRingsPanel(totals: totals, goals: goals, atTable: true),
            ],
          ),
          const SizedBox(height: 16),
          Text('Your trends', style: AtTable.display(context, 39)),
          const SizedBox(height: 11),
          WeeklyNutritionChart(date: date, atTable: true),
          const SizedBox(height: 16),
          const FoodLoggingCard(),
          const SizedBox(height: 16),
          const WeightTrendCard(),
        ],
      ),
    );
  }
}

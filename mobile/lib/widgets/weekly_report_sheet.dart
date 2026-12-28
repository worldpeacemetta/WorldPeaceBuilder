import '../l10n/food_localization.dart';
import '../l10n/localization.dart';
import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/utils.dart';
import '../models/food.dart';
import '../providers/log_history_provider.dart';
import '../providers/weekly_report_provider.dart';
import '../providers/visual_style_provider.dart';
import '../theme.dart';
import '../widgets/mode_pill.dart';
import 'food_detail/section_card.dart';
import 'at_table.dart';
import 'weekly_review_at_table.dart';

// ── Meal colours (mirrors usage_card.dart) ────────────────────────────────────

const _mealColors = {
  'breakfast': AppColors.protein,
  'lunch': AppColors.carbs,
  'dinner': AppColors.fat,
  'snack': AppColors.kcal,
  'other': Color(0xFF94A3B8),
};

const _mealEmojis = {
  'breakfast': '🌅',
  'lunch': '☀️',
  'dinner': '🌙',
  'snack': '🍿',
};

// ── Entry point ───────────────────────────────────────────────────────────────

void showWeeklyReportSheet(
    BuildContext context, WidgetRef ref, String mondayISO) {
  final container = ProviderScope.containerOf(context);
  final theme = Theme.of(context);
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => ProviderScope(
      parent: container,
      child: Consumer(
        builder: (_, ref, __) {
          final atTable = ref.watch(visualStyleProvider) == VisualStyle.atTable;
          final sheet =
              _WeeklyReportSheet(mondayISO: mondayISO, atTable: atTable);
          return atTable
              ? Theme(data: AtTable.theme(theme), child: sheet)
              : sheet;
        },
      ),
    ),
  );
}

// ── Sheet root ────────────────────────────────────────────────────────────────

class _WeeklyReportSheet extends ConsumerWidget {
  const _WeeklyReportSheet({required this.mondayISO, required this.atTable});
  final bool atTable;
  final String mondayISO;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = AppColorScheme.of(context);
    final async = ref.watch(weeklyReportProvider(mondayISO));

    return DraggableScrollableSheet(
      initialChildSize: 0.94,
      minChildSize: 0.5,
      maxChildSize: 1.0,
      builder: (ctx, scrollCtrl) => Container(
        decoration: BoxDecoration(
          color: cs.bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => Center(
            child: Text(context.l10n.unableToLoadReport,
                style: TextStyle(color: AppColorScheme.of(context).textMuted)),
          ),
          data: (report) {
            if (report == null) {
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.bar_chart_outlined,
                        size: 40, color: AppColors.textMuted),
                    const SizedBox(height: 12),
                    Text(context.l10n.noActivityRecordedLastWeek,
                        style: TextStyle(
                            color: AppColorScheme.of(context).textMuted)),
                  ],
                ),
              );
            }
            if (atTable) {
              return AtTableWeeklyReview(
                key: ValueKey(report.weekStart),
                report: report,
                scrollController: scrollCtrl,
              );
            }
            return _ReportBody(report: report, scrollCtrl: scrollCtrl);
          },
        ),
      ),
    );
  }
}

// ── Report body (scrollable) ──────────────────────────────────────────────────

class _ReportBody extends StatelessWidget {
  const _ReportBody({required this.report, required this.scrollCtrl});
  final WeeklyReportData report;
  final ScrollController scrollCtrl;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final bottom = MediaQuery.of(context).padding.bottom;
    final hasWoW = report.prevWeekAvg != null;
    final hasWknd = report.weekdayLogged > 0 || report.weekendLogged > 0;
    final achievements = _collectAchievements(context, report);

    return ListView(
      controller: scrollCtrl,
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottom + 28),
      children: [
        // Drag handle
        Center(
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 12),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
                color: cs.border, borderRadius: BorderRadius.circular(2)),
          ),
        ),

        _HeroHeader(report: report),
        const SizedBox(height: 14),

        _DailyBreakdownCard(report: report),
        const SizedBox(height: 12),

        _MacroTrendCard(report: report),
        const SizedBox(height: 12),

        _MacroAveragesCard(report: report),
        const SizedBox(height: 12),

        _CalorieJourneyCard(report: report),
        const SizedBox(height: 12),

        _MealSpotlightCard(report: report),
        const SizedBox(height: 12),

        if (hasWknd) ...[
          _WeekdayWeekendCard(report: report),
          const SizedBox(height: 12),
        ],

        if (hasWoW) ...[
          _WeekOverWeekCard(report: report),
          const SizedBox(height: 12),
        ],

        _FoodVarietyCard(report: report),

        if (achievements.isNotEmpty) ...[
          const SizedBox(height: 12),
          _HighlightsCard(achievements: achievements),
        ],
      ],
    );
  }

  List<_Achievement> _collectAchievements(
      BuildContext context, WeeklyReportData r) {
    final list = <_Achievement>[];
    if (r.allDaysLogged) {
      list.add(_Achievement(
          Icons.star_rounded, context.l10n.fullWeekLogged, AppColors.kcal));
    }
    if (r.hadPerfectDay) {
      list.add(_Achievement(Icons.emoji_events_rounded,
          context.l10n.perfectDayAchieved, Color(0xFFFBBF24)));
    }
    if (r.proteinEveryLoggedDay) {
      list.add(_Achievement(Icons.fitness_center,
          context.l10n.proteinGoalEveryDay, AppColors.protein));
    }
    if (r.daysLogged >= 5 && !r.allDaysLogged) {
      list.add(_Achievement(Icons.local_fire_department,
          context.l10n.message5DaysConsistent, AppColors.carbs));
    }
    return list;
  }
}

// ── Hero header ───────────────────────────────────────────────────────────────

class _HeroHeader extends StatelessWidget {
  const _HeroHeader({required this.report});
  final WeeklyReportData report;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            cs.kcalColor.withValues(alpha: 0.18),
            AppColors.protein.withValues(alpha: 0.1),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cs.kcalColor.withValues(alpha: 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.l10n.weeklyReview,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: cs.kcalColor,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            context.weekRange(report.weekStart),
            style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: cs.textPrimary),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _HeroStat(
                icon: Icons.calendar_today_rounded,
                value: '${report.daysLogged}/7',
                label: context.l10n.daysLogged,
                color: cs.kcalColor,
              ),
              const SizedBox(width: 8),
              _HeroStat(
                icon: Icons.local_fire_department_rounded,
                value: report.avgActual.kcal > 0
                    ? report.avgActual.kcal.round().toString()
                    : '—',
                label: context.l10n.avgKcal,
                color: AppColors.protein,
              ),
              const SizedBox(width: 8),
              _HeroStat(
                icon: Icons.fitness_center_rounded,
                value: report.avgActual.protein > 0
                    ? '${report.avgActual.protein.round()}g'
                    : '—',
                label: context.l10n.avgProtein,
                color: AppColors.carbs,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
  });
  final IconData icon;
  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w800, color: color),
            ),
            Text(
              label,
              style: TextStyle(fontSize: 9, color: cs.textMuted),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

// ── Daily breakdown — 7-day strip ─────────────────────────────────────────────

class _DailyBreakdownCard extends StatelessWidget {
  const _DailyBreakdownCard({required this.report});
  final WeeklyReportData report;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);

    return SectionCard(
      title: context.l10n.dailyBreakdown,
      child: Row(
        children: List.generate(7, (i) {
          final day = report.days[i];
          final color = modeColor(day.modeLabel, context);
          final score = day.score;
          final isBest = report.bestDayIndex == i;

          return Expanded(
            child: Column(
              children: [
                // Ring circle with score fill
                Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: day.logged ? color : cs.border,
                          width: isBest ? 2.5 : 1.5,
                        ),
                        color: day.logged
                            ? color.withValues(alpha: 0.1 + score * 0.45)
                            : cs.bg,
                      ),
                    ),
                    if (!day.logged)
                      Text('—',
                          style: TextStyle(color: cs.textMuted, fontSize: 11)),
                    if (isBest && day.logged)
                      Positioned(
                        top: 0,
                        right: 0,
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFBBF24),
                            shape: BoxShape.circle,
                            border: Border.all(color: cs.bg, width: 1.5),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 5),
                // Day letter
                Text(
                  context.weekdayInitial(i),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: day.logged ? cs.textPrimary : cs.textMuted,
                  ),
                ),
                const SizedBox(height: 3),
                // Mode label abbreviation
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
                  decoration: BoxDecoration(
                    color: day.logged
                        ? color.withValues(alpha: 0.12)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    day.logged ? _shortMode(context, day.modeLabel) : '·',
                    style: TextStyle(
                      fontSize: 7.5,
                      fontWeight: FontWeight.w700,
                      color: day.logged ? color : cs.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }

  String _shortMode(BuildContext context, String label) => switch (label) {
        'Train Day' => context.l10n.train,
        'Rest Day' => context.l10n.rest,
        'Bulking' => context.l10n.bulk,
        'Cutting' => context.l10n.cut,
        _ => context.l10n.maint,
      };
}

// ── Macro averages ────────────────────────────────────────────────────────────

class _MacroAveragesCard extends StatelessWidget {
  const _MacroAveragesCard({required this.report});
  final WeeklyReportData report;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final rows = [
      (
        context.l10n.calories,
        'kcal',
        report.avgActual.kcal,
        report.avgGoal.kcal,
        report.daysHitKcal,
        cs.kcalColor
      ),
      (
        context.l10n.protein,
        'g',
        report.avgActual.protein,
        report.avgGoal.protein,
        report.daysHitProtein,
        AppColors.protein
      ),
      (
        context.l10n.carbs,
        'g',
        report.avgActual.carbs,
        report.avgGoal.carbs,
        report.daysHitCarbs,
        AppColors.carbs
      ),
      (
        context.l10n.fat,
        'g',
        report.avgActual.fat,
        report.avgGoal.fat,
        report.daysHitFat,
        AppColors.fat
      ),
    ];

    return SectionCard(
      title: context.l10n.weeklyAverages,
      child: Column(
        children: [
          for (int i = 0; i < rows.length; i++) ...[
            if (i > 0) const SizedBox(height: 16),
            _MacroRow(
              label: rows[i].$1,
              unit: rows[i].$2,
              actual: rows[i].$3,
              goal: rows[i].$4,
              daysHit: rows[i].$5,
              color: rows[i].$6,
            ),
          ],
        ],
      ),
    );
  }
}

class _MacroRow extends StatelessWidget {
  const _MacroRow({
    required this.label,
    required this.unit,
    required this.actual,
    required this.goal,
    required this.daysHit,
    required this.color,
  });

  final String label;
  final String unit;
  final double actual;
  final double goal;
  final int daysHit;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final progress = safeProgress(actual, goal);

    return Column(
      children: [
        Row(
          children: [
            SizedBox(
              width: 64,
              child: Text(label,
                  style: TextStyle(fontSize: 12, color: cs.textMuted)),
            ),
            Text(
              '${actual.round()} $unit',
              style: TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w700, color: color),
            ),
            const SizedBox(width: 4),
            Text(
              '/ ${goal.round()}',
              style: TextStyle(fontSize: 11, color: cs.textMuted),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: daysHit > 0 ? color.withValues(alpha: 0.12) : cs.bg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                    color: daysHit > 0
                        ? color.withValues(alpha: 0.35)
                        : cs.border),
              ),
              child: Text(
                '$daysHit/7 d',
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                  color: daysHit > 0 ? color : cs.textMuted,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 6,
            backgroundColor: color.withValues(alpha: 0.12),
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}

// ── Calorie journey — BarChart (daily) + balance line ────────────────────────

class _CalorieJourneyCard extends StatelessWidget {
  const _CalorieJourneyCard({required this.report});
  final WeeklyReportData report;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final kcalColor = cs.kcalColor;
    final isSurplus = report.totalSurplus >= 0;
    final balColor = isSurplus ? AppColors.success : AppColors.danger;

    // Bar groups — one per day
    final maxKcal = report.days
        .map((d) => d.totals.kcal)
        .fold(0.0, (a, b) => math.max(a, b));

    final barGroups = List.generate(7, (i) {
      final day = report.days[i];
      return BarChartGroupData(
        x: i,
        barRods: [
          BarChartRodData(
            toY: day.logged ? day.totals.kcal : 0,
            width: 20,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
            gradient: day.logged
                ? LinearGradient(
                    colors: [kcalColor, kcalColor.withValues(alpha: 0.5)],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  )
                : null,
            color: day.logged ? null : cs.border.withValues(alpha: 0.4),
          ),
        ],
      );
    });

    // Cumulative balance line spots
    final balSpots = <FlSpot>[];
    for (int i = 0; i < report.cumulativeBalance.length; i++) {
      balSpots.add(FlSpot(i.toDouble(), report.cumulativeBalance[i]));
    }
    final balMin =
        report.cumulativeBalance.fold(0.0, (a, b) => math.min(a, b)) * 1.2;
    final balMax =
        report.cumulativeBalance.fold(0.0, (a, b) => math.max(a, b)) * 1.2;
    final balRange = math.max(math.max(balMax, -balMin), 200.0);

    return SectionCard(
      title: context.l10n.calorieJourney,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Total balance chip
          Row(
            children: [
              Icon(
                isSurplus
                    ? Icons.trending_up_rounded
                    : Icons.trending_down_rounded,
                color: balColor,
                size: 16,
              ),
              const SizedBox(width: 6),
              RichText(
                text: TextSpan(
                  style: TextStyle(fontSize: 12, color: cs.textMuted),
                  children: [
                    TextSpan(
                      text:
                          '${isSurplus ? '+' : ''}${report.totalSurplus.round()} kcal ',
                      style: TextStyle(
                          fontWeight: FontWeight.w700, color: balColor),
                    ),
                    TextSpan(
                      text: isSurplus
                          ? context.l10n.weeklySurplus
                          : context.l10n.weeklyDeficit,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Daily kcal bar chart
          SizedBox(
            height: 150,
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: maxKcal * 1.15,
                minY: 0,
                barGroups: barGroups,
                gridData: FlGridData(show: false),
                borderData: FlBorderData(show: false),
                barTouchData: BarTouchData(enabled: false),
                titlesData: FlTitlesData(
                  leftTitles:
                      AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles:
                      AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  topTitles:
                      AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 20,
                      getTitlesWidget: (v, _) {
                        final i = v.toInt();
                        if (i < 0 || i > 6) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(context.weekdayInitial(i),
                              style:
                                  TextStyle(fontSize: 10, color: cs.textMuted)),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Divider + cumulative balance label
          Row(
            children: [
              Expanded(child: Divider(color: cs.border, height: 1)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                  context.l10n.cumulativeBalance,
                  style: TextStyle(
                      fontSize: 10, color: cs.textMuted, letterSpacing: 0.4),
                ),
              ),
              Expanded(child: Divider(color: cs.border, height: 1)),
            ],
          ),
          const SizedBox(height: 12),

          // Cumulative balance line chart
          if (balSpots.length >= 2)
            SizedBox(
              height: 90,
              child: LineChart(
                LineChartData(
                  gridData: FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  minX: 0,
                  maxX: 6,
                  minY: -balRange,
                  maxY: balRange,
                  lineTouchData: LineTouchData(enabled: false),
                  extraLinesData: ExtraLinesData(horizontalLines: [
                    HorizontalLine(
                      y: 0,
                      color: cs.textMuted.withValues(alpha: 0.35),
                      strokeWidth: 1,
                      dashArray: [4, 4],
                    ),
                  ]),
                  titlesData: FlTitlesData(
                    leftTitles:
                        AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles:
                        AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    topTitles:
                        AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    bottomTitles:
                        AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: balSpots,
                      isCurved: true,
                      color: balColor,
                      barWidth: 2.5,
                      dotData: FlDotData(
                        show: true,
                        getDotPainter: (spot, _, __, ___) => FlDotCirclePainter(
                          radius: 3.5,
                          color: spot.y >= 0
                              ? AppColors.success
                              : AppColors.danger,
                          strokeWidth: 0,
                          strokeColor: Colors.transparent,
                        ),
                      ),
                      belowBarData: BarAreaData(
                        show: true,
                        gradient: LinearGradient(
                          colors: [
                            AppColors.success.withValues(alpha: 0.18),
                            Colors.transparent,
                          ],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                        ),
                        cutOffY: 0,
                        applyCutOffY: true,
                      ),
                      aboveBarData: BarAreaData(
                        show: true,
                        gradient: LinearGradient(
                          colors: [
                            AppColors.danger.withValues(alpha: 0.18),
                            Colors.transparent,
                          ],
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                        ),
                        cutOffY: 0,
                        applyCutOffY: true,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ── Meal spotlight — donut + protein bar chart ────────────────────────────────

class _MealSpotlightCard extends StatefulWidget {
  const _MealSpotlightCard({required this.report});
  final WeeklyReportData report;

  @override
  State<_MealSpotlightCard> createState() => _MealSpotlightCardState();
}

class _MealSpotlightCardState extends State<_MealSpotlightCard> {
  int? _touched;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final report = widget.report;
    final slots = ['breakfast', 'lunch', 'dinner', 'snack'];

    // Donut sections — kcal by slot (exclude slots with 0 kcal).
    // secIdx tracks the position WITHIN sections so _touched aligns with
    // touchedSectionIndex returned by fl_chart (which skips empty slots).
    final totalKcal =
        slots.fold(0.0, (s, sl) => s + (report.kcalBySlot[sl] ?? 0));
    final sections = <PieChartSectionData>[];
    int secIdx = 0;
    for (final sl in slots) {
      final kcal = report.kcalBySlot[sl] ?? 0;
      if (kcal <= 0) continue;
      final isTouched = _touched == secIdx;
      final color = _mealColors[sl]!;
      sections.add(PieChartSectionData(
        value: kcal,
        color: color,
        radius: isTouched ? 58 : 48,
        showTitle: isTouched,
        title: '${(kcal / totalKcal * 100).round()}%',
        titleStyle: const TextStyle(
            fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white),
      ));
      secIdx++;
    }

    // Protein bar chart data
    final maxProtein = slots
        .map((sl) => report.proteinBySlot[sl] ?? 0)
        .fold(1.0, (a, b) => math.max(a, b));

    return SectionCard(
      title: context.l10n.mealSpotlight,
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Donut
              SizedBox(
                width: 150,
                height: 150,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    PieChart(
                      PieChartData(
                        startDegreeOffset: -90,
                        sectionsSpace: 2,
                        centerSpaceRadius: 38,
                        sections: sections.isEmpty ? _emptySlices() : sections,
                        pieTouchData: PieTouchData(
                          touchCallback: (event, response) {
                            setState(() {
                              if (event.isInterestedForInteractions &&
                                  response?.touchedSection != null) {
                                _touched = response!
                                    .touchedSection!.touchedSectionIndex;
                              } else {
                                _touched = null;
                              }
                            });
                          },
                        ),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${totalKcal.round()}',
                          style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: cs.kcalColor),
                        ),
                        Text('kcal',
                            style:
                                TextStyle(fontSize: 10, color: cs.textMuted)),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Legend
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: slots.map((sl) {
                    final kcal = report.kcalBySlot[sl] ?? 0;
                    final color = _mealColors[sl]!;
                    final pct =
                        totalKcal > 0 ? (kcal / totalKcal * 100).round() : 0;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Text(_mealEmojis[sl]!,
                              style: const TextStyle(fontSize: 12)),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              sl[0].toUpperCase() + sl.substring(1),
                              style:
                                  TextStyle(fontSize: 11, color: cs.textMuted),
                            ),
                          ),
                          Text(
                            '$pct%',
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: kcal > 0 ? color : cs.textMuted),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),
          // Divider
          Row(
            children: [
              Expanded(child: Divider(color: cs.border, height: 1)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(context.l10n.proteinByMeal,
                    style: TextStyle(
                        fontSize: 10, color: cs.textMuted, letterSpacing: 0.4)),
              ),
              Expanded(child: Divider(color: cs.border, height: 1)),
            ],
          ),
          const SizedBox(height: 14),

          // Protein bar chart
          SizedBox(
            height: 110,
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: maxProtein * 1.25,
                minY: 0,
                barTouchData: BarTouchData(enabled: false),
                gridData: FlGridData(show: false),
                borderData: FlBorderData(show: false),
                barGroups: List.generate(slots.length, (i) {
                  final sl = slots[i];
                  final protein = report.proteinBySlot[sl] ?? 0;
                  final color = _mealColors[sl]!;
                  return BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        toY: protein,
                        width: 28,
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(7)),
                        gradient: LinearGradient(
                          colors: [color, color.withValues(alpha: 0.5)],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                        ),
                      ),
                    ],
                  );
                }),
                titlesData: FlTitlesData(
                  leftTitles:
                      AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles:
                      AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  topTitles:
                      AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 32,
                      getTitlesWidget: (v, _) {
                        final i = v.toInt();
                        if (i < 0 || i >= slots.length) {
                          return const SizedBox.shrink();
                        }
                        final sl = slots[i];
                        final protein = report.proteinBySlot[sl] ?? 0;
                        return Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(_mealEmojis[sl]!,
                                style: const TextStyle(fontSize: 13)),
                            Text('${protein.round()}g',
                                style: TextStyle(
                                    fontSize: 8,
                                    color:
                                        AppColorScheme.of(context).textMuted)),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<PieChartSectionData> _emptySlices() => [
        PieChartSectionData(
          value: 1,
          color: AppColorScheme.of(context).border,
          radius: 48,
          showTitle: false,
        ),
      ];
}

// ── Macro Trends ──────────────────────────────────────────────────────────────

class _MacroTrendCard extends StatelessWidget {
  const _MacroTrendCard({required this.report});
  final WeeklyReportData report;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final kcalColor = cs.kcalColor;

    final loggedCount = report.days.where((d) => d.logged).length;
    if (loggedCount < 2) return const SizedBox.shrink();

    final kcalSpots = <FlSpot>[];
    final kcalGoalSpots = <FlSpot>[];
    final proteinSpots = <FlSpot>[];
    final carbsSpots = <FlSpot>[];
    final fatSpots = <FlSpot>[];

    for (int i = 0; i < 7; i++) {
      final day = report.days[i];
      if (day.goals.kcal > 0) {
        kcalGoalSpots.add(FlSpot(i.toDouble(), day.goals.kcal));
      }
      if (day.logged) {
        kcalSpots.add(FlSpot(i.toDouble(), day.totals.kcal));
        proteinSpots.add(FlSpot(i.toDouble(), day.totals.protein));
        carbsSpots.add(FlSpot(i.toDouble(), day.totals.carbs));
        fatSpots.add(FlSpot(i.toDouble(), day.totals.fat));
      }
    }

    final maxKcal = [
      ...kcalSpots.map((s) => s.y),
      ...kcalGoalSpots.map((s) => s.y),
    ].fold(1.0, math.max);

    final maxMacro = [
      ...proteinSpots.map((s) => s.y),
      ...carbsSpots.map((s) => s.y),
      ...fatSpots.map((s) => s.y),
    ].fold(1.0, math.max);

    FlTitlesData _titles({required bool showBottom}) => FlTitlesData(
          leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: showBottom,
              reservedSize: 18,
              getTitlesWidget: (v, _) {
                final i = v.toInt();
                if (i < 0 || i > 6) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(context.weekdayInitial(i),
                      style: TextStyle(fontSize: 10, color: cs.textMuted)),
                );
              },
            ),
          ),
        );

    LineChartBarData _line(List<FlSpot> spots, Color color,
            {bool dashed = false}) =>
        LineChartBarData(
          spots: spots,
          isCurved: true,
          color: color,
          barWidth: dashed ? 1.5 : 2,
          dotData: FlDotData(
            show: true,
            getDotPainter: (_, __, ___, ____) => FlDotCirclePainter(
              radius: 3,
              color: color,
              strokeWidth: 0,
              strokeColor: Colors.transparent,
            ),
          ),
          dashArray: dashed ? [4, 3] : null,
          belowBarData: BarAreaData(show: false),
        );

    return SectionCard(
      title: context.l10n.macroTrends,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Calories line ──────────────────────────────────────────────────
          SizedBox(
            height: 110,
            child: LineChart(
              LineChartData(
                minX: 0,
                maxX: 6,
                minY: 0,
                maxY: maxKcal * 1.2,
                gridData: FlGridData(show: false),
                borderData: FlBorderData(show: false),
                lineTouchData: LineTouchData(enabled: false),
                titlesData: _titles(showBottom: false),
                lineBarsData: [
                  if (kcalGoalSpots.length >= 2)
                    _line(kcalGoalSpots, kcalColor.withValues(alpha: 0.4),
                        dashed: true),
                  if (kcalSpots.length >= 2) _line(kcalSpots, kcalColor),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          // Kcal legend
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _TrendLegendLine(color: kcalColor, label: context.l10n.calories),
              const SizedBox(width: 16),
              _TrendLegendLine(
                  color: kcalColor.withValues(alpha: 0.4),
                  label: context.l10n.goal,
                  dashed: true),
            ],
          ),

          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: Divider(color: cs.border, height: 1)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(context.l10n.proteinCarbsFat,
                    style: TextStyle(
                        fontSize: 10, color: cs.textMuted, letterSpacing: 0.4)),
              ),
              Expanded(child: Divider(color: cs.border, height: 1)),
            ],
          ),
          const SizedBox(height: 12),

          // ── Macros line ────────────────────────────────────────────────────
          SizedBox(
            height: 110,
            child: LineChart(
              LineChartData(
                minX: 0,
                maxX: 6,
                minY: 0,
                maxY: maxMacro * 1.2,
                gridData: FlGridData(show: false),
                borderData: FlBorderData(show: false),
                lineTouchData: LineTouchData(enabled: false),
                titlesData: _titles(showBottom: true),
                lineBarsData: [
                  if (proteinSpots.length >= 2)
                    _line(proteinSpots, AppColors.protein),
                  if (carbsSpots.length >= 2)
                    _line(carbsSpots, AppColors.carbs),
                  if (fatSpots.length >= 2) _line(fatSpots, AppColors.fat),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _TrendLegendLine(
                  color: AppColors.protein, label: context.l10n.protein),
              const SizedBox(width: 16),
              _TrendLegendLine(
                  color: AppColors.carbs, label: context.l10n.carbs),
              const SizedBox(width: 16),
              _TrendLegendLine(color: AppColors.fat, label: context.l10n.fat),
            ],
          ),
        ],
      ),
    );
  }
}

class _TrendLegendLine extends StatelessWidget {
  const _TrendLegendLine(
      {required this.color, required this.label, this.dashed = false});
  final Color color;
  final String label;
  final bool dashed;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 18,
          height: 10,
          child:
              CustomPaint(painter: _LinePainter(color: color, dashed: dashed)),
        ),
        const SizedBox(width: 4),
        Text(label,
            style: TextStyle(
                fontSize: 10, color: AppColorScheme.of(context).textMuted)),
      ],
    );
  }
}

class _LinePainter extends CustomPainter {
  const _LinePainter({required this.color, required this.dashed});
  final Color color;
  final bool dashed;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    final y = size.height / 2;
    if (!dashed) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    } else {
      double x = 0;
      while (x < size.width) {
        canvas.drawLine(
            Offset(x, y), Offset(math.min(x + 4, size.width), y), paint);
        x += 7;
      }
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.color != color || old.dashed != dashed;
}

// ── Weekday vs Weekend ────────────────────────────────────────────────────────

class _WeekdayWeekendCard extends StatelessWidget {
  const _WeekdayWeekendCard({required this.report});
  final WeeklyReportData report;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);

    return SectionCard(
      title: context.l10n.weekdaysVsWeekend,
      child: Row(
        children: [
          Expanded(
            child: _DayTypeColumn(
              label: context.l10n.weekdays,
              logged: report.weekdayLogged,
              total: 5,
              avg: report.weekdayAvg,
              color: AppColors.protein,
            ),
          ),
          Container(width: 1, height: 100, color: cs.border),
          Expanded(
            child: _DayTypeColumn(
              label: context.l10n.weekend,
              logged: report.weekendLogged,
              total: 2,
              avg: report.weekendAvg,
              color: cs.kcalColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _DayTypeColumn extends StatelessWidget {
  const _DayTypeColumn({
    required this.label,
    required this.logged,
    required this.total,
    required this.avg,
    required this.color,
  });
  final String label;
  final int logged;
  final int total;
  final MacroValues avg;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    return Column(
      children: [
        Text(label,
            style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: cs.textMuted)),
        const SizedBox(height: 4),
        Text(
          context.l10n.valueValueDays((logged).toString(), (total).toString()),
          style: TextStyle(fontSize: 10, color: cs.textMuted),
        ),
        const SizedBox(height: 10),
        if (logged > 0) ...[
          _MiniStat(value: '${avg.kcal.round()}', unit: 'kcal', color: color),
          const SizedBox(height: 6),
          _MiniStat(
              value: '${avg.protein.round()}g',
              unit: 'protein',
              color: AppColors.protein),
          const SizedBox(height: 6),
          _MiniStat(
              value: '${avg.carbs.round()}g',
              unit: 'carbs',
              color: AppColors.carbs),
          const SizedBox(height: 6),
          _MiniStat(
              value: '${avg.fat.round()}g', unit: 'fat', color: AppColors.fat),
        ] else
          Text(context.l10n.noData,
              style: TextStyle(fontSize: 11, color: cs.textMuted)),
      ],
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat(
      {required this.value, required this.unit, required this.color});
  final String value;
  final String unit;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(value,
            style: TextStyle(
                fontSize: 14, fontWeight: FontWeight.w700, color: color)),
        const SizedBox(width: 3),
        Text(unit, style: TextStyle(fontSize: 10, color: cs.textMuted)),
      ],
    );
  }
}

// ── Week-over-week ────────────────────────────────────────────────────────────

class _WeekOverWeekCard extends StatelessWidget {
  const _WeekOverWeekCard({required this.report});
  final WeeklyReportData report;

  @override
  Widget build(BuildContext context) {
    final prev = report.prevWeekAvg!;
    final curr = report.avgActual;

    return SectionCard(
      title: context.l10n.weekOverWeek,
      child: Column(
        children: [
          // Prev week note
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              context.l10n.vsPreviousWeekValueDaysLogged(
                  (report.prevWeekLogged).toString()),
              style: TextStyle(
                  fontSize: 10, color: AppColorScheme.of(context).textMuted),
            ),
          ),
          Row(
            children: [
              _DeltaChip(
                  label: context.l10n.calories,
                  curr: curr.kcal,
                  prev: prev.kcal,
                  color: AppColorScheme.of(context).kcalColor),
              const SizedBox(width: 8),
              _DeltaChip(
                  label: context.l10n.protein,
                  curr: curr.protein,
                  prev: prev.protein,
                  color: AppColors.protein),
              const SizedBox(width: 8),
              _DeltaChip(
                  label: context.l10n.carbs,
                  curr: curr.carbs,
                  prev: prev.carbs,
                  color: AppColors.carbs),
              const SizedBox(width: 8),
              _DeltaChip(
                  label: context.l10n.fat,
                  curr: curr.fat,
                  prev: prev.fat,
                  color: AppColors.fat),
            ],
          ),
        ],
      ),
    );
  }
}

class _DeltaChip extends StatelessWidget {
  const _DeltaChip({
    required this.label,
    required this.curr,
    required this.prev,
    required this.color,
  });
  final String label;
  final double curr;
  final double prev;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final delta = prev > 0 ? ((curr - prev) / prev * 100) : 0.0;
    final isUp = delta >= 0;
    final sign = isUp ? '+' : '';
    final dColor = isUp ? AppColors.success : AppColors.danger;

    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Column(
          children: [
            Text(label,
                style: TextStyle(fontSize: 9, color: cs.textMuted),
                textAlign: TextAlign.center),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                    isUp
                        ? Icons.arrow_upward_rounded
                        : Icons.arrow_downward_rounded,
                    size: 11,
                    color: dColor),
                const SizedBox(width: 2),
                Text(
                  '$sign${delta.abs().round()}%',
                  style: TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w800, color: dColor),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ── Food variety ──────────────────────────────────────────────────────────────

class _FoodVarietyCard extends StatelessWidget {
  const _FoodVarietyCard({required this.report});
  final WeeklyReportData report;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);

    return SectionCard(
      title: context.l10n.foodVariety,
      child: Row(
        children: [
          // Unique foods stat
          Expanded(
            child: Column(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: AppColors.protein.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                    border: Border.all(
                        color: AppColors.protein.withValues(alpha: 0.3)),
                  ),
                  child: Center(
                    child: Text(
                      '${report.uniqueFoodsCount}',
                      style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: AppColors.protein),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(context.l10n.uniqueFoods,
                    style: TextStyle(fontSize: 11, color: cs.textMuted)),
              ],
            ),
          ),

          Container(width: 1, height: 70, color: cs.border),

          // Most logged food
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.l10n.mostLogged,
                      style: TextStyle(fontSize: 10, color: cs.textMuted)),
                  const SizedBox(height: 6),
                  if (report.topFoodName != null) ...[
                    Text(
                      localizedSeedName(
                          context, report.topFoodId, report.topFoodName!),
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: cs.textPrimary),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      context.l10n
                          .valueThisWeek((report.topFoodFrequency).toString()),
                      style: TextStyle(fontSize: 11, color: cs.kcalColor),
                    ),
                  ] else
                    Text('—', style: TextStyle(color: cs.textMuted)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Highlights / achievements ─────────────────────────────────────────────────

class _Achievement {
  const _Achievement(this.icon, this.label, this.color);
  final IconData icon;
  final String label;
  final Color color;
}

class _HighlightsCard extends StatelessWidget {
  const _HighlightsCard({required this.achievements});
  final List<_Achievement> achievements;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: context.l10n.highlights,
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        children:
            achievements.map((a) => _AchievementChip(achievement: a)).toList(),
      ),
    );
  }
}

class _AchievementChip extends StatelessWidget {
  const _AchievementChip({required this.achievement});
  final _Achievement achievement;

  @override
  Widget build(BuildContext context) {
    final c = achievement.color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: c.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(achievement.icon, size: 15, color: c),
          const SizedBox(width: 6),
          Text(
            achievement.label,
            style:
                TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c),
          ),
        ],
      ),
    );
  }
}

// ── Weekly reports history list ───────────────────────────────────────────────

class WeeklyReportsScreen extends ConsumerWidget {
  const WeeklyReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final atTable = ref.watch(visualStyleProvider) == VisualStyle.atTable;
    final loggedDates = ref.watch(loggedDatesProvider);
    return Theme(
      data: atTable ? AtTable.theme(Theme.of(context)) : Theme.of(context),
      child: Builder(
        builder: (context) {
          final cs = AppColorScheme.of(context);
          return Scaffold(
            appBar: AppBar(
              title: atTable ? null : Text(context.l10n.weeklyReports),
            ),
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (atTable)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                    child: WeeklyReviewCover(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.l10n.weeklyReports,
                              style: AtTable.display(
                                context,
                                42,
                              ).copyWith(color: WeeklyReviewCover.ink),
                            ),
                            Text(
                              context.l10n.yourCompletedWeeks,
                              style: TextStyle(
                                color: WeeklyReviewCover.mutedInk,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                Expanded(
                  child: loggedDates.when(
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (_, __) => Center(
                      child: Text(
                        context.l10n.unableToLoadHistory,
                        style: TextStyle(color: cs.textMuted),
                      ),
                    ),
                    data: (dates) {
                      final weeks = _computeAvailableWeeks(dates);
                      return atTable
                          ? _AtTableReportsArchive(
                              weeks: weeks,
                              onOpen: (monday) =>
                                  showWeeklyReportSheet(context, ref, monday),
                            )
                          : _WeeklyReportsListBody(weeks: weeks);
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// Groups logged dates into completed Mon–Sun weeks (excluding the current
  /// incomplete week), sorted newest first. Returns a list of
  /// (mondayISO, daysLogged) records.
  List<(String, int)> _computeAvailableWeeks(List<String> loggedDates) {
    if (loggedDates.isEmpty) return [];

    final now = DateTime.now();
    final currentMonday = now.subtract(Duration(days: now.weekday - 1));
    final currentMondayISO = isoDate(
      DateTime(currentMonday.year, currentMonday.month, currentMonday.day),
    );

    final weekMap = <String, int>{};
    for (final d in loggedDates) {
      final dt = DateTime.parse(d);
      final mon = dt.subtract(Duration(days: dt.weekday - 1));
      final mISO = isoDate(DateTime(mon.year, mon.month, mon.day));
      // Skip the current week — it's not yet complete.
      if (mISO == currentMondayISO) continue;
      weekMap[mISO] = (weekMap[mISO] ?? 0) + 1;
    }

    final sorted = weekMap.entries.toList()
      ..sort((a, b) => b.key.compareTo(a.key));

    return sorted.map((e) => (e.key, e.value)).toList();
  }
}

class _AtTableReportsArchive extends StatelessWidget {
  const _AtTableReportsArchive({required this.weeks, required this.onOpen});

  final List<(String, int)> weeks;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
              14, 0, 14, MediaQuery.paddingOf(context).bottom + 18),
          sliver: weeks.isEmpty
              ? SliverToBoxAdapter(
                  child: SectionCard(
                    title: context.l10n.noCompletedWeeksYet,
                    atTable: true,
                    child: Text(
                        context.l10n.reportsAppearAfterAFullMondaySundayWeek,
                        style: TextStyle(color: cs.textMuted)),
                  ),
                )
              : SliverList.builder(
                  itemCount: weeks.length,
                  itemBuilder: (_, index) {
                    final (date, count) = weeks[index];
                    return _AtTableArchiveRow(
                      mondayISO: date,
                      daysLogged: count,
                      latest: index == 0,
                      onOpen: () => onOpen(date),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _AtTableArchiveRow extends StatelessWidget {
  const _AtTableArchiveRow({
    required this.mondayISO,
    required this.daysLogged,
    required this.latest,
    required this.onOpen,
  });

  final String mondayISO;
  final int daysLogged;
  final bool latest;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final date = DateTime.parse(mondayISO);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(11),
          child: Row(
            children: [
              Container(
                constraints: const BoxConstraints(minWidth: 48),
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 7),
                decoration: BoxDecoration(
                  color: latest ? cs.kcalColor.withValues(alpha: 0.12) : cs.bg,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: ExcludeSemantics(
                  child: Column(
                    children: [
                      Text(context.dateFormat('MMM').format(date),
                          style: TextStyle(fontSize: 10, color: cs.textMuted)),
                      Text('${date.day}',
                          style: AtTable.display(context, 26)
                              .copyWith(color: cs.kcalColor)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (latest)
                      Text(context.l10n.latestReview,
                          style: TextStyle(
                              fontSize: 10,
                              color: cs.kcalColor,
                              fontWeight: FontWeight.w600)),
                    Text(context.weekRange(mondayISO),
                        style: AtTable.display(context, 25)),
                    const SizedBox(height: 4),
                    Text(
                        context.l10n.value7DaysLoggedValue(
                            (daysLogged).toString(), (date.year).toString()),
                        style: TextStyle(fontSize: 11, color: cs.textMuted)),
                    const SizedBox(height: 7),
                    LinearProgressIndicator(
                      value: (daysLogged / 7).clamp(0, 1),
                      minHeight: 3,
                      borderRadius: BorderRadius.circular(3),
                      color: cs.kcalColor,
                      backgroundColor: cs.border,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right, size: 19, color: cs.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}

class _WeeklyReportsListBody extends StatelessWidget {
  const _WeeklyReportsListBody({required this.weeks});

  final List<(String, int)> weeks;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final bottom = MediaQuery.paddingOf(context).bottom;
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottom + 20),
      children: [
        if (weeks.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Column(
              children: [
                Icon(Icons.bar_chart_outlined, size: 40, color: cs.textMuted),
                const SizedBox(height: 12),
                Text(
                  context.l10n.noCompletedWeeksYet,
                  style: TextStyle(color: cs.textMuted, fontSize: 14),
                ),
                const SizedBox(height: 6),
                Text(
                  context.l10n.reportsAppearOnceAFullMonSunWeekPasses,
                  style: TextStyle(color: cs.textMuted, fontSize: 12),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          )
        else
          for (final week in weeks)
            _WeekReportRow(mondayISO: week.$1, daysLogged: week.$2),
      ],
    );
  }
}

class _WeekReportRow extends ConsumerWidget {
  const _WeekReportRow({
    required this.mondayISO,
    required this.daysLogged,
  });
  final String mondayISO;
  final int daysLogged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = AppColorScheme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => showWeeklyReportSheet(context, ref, mondayISO),
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          decoration: BoxDecoration(
            color: cs.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: cs.border),
          ),
          child: Row(
            children: [
              // Calendar icon with subtle kcal tint
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: cs.kcalColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.bar_chart_rounded,
                    color: cs.kcalColor, size: 20),
              ),
              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.weekRange(mondayISO),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: cs.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      context.l10n.value7DaysLogged((daysLogged).toString()),
                      style: TextStyle(fontSize: 12, color: cs.textMuted),
                    ),
                  ],
                ),
              ),

              // Consistency dots
              Row(
                children: List.generate(
                    7,
                    (i) => Container(
                          width: 6,
                          height: 6,
                          margin: const EdgeInsets.only(left: 3),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: i < daysLogged ? cs.kcalColor : cs.border,
                          ),
                        )),
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right_rounded, size: 20, color: cs.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}

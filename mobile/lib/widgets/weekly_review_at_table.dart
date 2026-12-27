import '../l10n/food_localization.dart';
import '../l10n/localization.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/entry.dart';
import '../models/food.dart';
import '../providers/settings_provider.dart';
import '../providers/weekly_report_provider.dart';
import '../theme.dart';
import 'at_table.dart';
import 'at_table_meal_mark.dart';
import 'food_detail/section_card.dart';

const _macros = [
  (key: 'kcal', label: 'Calories', unit: 'kcal'),
  (key: 'protein', label: 'Protein', unit: 'g'),
  (key: 'carbs', label: 'Carbs', unit: 'g'),
  (key: 'fat', label: 'Fat', unit: 'g'),
];

double _actual(MacroValues values, int index) => switch (index) {
      0 => values.kcal,
      1 => values.protein,
      2 => values.carbs,
      _ => values.fat,
    };

double _goal(MacroGoals goals, int index) => switch (index) {
      0 => goals.kcal,
      1 => goals.protein,
      2 => goals.carbs,
      _ => goals.fat,
    };

int _goalsMet(DayReport day) => [
      day.hitKcal,
      day.hitProtein,
      day.hitCarbs,
      day.hitFat,
    ].where((hit) => hit).length;

class AtTableWeeklyReview extends StatefulWidget {
  const AtTableWeeklyReview({
    super.key,
    required this.report,
    required this.scrollController,
  });

  final WeeklyReportData report;
  final ScrollController scrollController;

  @override
  State<AtTableWeeklyReview> createState() => _AtTableWeeklyReviewState();
}

class _AtTableWeeklyReviewState extends State<AtTableWeeklyReview> {
  late int _day;
  int _section = 0;
  int _trend = 0;
  bool _percent = false;
  bool _mealProtein = false;

  WeeklyReportData get report => widget.report;

  @override
  void initState() {
    super.initState();
    final firstLogged = report.days.indexWhere((day) => day.logged);
    _day = report.bestDayIndex ?? math.max(0, firstLogged);
  }

  void _selectSection(int section) {
    setState(() => _section = section);
    if (widget.scrollController.hasClients) widget.scrollController.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    return Column(
      children: [
        Container(
          margin: const EdgeInsets.symmetric(vertical: 9),
          width: 35,
          height: 4,
          decoration: BoxDecoration(
            color: cs.border,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        Expanded(
          child: CustomScrollView(
            controller: widget.scrollController,
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                sliver: SliverToBoxAdapter(child: _hero(context)),
              ),
              PinnedHeaderSliver(
                child: ColoredBox(
                  color: cs.bg,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
                    child: Row(
                      children: [
                        for (final (index, label) in [
                          context.l10n.overview,
                          context.l10n.trends,
                          context.l10n.meals,
                        ].indexed) ...[
                          if (index != 0) const SizedBox(width: 5),
                          Expanded(
                            child: _ReviewTab(
                              label: label,
                              selected: _section == index,
                              onPressed: () => _selectSection(index),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  14,
                  0,
                  14,
                  MediaQuery.paddingOf(context).bottom + 20,
                ),
                sliver: SliverList.list(
                  children: switch (_section) {
                    1 => _trends(context),
                    2 => _meals(context),
                    _ => _overview(context),
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _hero(BuildContext context) {
    const cream = WeeklyReviewCover.ink;
    const muted = WeeklyReviewCover.mutedInk;
    return WeeklyReviewCover(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 10, 13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.l10n.weeklyReview2,
                    style: AtTable.display(context, 44).copyWith(color: cream),
                  ),
                ),
                IconButton(
                  tooltip: context.l10n.closeWeeklyReview,
                  color: cream,
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close, size: 20),
                ),
              ],
            ),
            Text(
              context.weekRange(report.weekStart),
              style: const TextStyle(color: muted),
            ),
            const Divider(height: 17, color: Color(0x80F2D3BD)),
            Wrap(
              spacing: 20,
              runSpacing: 8,
              children: [
                for (final (amount, unit, label) in [
                  ('${report.daysLogged}/7', '', context.l10n.daysLogged),
                  (
                    context.number(report.avgActual.kcal),
                    'kcal',
                    context.l10n.avgCalories,
                  ),
                  (
                    context.number(report.avgActual.protein),
                    'g',
                    context.l10n.avgProtein,
                  ),
                ])
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _ReviewAmount(
                        amount: amount,
                        unit: unit,
                        size: 29,
                        color: cream,
                      ),
                      Text(
                        label,
                        style: const TextStyle(color: muted, fontSize: 11),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _overview(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final day = report.days[_day];
    final perfect = report.days.where((day) => day.hitAll).length;
    final highlights = [
      if (perfect == 1) context.l10n.message1DayWithAllFourGoalsMet,
      if (perfect > 1)
        context.l10n.valueDaysWithAllFourGoalsMet((perfect).toString()),
      if (report.allDaysLogged) context.l10n.fullWeekLogged2,
      if (!report.allDaysLogged && report.daysLogged >= 5)
        context.l10n.valueDaysLoggedThisWeek((report.daysLogged).toString()),
      if (report.proteinEveryLoggedDay)
        context.l10n.proteinGoalMetOnEveryLoggedDay,
    ];
    return [
      SectionCard(
        title: context.l10n.dayByDay,
        atTable: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.l10n.goalsMetOnEachLoggedDay,
              style: TextStyle(color: cs.textMuted, fontSize: 11),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (final (index, item) in report.days.indexed)
                  Expanded(child: _dayButton(context, index, item)),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: cs.bg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          context
                              .dateFormat('EEEE, MMM d')
                              .format(DateTime.parse(day.date)),
                          style: AtTable.display(context, 23),
                        ),
                      ),
                      if (day.logged) ...[
                        const SizedBox(width: 6),
                        Container(
                          key: const ValueKey('weekly-goals-met-badge'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Color.alphaBlend(
                              cs.proteinColor.withValues(alpha: 0.15),
                              cs.card,
                            ),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            context.l10n
                                .value4GoalsMet((_goalsMet(day)).toString()),
                            style: TextStyle(
                              color: cs.proteinColor,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (day.logged) ...[
                    Text(
                      localizedLabel(context, day.modeLabel),
                      style: TextStyle(color: cs.textMuted, fontSize: 11),
                    ),
                    const SizedBox(height: 5),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final columns = constraints.maxWidth / 4 >= 64 &&
                                MediaQuery.textScalerOf(context).scale(12) <= 16
                            ? 4
                            : 2;
                        return Wrap(
                          runSpacing: 6,
                          children: [
                            for (final (i, macro) in _macros.indexed)
                              SizedBox(
                                width: constraints.maxWidth / columns,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _ReviewAmount(
                                      amount: context.number(
                                        _actual(day.totals, i),
                                      ),
                                      unit: macro.unit,
                                      size: 23,
                                      color: cs.macroColor(macro.key),
                                    ),
                                    Text(
                                      localizedLabel(context, macro.label),
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: cs.textMuted,
                                      ),
                                    ),
                                    Text(
                                      _goal(day.goals, i) > 0
                                          ? context.l10n.valueGoal((context
                                                  .number(_goal(day.goals, i)))
                                              .toString())
                                          : context.l10n.noGoal,
                                      style: TextStyle(
                                        fontSize: 9,
                                        color: cs.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ] else
                    Text(
                      context.l10n.noMealsLogged,
                      style: TextStyle(color: cs.textMuted),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 8),
      for (final highlight in highlights)
        Padding(
          padding: const EdgeInsets.fromLTRB(5, 2, 5, 6),
          child: Row(
            children: [
              Icon(Icons.auto_awesome_outlined, size: 14, color: cs.kcalColor),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  highlight,
                  style: TextStyle(color: cs.textMuted, fontSize: 11),
                ),
              ),
            ],
          ),
        ),
    ];
  }

  Widget _dayButton(BuildContext context, int index, DayReport day) {
    final cs = AppColorScheme.of(context);
    final selected = _day == index;
    final date = DateTime.parse(day.date);
    final achieved = _goalsMet(day);
    return Semantics(
      button: true,
      selected: selected,
      label: context.l10n.valueValue3(
          (context.dateFormat('EEEE d').format(date)).toString(),
          (day.logged
                  ? context.l10n.valueOf4GoalsMet((achieved).toString())
                  : context.l10n.noLog)
              .toString()),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => setState(() => _day = index),
        child: ExcludeSemantics(
          child: Ink(
            decoration: BoxDecoration(
              color: selected ? cs.bg : null,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: selected ? cs.border : Colors.transparent,
              ),
            ),
            padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 1),
            child: Column(
              children: [
                Text(
                  context.dateFormat('EEE').format(date),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10, color: cs.textMuted),
                ),
                const SizedBox(height: 4),
                SizedBox.square(
                  dimension: 27,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CircularProgressIndicator(
                        value: achieved / 4,
                        strokeWidth: 2.5,
                        backgroundColor: cs.border,
                        color: cs.kcalColor,
                      ),
                      Text(
                        '${date.day}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _trends(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final macro = _macros[_trend];
    final accent = cs.macroColor(macro.key);
    final maxValue = report.days.fold(
          1.0,
          (maxValue, day) => math.max(
            maxValue,
            math.max(_actual(day.totals, _trend), _goal(day.goals, _trend)),
          ),
        ) *
        1.12;
    return [
      SectionCard(
        title: context.l10n.weeklyTrends,
        atTable: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.l10n.eachMarkerShowsThatDaySGoal,
              style: TextStyle(color: cs.textMuted, fontSize: 11),
            ),
            const SizedBox(height: 5),
            Wrap(
              spacing: 4,
              children: [
                for (final (i, item) in _macros.indexed)
                  ChoiceChip(
                    label: Text(
                      localizedLabel(context, item.label),
                      style: const TextStyle(fontSize: 11),
                    ),
                    selected: _trend == i,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _trend = i),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (final day in report.days)
                  Expanded(
                    child: _TrendBar(
                      label: context
                          .dateFormat('EEE')
                          .format(DateTime.parse(day.date)),
                      amount: day.logged
                          ? _actual(day.totals, _trend) / maxValue
                          : 0,
                      goal: _goal(day.goals, _trend) / maxValue,
                      color: accent,
                      description: day.logged
                          ? '${context.number(_actual(day.totals, _trend))} ${macro.unit}'
                          : context.l10n.noMealsLogged,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      SectionCard(
        title: context.l10n.weeklyAverages2,
        atTable: true,
        child: Column(
          children: [
            for (final (i, item) in _macros.indexed)
              _MetricRow(
                label: localizedLabel(context, item.label),
                value:
                    '${context.number(_actual(report.avgActual, i))} ${item.unit}',
                note: _actual(report.avgGoal, i) > 0
                    ? context.l10n.valueGoal(
                        (context.number(_actual(report.avgGoal, i))).toString())
                    : null,
                color: cs.macroColor(item.key),
              ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      if (report.prevWeekAvg case final previous?) ...[
        _weekComparison(context, previous),
        const SizedBox(height: 10),
      ],
      _expandable(context, context.l10n.calorieJourney, [
        _MetricRow(
          label: context.l10n.weeklyBalance,
          value: '${_signed(report.totalSurplus, 0)} kcal',
          color: cs.kcalColor,
        ),
        for (final (i, balance) in report.cumulativeBalance.indexed)
          if (i < report.days.length)
            _MetricRow(
              label: context
                  .dateFormat('EEE, MMM d')
                  .format(DateTime.parse(report.days[i].date)),
              value: '${_signed(balance, 0)} kcal',
              color: cs.kcalColor,
            ),
      ]),
      const SizedBox(height: 10),
      if (report.weekdayLogged > 0 || report.weekendLogged > 0)
        _expandable(context, context.l10n.weekdaysVsWeekend2, [
          for (final (title, values, count) in [
            (context.l10n.weekdays, report.weekdayAvg, report.weekdayLogged),
            (context.l10n.weekend, report.weekendAvg, report.weekendLogged),
          ]) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: Text(context.l10n
                  .valueValueLogged((title).toString(), (count).toString())),
            ),
            if (count > 0)
              for (final (i, item) in _macros.indexed)
                _MetricRow(
                  label: localizedLabel(context, item.label),
                  value: '${context.number(_actual(values, i))} ${item.unit}',
                  color: cs.macroColor(item.key),
                ),
          ],
        ]),
    ];
  }

  Widget _weekComparison(BuildContext context, MacroValues previous) {
    final cs = AppColorScheme.of(context);
    return SectionCard(
      title: context.l10n.weekOverWeek,
      atTable: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                context.l10n.previousWeekValueDaysLogged(
                    (report.prevWeekLogged).toString()),
                style: TextStyle(color: cs.textMuted, fontSize: 11),
              ),
              SegmentedButton<bool>(
                showSelectedIcon: false,
                style: const ButtonStyle(visualDensity: VisualDensity.compact),
                segments: const [
                  ButtonSegment(value: false, label: Text('kcal / g')),
                  ButtonSegment(value: true, label: Text('%')),
                ],
                selected: {_percent},
                onSelectionChanged: (value) =>
                    setState(() => _percent = value.single),
              ),
            ],
          ),
          const SizedBox(height: 4),
          for (final (i, item) in _macros.indexed)
            _MetricRow(
              label: localizedLabel(context, item.label),
              value: _difference(
                _actual(report.avgActual, i),
                _actual(previous, i),
                item.unit,
              ),
              color: cs.macroColor(item.key),
            ),
        ],
      ),
    );
  }

  String _difference(double current, double previous, String unit) {
    final change = current - previous;
    if (!_percent) return '${_signed(change, 0)} $unit';
    if (previous <= 0) return '—';
    return '${_signed(change / previous * 100, 1)}%';
  }

  String _signed(double value, int decimals) {
    final rounded =
        decimals == 0 ? value.roundToDouble() : (value * 10).round() / 10;
    final formatted = NumberFormat(
      decimals == 0 ? '#,##0' : '#,##0.#',
      context.l10n.localeName,
    ).format(rounded == 0 ? 0 : rounded);
    return rounded > 0 ? '+$formatted' : formatted;
  }

  Widget _expandable(
    BuildContext context,
    String title,
    List<Widget> children,
  ) =>
      Card(
        margin: EdgeInsets.zero,
        elevation: 0,
        child: ExpansionTile(
          title: Text(title, style: AtTable.display(context, 24)),
          shape: const Border(),
          collapsedShape: const Border(),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          children: children,
        ),
      );

  List<Widget> _meals(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final slots = _mealProtein ? report.proteinBySlot : report.kcalBySlot;
    final color = _mealProtein ? cs.proteinColor : cs.kcalColor;
    final unit = _mealProtein ? 'g' : 'kcal';
    final sum = slots.values.fold(0.0, (sum, value) => sum + value);
    return [
      SectionCard(
        title: context.l10n.mealSpotlight,
        atTable: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.l10n.totalsAcrossTheWeek,
              style: TextStyle(color: cs.textMuted, fontSize: 11),
            ),
            const SizedBox(height: 5),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: false, label: Text(context.l10n.calories)),
                ButtonSegment(value: true, label: Text(context.l10n.protein)),
              ],
              selected: {_mealProtein},
              onSelectionChanged: (value) =>
                  setState(() => _mealProtein = value.single),
            ),
            const SizedBox(height: 8),
            if (sum <= 0)
              Text(
                context.l10n.noValueRecordedForThisWeek((unit).toString()),
                style: TextStyle(color: cs.textMuted),
              ),
            for (final meal in mealOrder)
              if ((slots[meal] ?? 0) > 0) ...[
                _MetricRow(
                  leading: AtTableMealMark(meal: meal, size: 16),
                  label: localizedMealLabels(context)[meal] ?? meal,
                  value: '${context.number(slots[meal]!)} $unit',
                  note: '${(100 * slots[meal]! / sum).round()}%',
                  color: color,
                ),
                LinearProgressIndicator(
                  value: (slots[meal]! / sum).clamp(0, 1),
                  color: color,
                  backgroundColor: cs.border,
                  borderRadius: BorderRadius.circular(4),
                  minHeight: 4,
                ),
              ],
          ],
        ),
      ),
      const SizedBox(height: 10),
      SectionCard(
        title: context.l10n.foodVariety,
        atTable: true,
        child: Column(
          children: [
            _MetricRow(
              label: context.l10n.uniqueFoods2,
              value: '${report.uniqueFoodsCount}',
              color: cs.kcalColor,
            ),
            if (report.topFoodName case final name?)
              _MetricRow(
                label: context.l10n.mostLogged,
                value: localizedSeedName(context, report.topFoodId, name),
                note: '${report.topFoodFrequency}×',
                color: cs.kcalColor,
              ),
          ],
        ),
      ),
    ];
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({
    required this.label,
    required this.value,
    required this.color,
    this.note,
    this.leading,
  });

  final String label, value;
  final Color color;
  final String? note;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 7),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: cs.border)),
      ),
      child: Row(
        children: [
          if (leading case final icon?) ...[
            icon,
            const SizedBox(width: 7),
          ],
          Expanded(child: Text(label)),
          const SizedBox(width: 8),
          Flexible(
            child: Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                children: [
                  Text(
                    value,
                    textAlign: TextAlign.right,
                    style: TextStyle(color: color, fontWeight: FontWeight.w700),
                  ),
                  if (note case final detail?)
                    Text(
                      detail,
                      style: TextStyle(color: cs.textMuted, fontSize: 11),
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

class _TrendBar extends StatelessWidget {
  const _TrendBar({
    required this.label,
    required this.amount,
    required this.goal,
    required this.color,
    required this.description,
  });

  final String label, description;
  final double amount, goal;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    const height = 74.0;
    return Tooltip(
      message: '$label · $description',
      child: Column(
        children: [
          Container(
            width: 18,
            height: height,
            decoration: BoxDecoration(
              color: cs.bg,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Stack(
              alignment: Alignment.bottomCenter,
              children: [
                Container(
                  width: 18,
                  height: height * amount,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                if (goal > 0)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: height * goal,
                    child: Container(height: 2, color: cs.textMuted),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 10, color: cs.textMuted),
          ),
        ],
      ),
    );
  }
}

/// Brick-colored cover shared by the review and the archive.
class WeeklyReviewCover extends StatelessWidget {
  const WeeklyReviewCover({super.key, required this.child});

  static const ink = Color(0xFFFFF3E4);
  static const mutedInk = Color(0xFFF2D3BD);
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(19),
        child: ColoredBox(
          color: const Color(0xFF842E20),
          child: CustomPaint(painter: _CoverRings(), child: child),
        ),
      );
}

class _CoverRings extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width - 45, size.height * 0.39);
    final paint = Paint()..style = PaintingStyle.stroke;
    for (final (radius, width, color) in [
      (100.0, 1.0, const Color(0x25FFF2DF)),
      (108.0, 14.0, const Color(0x13FFF2DF)),
      (123.0, 16.0, const Color(0x0CFFF2DF)),
    ]) {
      canvas.drawCircle(
        center,
        radius,
        paint
          ..strokeWidth = width
          ..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_CoverRings oldDelegate) => false;
}

class _ReviewTab extends StatelessWidget {
  const _ReviewTab({
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    return Semantics(
      selected: selected,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: selected ? cs.card : cs.textPrimary,
          backgroundColor: selected ? cs.textPrimary : cs.card,
          side: BorderSide(color: selected ? cs.textPrimary : cs.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(11),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 8),
          minimumSize: const Size(0, 38),
          textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: selected ? cs.card : cs.textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
        ),
      ),
    );
  }
}

class _ReviewAmount extends StatelessWidget {
  const _ReviewAmount({
    required this.amount,
    required this.unit,
    required this.size,
    required this.color,
  });
  final String amount, unit;
  final double size;
  final Color color;
  @override
  Widget build(BuildContext context) => Text.rich(
        TextSpan(
          text: amount,
          children: [
            if (unit.isNotEmpty)
              TextSpan(
                text: ' $unit',
                style: TextStyle(fontSize: size * 0.53),
              ),
          ],
        ),
        style: AtTable.display(context, size).copyWith(color: color),
      );
}

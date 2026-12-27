import '../../../l10n/localization.dart';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/utils.dart';
import '../../../models/food.dart';
import '../../../providers/date_provider.dart';
import '../../../providers/entries_provider.dart';
import '../../../providers/settings_provider.dart';
import '../../../theme.dart';
import '../../../widgets/mode_pill.dart';
import '../../../widgets/at_table.dart';

// ── Layout constants ─────────────────────────────────────────────────────────

/// Height of each macro row (bar track).
const _barRowH = 82.0;

/// Vertical gap between macro rows.
const _rowGap = 10.0;

/// Width of each individual pill bar.
const _barW = 22.0;

/// The track represents goal × _scale so bars can visually overflow the
/// goal-line when consumption exceeds target (no red-color trick needed).
const _scale = 1.30;

/// Pill corner radius.
const _radius = Radius.circular(6);

// ── Macro config ─────────────────────────────────────────────────────────────

const _keys = ['kcal', 'protein', 'carbs', 'fat'];
const _names = {
  'kcal': 'Calories',
  'protein': 'Protein',
  'carbs': 'Carbs',
  'fat': 'Fat'
};
const _units = {'kcal': 'kcal', 'protein': 'g', 'carbs': 'g', 'fat': 'g'};
Map<String, Color> _colorsFor(BuildContext context) => {
      for (final key in _keys) key: AppColorScheme.of(context).macroColor(key),
    };

double _actual(MacroValues t, String k) => switch (k) {
      'kcal' => t.kcal,
      'protein' => t.protein,
      'fat' => t.fat,
      _ => t.carbs
    };
double _goal(MacroGoals g, String k) => switch (k) {
      'kcal' => g.kcal,
      'protein' => g.protein,
      'fat' => g.fat,
      _ => g.carbs
    };

// ─────────────────────────────────────────────────────────────────────────────
// Widget
// ─────────────────────────────────────────────────────────────────────────────

class WeeklyNutritionChart extends ConsumerStatefulWidget {
  const WeeklyNutritionChart(
      {super.key, required this.date, this.atTable = false});
  final bool atTable;
  final String date;

  @override
  ConsumerState<WeeklyNutritionChart> createState() =>
      _WeeklyNutritionChartState();
}

class _WeeklyNutritionChartState extends ConsumerState<WeeklyNutritionChart> {
  late String _sel;
  String _macro = 'kcal';
  bool _rem = false; // false = Consumed, true = Remaining

  @override
  void initState() {
    super.initState();
    _sel = widget.date;
  }

  @override
  void didUpdateWidget(WeeklyNutritionChart old) {
    super.didUpdateWidget(old);
    if (old.date != widget.date) _sel = widget.date;
  }

  Widget _buildAtTable(
    BuildContext context, {
    required List<String> days,
    required List<MacroValues> totals,
    required List<MacroGoals> goals,
    required List<String> modes,
    required int selectedIndex,
  }) {
    final cs = AppColorScheme.of(context);
    final accent = cs.macroColor(_macro);
    final today = todayISO();
    final selectedDate = DateTime.parse(days[selectedIndex]);

    // Use one absolute scale for the week. Each day keeps its own goal marker.
    final values = totals.map((total) => _actual(total, _macro)).toList();
    final targets = goals.map((goal) => _goal(goal, _macro)).toList();
    final scale = max(1.0, [...values, ...targets].fold(0.0, max) * 1.15);

    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(context.l10n.weeklyNutrition,
                    style: AtTable.display(context, 32)),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton.outlined(
                      tooltip: context.l10n.previousWeek,
                      onPressed: () => _moveWeek(-7),
                      icon: const Icon(Icons.chevron_left, size: 18),
                      visualDensity: VisualDensity.compact,
                    ),
                    Text(
                      context.weekRange(widget.date),
                      style: TextStyle(fontSize: 11, color: cs.textMuted),
                    ),
                    IconButton.outlined(
                      tooltip: context.l10n.nextWeek,
                      onPressed: weekDates(today).first == days.first
                          ? null
                          : () => _moveWeek(7),
                      icon: const Icon(Icons.chevron_right, size: 18),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 5,
              runSpacing: 4,
              children: [
                for (final key in _keys)
                  ChoiceChip(
                    label: Text(
                      localizedLabel(context, _names[key]!),
                      style: Theme.of(
                        context,
                      ).textTheme.labelMedium?.copyWith(fontSize: 11),
                    ),
                    selected: _macro == key,
                    showCheckmark: false,
                    labelPadding: const EdgeInsets.symmetric(horizontal: 3),
                    visualDensity: VisualDensity.compact,
                    selectedColor: accent.withValues(alpha: 0.13),
                    onSelected: (_) => _selectMacro(key),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (final (index, day) in days.indexed)
                  Expanded(
                    child: _AtTableWeekDay(
                      date: DateTime.parse(day),
                      amount: _rem
                          ? max(0.0, targets[index] - values[index])
                          : values[index],
                      goal: targets[index],
                      scale: scale,
                      unit: _units[_macro]!,
                      color: accent,
                      selected: index == selectedIndex,
                      onTap: () => setState(() => _sel = day),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 7),
            Row(
              children: [
                Container(width: 12, height: 2, color: cs.textMuted),
                const SizedBox(width: 6),
                Text(
                  context.l10n.dailyGoal,
                  style: TextStyle(fontSize: 10, color: cs.textMuted),
                ),
              ],
            ),
            const SizedBox(height: 10),
            DecoratedBox(
              decoration: BoxDecoration(
                color: cs.bg,
                borderRadius: BorderRadius.circular(15),
              ),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 10,
                      runSpacing: 3,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context
                                  .dateFormat('EEE, MMM d')
                                  .format(selectedDate),
                              style: AtTable.display(context, 23),
                            ),
                            Text(
                              days[selectedIndex].compareTo(today) > 0
                                  ? context.l10n.valueUpcoming((localizedLabel(
                                          context, modes[selectedIndex]))
                                      .toString())
                                  : localizedLabel(
                                      context, modes[selectedIndex]),
                              style: TextStyle(
                                color: cs.textMuted,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                        Semantics(
                          label: context.l10n.weeklyAmounts,
                          child: SegmentedButton<bool>(
                            showSelectedIcon: false,
                            style: const ButtonStyle(
                              visualDensity: VisualDensity.compact,
                              textStyle: WidgetStatePropertyAll(
                                TextStyle(fontSize: 10),
                              ),
                              padding: WidgetStatePropertyAll(
                                EdgeInsets.symmetric(horizontal: 8),
                              ),
                            ),
                            segments: [
                              ButtonSegment(
                                value: false,
                                label: Text(context.l10n.consumed),
                              ),
                              ButtonSegment(
                                value: true,
                                label: Text(context.l10n.remaining),
                              ),
                            ],
                            selected: {_rem},
                            onSelectionChanged: (selection) =>
                                setState(() => _rem = selection.single),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Divider(height: 8, color: cs.border),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final statWidth = constraints.maxWidth / 4;
                        final columns = statWidth < 68 ||
                                MediaQuery.textScalerOf(context).scale(12) > 16
                            ? 2
                            : 4;
                        return Wrap(
                          runSpacing: 9,
                          children: [
                            for (final key in _keys)
                              SizedBox(
                                width: constraints.maxWidth / columns,
                                child: _AtTableWeekStat(
                                  macro: key,
                                  actual: _actual(totals[selectedIndex], key),
                                  target: _goal(goals[selectedIndex], key),
                                  remaining: _rem,
                                  selected: key == _macro,
                                  onTap: () => _selectMacro(key),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _selectMacro(String macro) {
    if (_macro == macro) return;
    setState(() => _macro = macro);
  }

  void _moveWeek(int days) {
    final requested = DateTime.parse(widget.date).add(Duration(days: days));
    final now = DateTime.now();
    ref.read(dashboardDateProvider.notifier).state = DateFormat(
      'yyyy-MM-dd',
    ).format(requested.isAfter(now) ? now : requested);
  }

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final colors = _colorsFor(context);
    final days = weekDates(widget.date);
    final settings = ref.watch(settingsProvider);
    final totals = days.map((d) => ref.watch(macroTotalsProvider(d))).toList();
    final goals = days.map((d) => settings.goalsForDate(d)).toList();
    final dotColors = days
        .map((d) => modeColor(settings.modeLabelForDate(d), context))
        .toList();

    final selIdx = days.indexOf(_sel).clamp(0, 6);
    if (widget.atTable) {
      return _buildAtTable(
        context,
        days: days,
        totals: totals,
        goals: goals,
        modes: days.map(settings.modeLabelForDate).toList(),
        selectedIndex: selIdx,
      );
    }
    final selTotals = totals[selIdx];
    final selGoals = goals[selIdx];

    // ── total chart height (used by KPI rows to align with bars) ──────────
    final gridH = _keys.length * _barRowH + (_keys.length - 1) * _rowGap;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header ─────────────────────────────────────────────────────
            Row(
              children: [
                Text(context.l10n.weeklyNutrition,
                    style:
                        TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                const Spacer(),
                _NavBtn(
                  icon: Icons.chevron_left,
                  onPressed: () {
                    final prev = DateTime.parse(widget.date)
                        .subtract(const Duration(days: 7));
                    ref.read(dashboardDateProvider.notifier).state =
                        DateFormat('yyyy-MM-dd').format(prev);
                  },
                ),
                const SizedBox(width: 4),
                Text(context.weekRange(widget.date),
                    style: TextStyle(
                        fontSize: 11,
                        color: AppColorScheme.of(context).textMuted)),
                const SizedBox(width: 4),
                _NavBtn(
                  icon: Icons.chevron_right,
                  onPressed: days.last == todayISO()
                      ? null
                      : () {
                          final next = DateTime.parse(widget.date)
                              .add(const Duration(days: 7));
                          if (next.isAfter(DateTime.now())) return;
                          ref.read(dashboardDateProvider.notifier).state =
                              DateFormat('yyyy-MM-dd').format(next);
                        },
                ),
              ],
            ),
            const SizedBox(height: 14),

            // ── Grid + KPI ─────────────────────────────────────────────────
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 7-day bar grid
                Expanded(
                  child: _Grid(
                    days: days,
                    totals: totals,
                    goals: goals,
                    dotColors: dotColors,
                    selectedDay: _sel,
                    showRemaining: _rem,
                    onDayTap: (d) => setState(() => _sel = d),
                  ),
                ),
                const SizedBox(width: 10),

                // KPI panel — one row per macro, vertically aligned to bars
                SizedBox(
                  width: 90,
                  height: gridH + 22, // +22 for day-label row below bars
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.start,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (int i = 0; i < _keys.length; i++) ...[
                        if (i > 0) const SizedBox(height: _rowGap),
                        _KpiCell(
                          macroKey: _keys[i],
                          actual: _actual(selTotals, _keys[i]),
                          goal: _goal(selGoals, _keys[i]),
                          color: colors[_keys[i]]!,
                          showRem: _rem,
                          height: _barRowH,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // ── Consumed / Remaining toggle ─────────────────────────────────
            Center(
              child: Container(
                decoration: BoxDecoration(
                  color: cs.bg,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: cs.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _ToggleBtn(context.l10n.consumed, !_rem,
                        () => setState(() => _rem = false)),
                    _ToggleBtn(context.l10n.remaining, _rem,
                        () => setState(() => _rem = true)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AtTableWeekDay extends StatelessWidget {
  const _AtTableWeekDay({
    required this.date,
    required this.amount,
    required this.goal,
    required this.scale,
    required this.unit,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final DateTime date;
  final double amount, goal, scale;
  final String unit;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final day = context.dateFormat('EEE').format(date);
    const height = 94.0;
    final radius = BorderRadius.circular(11);
    return Semantics(
      button: true,
      selected: selected,
      label:
          '${context.dateFormat('EEE, MMM d').format(date)}, ${context.number(amount)} $unit',
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: ExcludeSemantics(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 2),
            padding: const EdgeInsets.fromLTRB(2, 4, 2, 5),
            decoration: BoxDecoration(
              color: selected ? cs.bg : null,
              borderRadius: radius,
              border: Border.all(
                color: selected ? cs.border : Colors.transparent,
              ),
            ),
            child: Column(
              children: [
                Container(
                  width: 23,
                  height: height,
                  decoration: BoxDecoration(
                    color: cs.border,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Stack(
                    alignment: Alignment.bottomCenter,
                    clipBehavior: Clip.none,
                    children: [
                      AnimatedContainer(
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 220),
                        height: height * (amount / scale).clamp(0.0, 1.0),
                        decoration: BoxDecoration(
                          color: selected
                              ? color
                              : Color.alphaBlend(
                                  color.withValues(alpha: 0.63),
                                  cs.card,
                                ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      if (goal > 0)
                        Positioned(
                          left: -2,
                          right: -2,
                          bottom: height * (goal / scale).clamp(0.0, 1.0),
                          child: Container(
                            height: 2,
                            decoration: BoxDecoration(
                              color: cs.textMuted,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  day,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10, color: cs.textMuted),
                ),
                Text(
                  '${date.day}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AtTableWeekStat extends StatelessWidget {
  const _AtTableWeekStat({
    required this.macro,
    required this.actual,
    required this.target,
    required this.remaining,
    required this.selected,
    required this.onTap,
  });

  final String macro;
  final double actual, target;
  final bool remaining, selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final accent = cs.macroColor(macro);
    final unit = _units[macro]!;
    final balance = target - actual;
    final display = remaining ? balance.abs() : actual;
    final hasGoal = target > 0;
    return Semantics(
      button: true,
      selected: selected,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Material(
          color: selected ? accent.withValues(alpha: 0.1) : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(9),
            side: BorderSide(
              color:
                  selected ? accent.withValues(alpha: 0.6) : Colors.transparent,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      text:
                          remaining && !hasGoal ? '—' : context.number(display),
                      children: [
                        if (!remaining || hasGoal)
                          TextSpan(
                            text: ' $unit',
                            style: const TextStyle(fontSize: 12),
                          ),
                      ],
                    ),
                    style: AtTable.display(context, 24)
                        .copyWith(color: selected ? accent : cs.textPrimary),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    localizedLabel(context, _names[macro]!),
                    style: TextStyle(
                      fontSize: 10,
                      color: selected ? accent : cs.textMuted,
                      fontWeight:
                          selected ? FontWeight.w700 : FontWeight.normal,
                    ),
                  ),
                  Text(
                    hasGoal
                        ? remaining && balance < 0
                            ? context.l10n.overGoal
                            : '${context.number(target)} $unit goal'
                        : context.l10n.noGoal,
                    style: TextStyle(fontSize: 9, color: cs.textMuted),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Grid — 7 columns, 4 macro rows each
// ─────────────────────────────────────────────────────────────────────────────

class _Grid extends StatelessWidget {
  const _Grid({
    required this.days,
    required this.totals,
    required this.goals,
    required this.dotColors,
    required this.selectedDay,
    required this.showRemaining,
    required this.onDayTap,
  });

  final List<String> days;
  final List<MacroValues> totals;
  final List<MacroGoals> goals;
  final List<Color> dotColors;
  final String selectedDay;
  final bool showRemaining;
  final ValueChanged<String> onDayTap;

  @override
  Widget build(BuildContext context) {
    final colors = _colorsFor(context);

    // Common absolute scale per macro across all 7 days so bars are visually
    // comparable. Each day's goal line then sits at its own position on this
    // shared scale instead of always at the same static fraction.
    final weekMax = <String, double>{
      for (final k in _keys)
        k: List.generate(
            7,
            (i) => max(
                  _actual(totals[i], k),
                  _goal(goals[i], k) * _scale,
                )).fold(0.0, max),
    };

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: List.generate(7, (col) {
        final day = days[col];
        final isSel = day == selectedDay;
        final dt = DateTime.parse(day);
        final isToday = day == todayISO();

        return Expanded(
          child: GestureDetector(
            onTap: () => onDayTap(day),
            behavior: HitTestBehavior.opaque,
            child: Container(
              decoration: isSel
                  ? BoxDecoration(
                      border: Border.all(
                          color: AppColorScheme.of(context)
                              .textMuted
                              .withValues(alpha: 0.6),
                          width: 1.5),
                      borderRadius: BorderRadius.circular(14),
                    )
                  : null,
              padding:
                  EdgeInsets.symmetric(horizontal: isSel ? 1 : 2, vertical: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 4 macro bar cells
                  for (int r = 0; r < _keys.length; r++) ...[
                    if (r > 0) SizedBox(height: _rowGap),
                    Center(
                      child: _BarCell(
                        actual: _actual(totals[col], _keys[r]),
                        goal: _goal(goals[col], _keys[r]),
                        weekMax: weekMax[_keys[r]]!,
                        color: colors[_keys[r]]!,
                        showRemaining: showRemaining,
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  // Day letter
                  Builder(builder: (ctx) {
                    final cs = AppColorScheme.of(ctx);
                    return Text(
                      context.dateFormat('E').format(dt).substring(0, 1),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: isToday ? FontWeight.w700 : FontWeight.w400,
                        color: isToday ? cs.textPrimary : cs.textMuted,
                      ),
                    );
                  }),
                  const SizedBox(height: 3),
                  // Mode-color dot
                  Container(
                    width: 4,
                    height: 4,
                    decoration: BoxDecoration(
                      color: dotColors[col],
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Single macro bar cell
// ─────────────────────────────────────────────────────────────────────────────

class _BarCell extends StatelessWidget {
  const _BarCell({
    required this.actual,
    required this.goal,
    required this.weekMax,
    required this.color,
    required this.showRemaining,
  });

  final double actual;
  final double goal;
  // Shared absolute scale for the whole week — makes bars visually comparable
  // across days that have different goals (e.g. train vs rest days).
  final double weekMax;
  final Color color;
  final bool showRemaining;

  @override
  Widget build(BuildContext context) {
    final trackMax = weekMax > 0 ? weekMax : 1.0;

    double fillFrac;
    if (showRemaining) {
      final remaining = (goal - actual).clamp(0.0, goal);
      fillFrac = remaining / trackMax;
    } else {
      fillFrac = (actual / trackMax).clamp(0.0, 1.0);
    }

    // Goal line is per-day: sits at each day's own goal on the shared scale.
    final goalLineFrac = goal > 0 ? (goal / trackMax).clamp(0.0, 1.0) : 0.0;

    final cs = AppColorScheme.of(context);
    return SizedBox(
      width: _barW,
      height: _barRowH,
      child: CustomPaint(
        painter: _BarPainter(
          fillFrac: fillFrac,
          goalLineFrac: goalLineFrac,
          color: color,
          trackColor: cs.card,
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Bar painter
// ─────────────────────────────────────────────────────────────────────────────

class _BarPainter extends CustomPainter {
  const _BarPainter({
    required this.fillFrac,
    required this.goalLineFrac,
    required this.color,
    required this.trackColor,
  });

  final double fillFrac;
  final double goalLineFrac;
  final Color color;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final rr = RRect.fromRectAndRadius(Offset.zero & size, _radius);

    // ── Background track ──────────────────────────────────────────────────
    canvas.drawRRect(rr, Paint()..color = trackColor);

    // ── Filled portion (grows from bottom) ────────────────────────────────
    if (fillFrac > 0) {
      final fillH = size.height * fillFrac;
      final fillTop = size.height - fillH;
      final fillRect = Rect.fromLTWH(0, fillTop, size.width, fillH);

      canvas.save();
      canvas.clipRRect(rr);
      canvas.drawRect(
        fillRect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [
              color.withValues(alpha: 1.0),
              color.withValues(alpha: 0.55),
            ],
          ).createShader(fillRect),
      );
      canvas.restore();
    }

    // ── Goal-line tick ────────────────────────────────────────────────────
    // Drawn AFTER the fill so it's always visible.
    final goalY = size.height * (1 - goalLineFrac);
    final tickPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.55)
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(3, goalY),
      Offset(size.width - 3, goalY),
      tickPaint,
    );
  }

  @override
  bool shouldRepaint(_BarPainter old) =>
      old.fillFrac != fillFrac ||
      old.goalLineFrac != goalLineFrac ||
      old.color != color ||
      old.trackColor != trackColor;
}

// ─────────────────────────────────────────────────────────────────────────────
// KPI cell — one per macro row in the right panel
// ─────────────────────────────────────────────────────────────────────────────

class _KpiCell extends StatelessWidget {
  const _KpiCell({
    required this.macroKey,
    required this.actual,
    required this.goal,
    required this.color,
    required this.showRem,
    required this.height,
  });

  final String macroKey;
  final double actual;
  final double goal;
  final Color color;
  final bool showRem;
  final double height;

  @override
  Widget build(BuildContext context) {
    final displayVal =
        showRem ? (goal - actual).clamp(0.0, double.infinity) : actual;
    final unit = _units[macroKey]!;

    return SizedBox(
      height: height,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            localizedLabel(context, _names[macroKey]!),
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: color,
              letterSpacing: 0.2,
            ),
          ),
          const SizedBox(height: 3),
          RichText(
            text: TextSpan(
              children: [
                TextSpan(
                  text: context.formatNumber(displayVal,
                      decimals: macroKey == 'kcal' ? 0 : 1),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
                TextSpan(
                  text: ' ${unit.toUpperCase()}',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                    color: color.withValues(alpha: 0.7),
                    letterSpacing: 0.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            context.l10n.goalAmount(context.number(goal), unit),
            style: TextStyle(
                fontSize: 9, color: AppColorScheme.of(context).textMuted),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Nav button (< >)
// ─────────────────────────────────────────────────────────────────────────────

class _NavBtn extends StatelessWidget {
  const _NavBtn({required this.icon, this.onPressed});
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    return IconButton(
      icon: Icon(icon, size: 18),
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(),
      onPressed: onPressed,
      color: onPressed == null ? cs.textMuted : cs.textPrimary,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Toggle button (Consumed / Remaining)
// ─────────────────────────────────────────────────────────────────────────────

class _ToggleBtn extends StatelessWidget {
  const _ToggleBtn(this.label, this.active, this.onTap);
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        decoration: BoxDecoration(
          color: active ? cs.card : Colors.transparent,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: active ? cs.textPrimary : cs.textMuted,
          ),
        ),
      ),
    );
  }
}

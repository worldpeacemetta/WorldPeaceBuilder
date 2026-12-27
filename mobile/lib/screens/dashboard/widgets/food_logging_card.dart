import '../../../l10n/localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/entry.dart';
import '../../../models/food.dart';
import '../../../providers/entries_provider.dart';
import '../../../providers/visual_style_provider.dart';
import '../../../theme.dart';
import '../../../widgets/at_table.dart';
import '../../../widgets/at_table_meal_mark.dart';

const _mealIcons = {
  'breakfast': '🌅',
  'lunch': '☀️',
  'dinner': '🌙',
  'snack': '🍎',
  'other': '🍽️',
};

/// Average macro intake per meal slot over a selectable rolling period.
class FoodLoggingCard extends ConsumerStatefulWidget {
  const FoodLoggingCard({super.key});

  @override
  ConsumerState<FoodLoggingCard> createState() => _FoodLoggingCardState();
}

class _FoodLoggingCardState extends ConsumerState<FoodLoggingCard> {
  String _period = '1W';
  String _macro = 'kcal';

  // Cache the last successfully computed averages so we can crossfade
  // instead of showing a spinner while a new period loads.
  Map<String, double>? _lastAvgs;
  double _lastMaxVal = 1;
  double _lastTotal = 0;

  static const _periods = ['1W', '1M', '3M', '1Y'];
  static const _macros = ['kcal', 'protein', 'carbs', 'fat'];
  static const _macroLabels = ['Cal', 'Pro', 'Carb', 'Fat'];

  String _startDate() {
    final days = switch (_period) {
      '1W' => 7,
      '1M' => 30,
      '3M' => 91,
      '1Y' => 365,
      _ => 30,
    };
    final start = DateTime.now().subtract(Duration(days: days));
    return '${start.year.toString().padLeft(4, '0')}'
        '-${start.month.toString().padLeft(2, '0')}'
        '-${start.day.toString().padLeft(2, '0')}';
  }

  double _macroValue(MacroValues m) => switch (_macro) {
        'protein' => m.protein,
        'carbs' => m.carbs,
        'fat' => m.fat,
        _ => m.kcal,
      };

  Color _colorFor(BuildContext context) =>
      AppColorScheme.of(context).macroColor(_macro);

  String get _unit => _macro == 'kcal' ? 'kcal' : 'g';

  int get _macroIndex => _macros.indexOf(_macro);

  /// Avg macro per meal slot — only counts days where the slot was logged.
  Map<String, double> _computeAvg(List<Entry> entries) {
    // Accumulate per-day per-meal totals
    final dayMeal = <String, Map<String, double>>{};
    for (final e in entries) {
      dayMeal.putIfAbsent(e.date, () => {});
      final m = dayMeal[e.date]!;
      m[e.meal] = (m[e.meal] ?? 0) + _macroValue(e.macros);
    }
    // Sum across days, count days logged per meal slot
    final sums = <String, double>{};
    final counts = <String, int>{};
    for (final dayMap in dayMeal.values) {
      for (final kv in dayMap.entries) {
        sums[kv.key] = (sums[kv.key] ?? 0) + kv.value;
        counts[kv.key] = (counts[kv.key] ?? 0) + 1;
      }
    }
    // Return in mealOrder, skip slots with no data
    return {
      for (final meal in mealOrder)
        if (sums.containsKey(meal)) meal: sums[meal]! / counts[meal]!,
    };
  }

  /// True average daily intake: sum each day's total, then divide by day count.
  /// Independent of per-meal averages — correctly handles days where some
  /// meal slots are skipped.
  double _computeDailyAvg(List<Entry> entries) {
    final dailyTotals = <String, double>{};
    for (final e in entries) {
      dailyTotals[e.date] = (dailyTotals[e.date] ?? 0) + _macroValue(e.macros);
    }
    if (dailyTotals.isEmpty) return 0;
    return dailyTotals.values.fold(0.0, (s, v) => s + v) / dailyTotals.length;
  }

  Widget _chip({
    required String label,
    required bool selected,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Builder(builder: (context) {
      final cs = AppColorScheme.of(context);
      return GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(left: 4),
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            color:
                selected ? color.withValues(alpha: 0.15) : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? color : cs.border),
          ),
          child: Text(label,
              style: TextStyle(
                  color: selected ? color : cs.textMuted,
                  fontSize: 10,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.normal)),
        ),
      );
    });
  }

  Widget _buildAtTable(BuildContext context, AsyncValue<List<Entry>> entries) {
    final cs = AppColorScheme.of(context);
    final accent = _colorFor(context);
    final filters = {
      'kcal': context.l10n.calories,
      'protein': context.l10n.protein,
      'carbs': context.l10n.carbs,
      'fat': context.l10n.fat,
    };
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.l10n.avgPerMeal, style: AtTable.display(context, 32)),
            const SizedBox(height: 4),
            Text(
              context.l10n.averagesForMealsYouLogged,
              style: TextStyle(color: cs.textMuted, fontSize: 12),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 5,
              runSpacing: 4,
              children: [
                for (final period in _periods)
                  _atTableChip(
                    context,
                    label: switch (period) {
                      '1W' => context.l10n.periodWeek,
                      '1M' => context.l10n.periodMonth,
                      '3M' => context.l10n.periodQuarter,
                      _ => context.l10n.periodYear
                    },
                    selected: period == _period,
                    color: cs.textPrimary,
                    onSelected: () => setState(() => _period = period),
                  ),
              ],
            ),
            Wrap(
              spacing: 5,
              runSpacing: 4,
              children: [
                for (final filter in filters.entries)
                  _atTableChip(
                    context,
                    label: filter.value,
                    selected: filter.key == _macro,
                    color: cs.macroColor(filter.key),
                    onSelected: () => setState(() => _macro = filter.key),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            entries.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              ),
              error: (_, __) => TextButton(
                onPressed: () =>
                    ref.invalidate(entriesInRangeProvider(_startDate())),
                child: Text(context.l10n.couldNotLoadMealsRetry),
              ),
              data: (items) {
                final averages = _computeAvg(items);
                if (averages.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Text(
                      context.l10n.noMealsLoggedInThisPeriod,
                      style: TextStyle(color: cs.textMuted),
                    ),
                  );
                }
                final maxAverage = averages.values.reduce(
                  (a, b) => a > b ? a : b,
                );
                return Column(
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: cs.bg,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            _formatValue(_computeDailyAvg(items)),
                            style: AtTable.display(
                              context,
                              29,
                            ).copyWith(color: accent),
                          ),
                          Text(
                            context.l10n.dailyAverage,
                            style: TextStyle(color: cs.textMuted),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 7),
                    for (final meal in averages.entries)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(
                          children: [
                            AtTableMealMark(
                              meal: meal.key,
                              size: 15,
                              surfaceSize: 31,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    localizedMealLabels(context)[meal.key] ??
                                        meal.key,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 12,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  LinearProgressIndicator(
                                    value: maxAverage > 0
                                        ? (meal.value / maxAverage).clamp(
                                            0.0,
                                            1.0,
                                          )
                                        : 0,
                                    minHeight: 4,
                                    borderRadius: BorderRadius.circular(4),
                                    backgroundColor: cs.border,
                                    color: accent,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              _formatValue(meal.value),
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                                color: accent,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  String _formatValue(double value) =>
      '${value >= 10 ? context.number(value) : context.formatNumber(value, decimals: 1, trimZeros: false)} $_unit';

  Widget _atTableChip(
    BuildContext context, {
    required String label,
    required bool selected,
    required Color color,
    required VoidCallback onSelected,
  }) {
    return ChoiceChip(
      label: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(fontSize: 11),
      ),
      selected: selected,
      showCheckmark: false,
      labelPadding: const EdgeInsets.symmetric(horizontal: 3),
      visualDensity: VisualDensity.compact,
      selectedColor: color.withValues(alpha: 0.13),
      onSelected: (_) => onSelected(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final entriesAsync = ref.watch(entriesInRangeProvider(_startDate()));
    final atTable = ref.watch(visualStyleProvider) == VisualStyle.atTable;
    if (atTable) return _buildAtTable(context, entriesAsync);

    final periodColor = cs.textPrimary;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Title + period chips
            Row(
              children: [
                Text(context.l10n.avgPerMeal,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 14)),
                const Spacer(),
                ..._periods.map((p) => _chip(
                      label: switch (p) {
                        '1W' => context.l10n.periodWeek,
                        '1M' => context.l10n.periodMonth,
                        '3M' => context.l10n.periodQuarter,
                        _ => context.l10n.periodYear
                      },
                      selected: p == _period,
                      color: periodColor,
                      onTap: () => setState(() => _period = p),
                    )),
              ],
            ),
            const SizedBox(height: 3),
            // Subtitle + macro chips
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(context.l10n.averageIntakePerMealSlot,
                      style: TextStyle(
                          fontSize: 10,
                          color: cs.textMuted,
                          fontStyle: FontStyle.italic)),
                ),
                ..._macros.asMap().entries.map((e) => _chip(
                      label: localizedLabel(context, _macroLabels[e.key]),
                      selected: e.value == _macro,
                      color: cs.macroColor(_macros[e.key]),
                      onTap: () => setState(() => _macro = e.value),
                    )),
              ],
            ),
            const SizedBox(height: 16),
            // Bars
            Builder(builder: (context) {
              final barColor = _colorFor(context);
              // On new data, update cache
              entriesAsync.whenData((entries) {
                final avgs = _computeAvg(entries);
                if (avgs.isNotEmpty) {
                  _lastAvgs = avgs;
                  _lastMaxVal = avgs.values.reduce((a, b) => a > b ? a : b);
                  _lastTotal = _computeDailyAvg(entries);
                }
              });

              final isLoading = entriesAsync.isLoading;
              final avgs = _lastAvgs;

              // Show spinner only while data is still in flight AND we have
              // nothing cached to display yet.
              if (avgs == null) {
                if (isLoading) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  );
                }
                // Data loaded but no entries in this period — empty state.
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Center(
                    child: Text(
                      context.l10n.noMealsLoggedInThisPeriod,
                      style: TextStyle(
                          fontSize: 12,
                          color: cs.textMuted,
                          fontStyle: FontStyle.italic),
                    ),
                  ),
                );
              }

              if (entriesAsync.hasError) {
                return Text(context.l10n.failedToLoad,
                    style: TextStyle(color: cs.textMuted));
              }

              final maxVal = _lastMaxVal;
              final total = _lastTotal;
              final totalStr = total >= 10
                  ? '${total.round()} $_unit'
                  : '${context.formatNumber(total, decimals: 1, trimZeros: false)} $_unit';

              // Key forces TweenAnimationBuilder to restart from 0 whenever
              // the period or macro changes.
              final animKey = '$_period/$_macro';

              return AnimatedOpacity(
                opacity: isLoading ? 0.45 : 1.0,
                duration: const Duration(milliseconds: 300),
                child: TweenAnimationBuilder<double>(
                  key: ValueKey(animKey),
                  tween: Tween(begin: 0.0, end: 1.0),
                  duration: const Duration(milliseconds: 840),
                  curve: Curves.easeOut,
                  builder: (_, progress, __) => Column(
                    children: [
                      ...avgs.entries.map((e) {
                        final share = maxVal > 0
                            ? (e.value / maxVal).clamp(0.0, 1.0) * progress
                            : 0.0;
                        final valStr = e.value >= 10
                            ? '${e.value.round()} $_unit'
                            : '${context.formatNumber(e.value, decimals: 1, trimZeros: false)} $_unit';
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Column(
                            children: [
                              Row(children: [
                                Text(_mealIcons[e.key] ?? '🍽️',
                                    style: const TextStyle(fontSize: 13)),
                                const SizedBox(width: 7),
                                Expanded(
                                  child: Text(
                                      localizedMealLabels(context)[e.key] ??
                                          e.key,
                                      style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500)),
                                ),
                                Text(valStr,
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: barColor)),
                              ]),
                              const SizedBox(height: 4),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(2),
                                child: LinearProgressIndicator(
                                  value: share,
                                  minHeight: 4,
                                  backgroundColor: cs.border,
                                  valueColor: AlwaysStoppedAnimation(barColor),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                      // Total row
                      Divider(height: 16, color: cs.border),
                      Row(children: [
                        const Text('∅',
                            style: TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w700)),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(context.l10n.dailyAvg,
                              style: const TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w700)),
                        ),
                        Text(totalStr,
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: barColor)),
                      ]),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

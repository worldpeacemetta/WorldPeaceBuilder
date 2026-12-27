import '../../l10n/localization.dart';
import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../models/entry.dart';
import '../../models/food.dart';
import '../../theme.dart';
import '../at_table.dart';
import '../at_table_meal_mark.dart';
import 'section_card.dart';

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
  'other': '·',
};

class UsageCard extends StatelessWidget {
  const UsageCard(
      {super.key,
      required this.entries,
      required this.food,
      this.atTable = false});
  final List<Entry> entries;
  final Food food;
  final bool atTable;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final addedLabel = food.createdAt != null
        ? context.dateFormat('MMM d, yyyy').format(food.createdAt!.toLocal())
        : null;

    if (atTable) {
      if (entries.isEmpty && addedLabel == null) return const SizedBox.shrink();
      return _AtTableHistory(
        key: ValueKey(food.id),
        entries: entries,
        food: food,
        addedLabel: addedLabel,
      );
    }

    if (entries.isEmpty) {
      if (addedLabel == null) return const SizedBox.shrink();
      return SectionCard(
        title: context.l10n.history,
        child: Row(
          children: [
            _StatPill(label: context.l10n.added, value: addedLabel),
            const Expanded(child: SizedBox()),
            const Expanded(child: SizedBox()),
          ],
        ),
      );
    }

    final count = entries.length;
    final avgQty = entries.fold<double>(0.0, (s, e) => s + e.qty) / count;

    final mealCounts = <String, int>{};
    for (final e in entries) {
      mealCounts[e.meal] = (mealCounts[e.meal] ?? 0) + 1;
    }
    final favMeal =
        mealCounts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
    final favColor = _mealColors[favMeal] ?? _mealColors['other']!;
    final favEmoji = _mealEmojis[favMeal] ?? '·';

    final allMealCounts = {
      for (final m in ['breakfast', 'lunch', 'dinner', 'snack', 'other'])
        m: mealCounts[m] ?? 0
    };

    final isPer100g = food.unit == 'per100g';
    final avgLabel = isPer100g
        ? '${avgQty.round()} g'
        : context.formatNumber(avgQty, decimals: 1, trimZeros: false);

    return SectionCard(
      title: context.l10n.history,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _StatPill(label: context.l10n.logged, value: '${count}×'),
              const SizedBox(width: 8),
              _StatPill(label: context.l10n.avgQty, value: avgLabel),
              const SizedBox(width: 8),
              _StatPill(
                label: context.l10n.favMeal,
                value:
                    '$favEmoji ${(localizedMealLabels(context)[favMeal] ?? favMeal)}',
                valueColor: favColor,
              ),
            ],
          ),
          if (addedLabel != null) ...[
            const SizedBox(height: 8),
            Text(
              context.l10n.addedValue((addedLabel).toString()),
              style: TextStyle(fontSize: 11, color: cs.textMuted),
            ),
          ],
          const SizedBox(height: 18),
          _ScatterPlot(entries: entries, isPer100g: isPer100g),
          const SizedBox(height: 18),
          _MealDistribution(mealCounts: allMealCounts, total: count),
        ],
      ),
    );
  }
}

class _AtTableHistory extends StatefulWidget {
  const _AtTableHistory({
    super.key,
    required this.entries,
    required this.food,
    required this.addedLabel,
  });

  final List<Entry> entries;
  final Food food;
  final String? addedLabel;

  @override
  State<_AtTableHistory> createState() => _AtTableHistoryState();
}

class _AtTableHistoryState extends State<_AtTableHistory> {
  static const _pageSize = 4;
  int _visibleCount = _pageSize;

  String _quantity(double value) {
    final amount = context.formatNumber(value, decimals: 2);
    if (widget.food.unit == 'per100g') return '$amount g';
    return context.l10n.portionCount(value, amount);
  }

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final entries = [...widget.entries]
      ..sort((a, b) => b.date.compareTo(a.date));
    final addedLabel = widget.addedLabel;
    final count = entries.length;
    final counts = <String, int>{};
    var quantityTotal = 0.0;
    for (final entry in entries) {
      final meal = localizedMealLabels(context).containsKey(entry.meal)
          ? entry.meal
          : 'other';
      counts.update(meal, (value) => value + 1, ifAbsent: () => 1);
      quantityTotal += entry.qty;
    }
    final meals = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return SectionCard(
      title: context.l10n.history,
      atTable: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (addedLabel != null) ...[
            Text(
              context.l10n.addedValue((addedLabel).toString()),
              style: TextStyle(fontSize: 12, color: cs.textMuted),
            ),
            const SizedBox(height: 10),
          ],
          if (count == 0)
            Text(
              context.l10n.noPortionsLoggedYet,
              style: TextStyle(color: cs.textMuted),
            )
          else ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: cs.bg,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Wrap(
                spacing: 24,
                runSpacing: 12,
                children: [
                  _HistoryStat(
                      value: '$count', label: context.l10n.timesLogged),
                  _HistoryStat(
                    value: _quantity(quantityTotal / count),
                    label: context.l10n.averagePortion,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Text(context.l10n.loggedPortions,
                style: AtTable.display(context, 25)),
            const SizedBox(height: 4),
            for (final entry in entries.take(_visibleCount))
              _HistoryLogRow(entry: entry, quantity: _quantity(entry.qty)),
            if (count > _visibleCount)
              TextButton.icon(
                onPressed: () => setState(() => _visibleCount += _pageSize),
                icon: const Icon(Icons.expand_more, size: 18),
                label: Text(context.l10n
                    .showMoreValue((count - _visibleCount).toString())),
              )
            else if (_visibleCount > _pageSize && count > _pageSize)
              TextButton.icon(
                onPressed: () => setState(() => _visibleCount = _pageSize),
                icon: const Icon(Icons.expand_less, size: 18),
                label: Text(context.l10n.showFewer),
              ),
            const SizedBox(height: 14),
            Text(context.l10n.whenYouLogIt,
                style: AtTable.display(context, 25)),
            const SizedBox(height: 7),
            for (final meal in meals)
              _HistoryMealRow(
                meal: meal.key,
                fraction: meal.value / count,
                isFavorite: meal.key == meals.first.key,
              ),
          ],
        ],
      ),
    );
  }
}

class _HistoryStat extends StatelessWidget {
  const _HistoryStat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: AtTable.display(context, 31).copyWith(color: cs.kcalColor),
        ),
        const SizedBox(height: 4),
        Text(label, style: TextStyle(color: cs.textMuted, fontSize: 11)),
      ],
    );
  }
}

class _HistoryLogRow extends StatelessWidget {
  const _HistoryLogRow({required this.entry, required this.quantity});

  final Entry entry;
  final String quantity;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final date = DateTime.tryParse(entry.date);
    final dateLabel = date == null
        ? entry.date
        : context.dateFormat('MMM d, yyyy').format(date);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: cs.border)),
      ),
      child: Row(
        children: [
          AtTableMealMark(meal: entry.meal, size: 16, surfaceSize: 32),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  localizedMealLabels(context)[entry.meal] ??
                      context.l10n.other,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  dateLabel,
                  style: TextStyle(fontSize: 11, color: cs.textMuted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            quantity,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: cs.kcalColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryMealRow extends StatelessWidget {
  const _HistoryMealRow({
    required this.meal,
    required this.fraction,
    required this.isFavorite,
  });

  final String meal;
  final double fraction;
  final bool isFavorite;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final accent = isFavorite ? cs.kcalColor : cs.proteinColor;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          AtTableMealMark(meal: meal, size: 14),
          const SizedBox(width: 7),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(localizedMealLabels(context)[meal]!,
                    style: const TextStyle(fontSize: 12)),
                const SizedBox(height: 4),
                LinearProgressIndicator(
                  value: fraction,
                  minHeight: 4,
                  borderRadius: BorderRadius.circular(4),
                  backgroundColor: cs.border,
                  color: accent,
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 40,
            child: Text(
              '${(fraction * 100).round()}%',
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: accent,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({
    required this.label,
    required this.value,
    this.valueColor,
  });
  final String label, value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: cs.bg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: cs.border),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: valueColor ?? cs.textPrimary,
              ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(fontSize: 10, color: cs.textMuted),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _ScatterPlot extends StatelessWidget {
  const _ScatterPlot({required this.entries, required this.isPer100g});
  final List<Entry> entries;
  final bool isPer100g;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);

    final spots = entries.map((e) {
      final dt = DateTime.parse(e.date);
      final x = dt.millisecondsSinceEpoch / 86400000.0;
      final color = _mealColors[e.meal] ?? _mealColors['other']!;
      return ScatterSpot(
        x,
        e.qty,
        dotPainter: FlDotCirclePainter(radius: 5, color: color, strokeWidth: 0),
      );
    }).toList();

    final xs = spots.map((s) => s.x).toList();
    final ys = entries.map((e) => e.qty).toList();
    final minX = xs.reduce(min);
    final maxX = xs.reduce(max);
    final maxY = ys.reduce(max);

    final xRange = max(maxX - minX, 14.0);
    final xPad = xRange * 0.08;
    final interval = xRange > 365
        ? 90.0
        : xRange > 90
            ? 30.0
            : xRange > 30
                ? 14.0
                : 7.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        SizedBox(
          height: 160,
          child: ScatterChart(
            ScatterChartData(
              scatterSpots: spots,
              minX: minX - xPad,
              maxX: maxX + xPad,
              minY: 0,
              maxY: maxY * 1.35,
              scatterTouchData: ScatterTouchData(enabled: false),
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                getDrawingHorizontalLine: (_) =>
                    FlLine(color: cs.border, strokeWidth: 0.5),
              ),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                leftTitles:
                    const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles:
                    const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                topTitles:
                    const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 24,
                    interval: interval,
                    getTitlesWidget: (value, meta) {
                      final dt = DateTime.fromMillisecondsSinceEpoch(
                          (value * 86400000).round());
                      return Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          context.dateFormat('MMM d').format(dt),
                          style: TextStyle(fontSize: 9, color: cs.textMuted),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          isPer100g ? context.l10n.yAxisGrams : context.l10n.yAxisServings,
          style: TextStyle(fontSize: 9, color: cs.textMuted),
        ),
      ],
    );
  }
}

class _MealDistribution extends StatelessWidget {
  const _MealDistribution({required this.mealCounts, required this.total});
  final Map<String, int> mealCounts;
  final int total;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final active = mealCounts.entries.where((e) => e.value > 0).toList();
    if (active.isEmpty) return const SizedBox.shrink();

    final sections = active
        .map((e) => PieChartSectionData(
              value: e.value.toDouble(),
              color: _mealColors[e.key] ?? _mealColors['other']!,
              radius: 30,
              showTitle: false,
            ))
        .toList();

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 80,
          height: 80,
          child: PieChart(
            PieChartData(
              sectionsSpace: 2,
              centerSpaceRadius: 22,
              sections: sections,
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Wrap(
            spacing: 12,
            runSpacing: 8,
            children: active.map((e) {
              final pct = (e.value / total * 100).round();
              final color = _mealColors[e.key] ?? _mealColors['other']!;
              final emoji = _mealEmojis[e.key] ?? '·';
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration:
                        BoxDecoration(color: color, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '$emoji ${(localizedMealLabels(context)[e.key] ?? e.key)}  $pct%',
                    style: TextStyle(fontSize: 11, color: cs.textMuted),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}

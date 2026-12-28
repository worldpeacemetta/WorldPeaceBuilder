import '../l10n/localization.dart';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/food.dart';
import '../providers/date_provider.dart';
import '../providers/settings_provider.dart';
import '../theme.dart';
import 'at_table.dart';

class ActivityRingsPanel extends ConsumerStatefulWidget {
  const ActivityRingsPanel({
    super.key,
    required this.totals,
    required this.goals,
    this.atTable = false,
    this.embeddedInEnergy = false,
  });
  final MacroValues totals;
  final MacroGoals goals;
  final bool atTable;
  final bool embeddedInEnergy;

  @override
  ConsumerState<ActivityRingsPanel> createState() => _ActivityRingsPanelState();
}

class _ActivityRingsPanelState extends ConsumerState<ActivityRingsPanel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  int _lastActivation = 0;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 840));
    _ctrl.forward();
  }

  @override
  void didUpdateWidget(ActivityRingsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Re-run the animation when real data arrives (replaces the initial zero state).
    final hadNoData = oldWidget.totals.kcal == 0 &&
        oldWidget.totals.protein == 0 &&
        oldWidget.totals.carbs == 0 &&
        oldWidget.totals.fat == 0;
    final hasData = widget.totals.kcal > 0 ||
        widget.totals.protein > 0 ||
        widget.totals.carbs > 0 ||
        widget.totals.fat > 0;
    if (hadNoData && hasData) {
      _ctrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Replay animation each time the Dashboard tab is tapped.
    final activation = ref.watch(dashboardActivationProvider);
    if (activation != _lastActivation) {
      _lastActivation = activation;
      // Schedule after build to avoid calling forward() mid-frame.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _ctrl.forward(from: 0);
      });
    }

    final cs = AppColorScheme.of(context);
    final items = [
      _RingItem(context.l10n.calories, widget.totals.kcal, widget.goals.kcal,
          cs.kcalColor, 'kcal'),
      _RingItem(context.l10n.protein, widget.totals.protein,
          widget.goals.protein, cs.proteinColor, 'g'),
      _RingItem(context.l10n.carbs, widget.totals.carbs, widget.goals.carbs,
          cs.carbsColor, 'g'),
      _RingItem(context.l10n.fat, widget.totals.fat, widget.goals.fat,
          cs.fatColor, 'g'),
    ];

    final targets = items
        .map((it) => it.goal > 0 ? (it.actual / it.goal).clamp(0.0, 1.0) : 0.0)
        .toList();

    Widget chart() => AnimatedBuilder(
          animation: _ctrl,
          builder: (_, __) {
            final t = MediaQuery.disableAnimationsOf(context)
                ? 1.0
                : Curves.easeOut.transform(_ctrl.value);
            return CustomPaint(
              painter: _ActivityRingsPainter(
                progresses: targets.map((target) => target * t).toList(),
                colors: items.map((item) => item.color).toList(),
                strokeWidth: widget.atTable ? 8 : 11,
                gap: widget.atTable ? 4 : 3,
              ),
            );
          },
        );

    if (widget.atTable) {
      final calories = items.first;
      final dark = Theme.of(context).brightness == Brightness.dark;
      final rim = Color.lerp(cs.card, cs.border, dark ? 0.54 : 0.58)!;
      return Padding(
        padding: widget.embeddedInEnergy
            ? EdgeInsets.zero
            : const EdgeInsets.fromLTRB(14, 0, 14, 6),
        child: Column(
          children: [
            ExcludeSemantics(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 196),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [cs.card, cs.card, rim],
                        stops: const [0, 0.55, 1],
                      ),
                      border: Border.all(color: cs.border),
                      boxShadow: [
                        BoxShadow(
                          color: cs.textPrimary.withValues(alpha: 0.09),
                          blurRadius: 12,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      alignment: Alignment.center,
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(10),
                          child: chart(),
                        ),
                        FractionallySizedBox(
                          widthFactor: 0.43,
                          heightFactor: 0.43,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  calories.percent,
                                  style: AtTable.display(context, 34)
                                      .copyWith(color: calories.color),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  calories.label,
                                  style: TextStyle(
                                    color: cs.textMuted,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 13),
            for (final (index, item) in items.indexed)
              if (index != 0 || !widget.embeddedInEnergy)
                _atTableLegend(context, item, isProtein: index == 1),
          ],
        ),
      );
    }

    return Container(
      color: cs.card,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          SizedBox.square(dimension: 150, child: chart()),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: items.asMap().entries.map((e) {
                final it = e.value;
                final isProtein = e.key == 1;
                final over =
                    !isProtein && it.goal > 0 && it.actual > it.goal * 1.05;
                final c = over ? AppColors.danger : it.color;
                final pct = it.goal > 0
                    ? '${(it.actual / it.goal * 100).round()}%'
                    : '—';
                return Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: Row(
                    children: [
                      Container(
                          width: 8,
                          height: 8,
                          decoration:
                              BoxDecoration(color: c, shape: BoxShape.circle)),
                      const SizedBox(width: 6),
                      Text(it.label,
                          style: TextStyle(fontSize: 10, color: cs.textMuted)),
                      const Spacer(),
                      Text(
                          '${it.actual.round()} / ${it.goal.round()} ${it.unit}',
                          style: TextStyle(fontSize: 10, color: cs.textMuted)),
                      const SizedBox(width: 6),
                      SizedBox(
                        width: 30,
                        child: Text(pct,
                            textAlign: TextAlign.right,
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: c)),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _atTableLegend(
    BuildContext context,
    _RingItem item, {
    required bool isProtein,
  }) {
    final cs = AppColorScheme.of(context);
    final over = !isProtein && item.goal > 0 && item.actual > item.goal * 1.05;
    final color = over ? Theme.of(context).colorScheme.error : item.color;
    final label = Text(
      item.label,
      style: TextStyle(
        color: cs.textPrimary,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
    );
    final amounts = item.goal > 0
        ? '${context.number(item.actual)} / ${context.number(item.goal)} ${item.unit}'
        : '${context.number(item.actual)} ${item.unit}';
    return DecoratedBox(
      decoration:
          BoxDecoration(border: Border(top: BorderSide(color: cs.border))),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              child: const SizedBox.square(dimension: 8),
            ),
            const SizedBox(width: 6),
            Expanded(child: label),
            const SizedBox(width: 4),
            Flexible(
              flex: 2,
              child: Text(
                amounts,
                textAlign: TextAlign.right,
                style: TextStyle(color: cs.textMuted, fontSize: 12),
              ),
            ),
            const SizedBox(width: 9),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 35),
              child: Text(
                item.percent,
                textAlign: TextAlign.right,
                style: TextStyle(
                  color: color,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RingItem {
  final String label, unit;
  final double actual, goal;
  final Color color;
  _RingItem(this.label, this.actual, this.goal, this.color, this.unit);

  String get percent => goal > 0 ? '${(actual / goal * 100).round()}%' : '—';
}

class _ActivityRingsPainter extends CustomPainter {
  const _ActivityRingsPainter({
    required this.progresses,
    required this.colors,
    required this.strokeWidth,
    required this.gap,
  });
  final List<double> progresses;
  final List<Color> colors;

  final double strokeWidth;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final scale = min(1.0, size.shortestSide / 150);
    final stroke = strokeWidth * scale;
    final maxRadius = size.shortestSide / 2 - stroke / 2 - 1;

    for (int i = 0; i < progresses.length; i++) {
      final radius = maxRadius - i * (stroke + gap * scale);
      final rect = Rect.fromCircle(center: center, radius: radius);

      canvas.drawArc(
          rect,
          -pi / 2,
          2 * pi,
          false,
          Paint()
            ..color = colors[i].withValues(alpha: 0.15)
            ..style = PaintingStyle.stroke
            ..strokeWidth = stroke
            ..strokeCap = StrokeCap.round);

      final p = progresses[i].clamp(0.0, 1.0);
      if (p > 0) {
        canvas.drawArc(
            rect,
            -pi / 2,
            2 * pi * p,
            false,
            Paint()
              ..color = colors[i]
              ..style = PaintingStyle.stroke
              ..strokeWidth = stroke
              ..strokeCap = StrokeCap.round);
      }
    }
  }

  @override
  bool shouldRepaint(_ActivityRingsPainter old) =>
      old.progresses != progresses ||
      old.colors != colors ||
      old.strokeWidth != strokeWidth ||
      old.gap != gap;
}

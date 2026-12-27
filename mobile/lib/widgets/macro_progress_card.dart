import '../l10n/localization.dart';
import 'dart:math';

import 'package:flutter/material.dart';

import '../models/food.dart';
import '../providers/settings_provider.dart';
import '../theme.dart';
import 'at_table.dart';

class MacroProgressCard extends StatefulWidget {
  const MacroProgressCard({
    super.key,
    required this.totals,
    required this.goals,
    this.atTable = false,
    this.dateLabel,
  });
  final bool atTable;
  final String? dateLabel;
  final MacroValues totals;
  final MacroGoals goals;

  @override
  State<MacroProgressCard> createState() => _MacroProgressCardState();
}

class _MacroProgressCardState extends State<MacroProgressCard>
    with SingleTickerProviderStateMixin {
  int _featured = 0;
  int _prev = 0;
  double _prevPct = 0;

  late final AnimationController _ctrl;

  static const _labels = ['Calories', 'Protein', 'Carbs', 'Fat'];
  static const _units = ['kcal', 'g', 'g', 'g'];
  List<Color> _colorsFor(BuildContext context) => [
        for (final key in ['kcal', 'protein', 'carbs', 'fat'])
          AppColorScheme.of(context).macroColor(key),
      ];

  double _actual(int i) {
    final t = widget.totals;
    return switch (i) {
      1 => t.protein,
      2 => t.carbs,
      3 => t.fat,
      _ => t.kcal,
    };
  }

  double _goal(int i) {
    final g = widget.goals;
    return switch (i) {
      1 => g.protein,
      2 => g.carbs,
      3 => g.fat,
      _ => g.kcal,
    };
  }

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 840),
    );
    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _selectFeatured(int index) {
    if (index == _featured) return;
    _prev = _featured;
    _prevPct = _goal(_featured) > 0
        ? (_actual(_featured) / _goal(_featured)).clamp(0.0, 1.0)
        : 0.0;
    setState(() => _featured = index);
    _ctrl.forward(from: 0);
  }

  Widget _animatedRing({
    required double size,
    required double progress,
    required List<Color> colors,
    required Color track,
    bool isOver = false,
    double strokeWidth = 14,
  }) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        final t = MediaQuery.disableAnimationsOf(context) ? 1.0 : _ctrl.value;
        final leaving = t < 0.5;
        return CustomPaint(
          size: Size.square(size),
          painter: _DonutPainter(
            progress: leaving
                ? _prevPct * (1 - t / 0.5)
                : progress * ((t - 0.5) / 0.5),
            color: colors[leaving ? _prev : _featured],
            isOver: t >= 1.0 && isOver,
            borderColor: track,
            strokeWidth: strokeWidth,
          ),
        );
      },
    );
  }

  Widget _buildAtTable(BuildContext context, List<Color> colors) {
    final cs = AppColorScheme.of(context);
    final actual = _actual(_featured);
    final goal = _goal(_featured);
    final unit = _units[_featured];
    final accent = colors[_featured];
    final ratio = goal > 0 ? actual / goal : 0.0;
    final remaining = goal - actual;
    final balance = context.number(remaining.abs());
    final status = remaining == 0
        ? context.l10n.goalReached
        : context.l10n.valueValueValue(
            (balance).toString(),
            (unit).toString(),
            (remaining < 0 ? context.l10n.overGoal : context.l10n.left)
                .toString());

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 14),
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      child: ListView(
        primary: false,
        padding: const EdgeInsets.fromLTRB(14, 11, 14, 8),
        children: [
          Text(context.l10n.macroBreakdown,
              style: AtTable.display(context, 32)),
          if (widget.dateLabel case final dateLabel?) ...[
            const SizedBox(height: 3),
            Text(
              dateLabel,
              style: TextStyle(color: cs.textMuted, fontSize: 11),
            ),
          ],
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: cs.bg,
              borderRadius: BorderRadius.circular(15),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final ringSize = constraints.maxWidth < 230 ? 90.0 : 104.0;
                return Row(
                  children: [
                    SizedBox.square(
                      dimension: ringSize,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          _animatedRing(
                            size: ringSize,
                            progress: ratio.clamp(0.0, 1.0),
                            colors: colors,
                            track: cs.border,
                            strokeWidth: 9,
                          ),
                          Padding(
                            padding: const EdgeInsets.all(14),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    goal > 0
                                        ? '${(ratio * 100).round()}%'
                                        : '—',
                                    style: AtTable.display(
                                      context,
                                      34,
                                    ).copyWith(color: accent),
                                  ),
                                  if (goal > 0)
                                    Text(
                                      context.l10n.ofGoal,
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: cs.textMuted,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            localizedLabel(context, _labels[_featured]),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text.rich(
                            TextSpan(
                              text: context.number(actual),
                              children: [
                                TextSpan(
                                  text: ' $unit',
                                  style: const TextStyle(fontSize: 19),
                                ),
                              ],
                            ),
                            style: AtTable.display(
                              context,
                              36,
                            ).copyWith(color: accent),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            goal > 0
                                ? context.l10n.goalValueValue(
                                    (context.number(goal)).toString(),
                                    (unit).toString())
                                : context.l10n.noGoalSet,
                            style: TextStyle(color: cs.textMuted, fontSize: 11),
                          ),
                          if (goal > 0) ...[
                            const SizedBox(height: 5),
                            Text(
                              status,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: accent,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 5),
          for (var index = 0; index < _labels.length; index++)
            _AtTableMacroRow(
              label: localizedLabel(context, _labels[index]),
              actual: _actual(index),
              goal: _goal(index),
              unit: _units[index],
              initial: (context.l10n.localeName.startsWith('fr')
                  ? const ['E', 'P', 'G', 'L']
                  : const ['E', 'P', 'C', 'F'])[index],
              color: colors[index],
              selected: index == _featured,
              onTap: () => _selectFeatured(index),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currRaw =
        _goal(_featured) > 0 ? _actual(_featured) / _goal(_featured) : 0.0;
    final currPct = currRaw.clamp(0.0, 1.0);
    final isOver = _featured != 1 &&
        _goal(_featured) > 0 &&
        _actual(_featured) > _goal(_featured) * 1.05;
    final pillIndices = [0, 1, 2, 3].where((i) => i != _featured).toList();

    final cs = AppColorScheme.of(context);
    final colors = _colorsFor(context);
    if (widget.atTable) return _buildAtTable(context, colors);

    return Container(
      color: cs.card,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.l10n.macroBreakdown,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
          ),
          const SizedBox(height: 3),
          Text(
            context.l10n.tapAPillToSwitchTheActiveMacro,
            style: TextStyle(
              fontSize: 10,
              color: cs.textMuted,
              fontStyle: FontStyle.italic,
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: SizedBox(
              width: 148,
              height: 148,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  _animatedRing(
                    size: 148,
                    progress: currPct,
                    colors: colors,
                    track: cs.border,
                    isOver: isOver,
                  ),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 260),
                    transitionBuilder: (child, anim) => FadeTransition(
                      opacity: anim,
                      child: ScaleTransition(
                        scale: Tween<double>(begin: 0.75, end: 1.0).animate(
                          CurvedAnimation(parent: anim, curve: Curves.easeOut),
                        ),
                        child: child,
                      ),
                    ),
                    child: _DonutCenter(
                      key: ValueKey(_featured),
                      actual: _actual(_featured),
                      goal: _goal(_featured),
                      pct: currRaw,
                      label: localizedLabel(context, _labels[_featured]),
                      unit: _units[_featured],
                      color: colors[_featured],
                      isOver: isOver,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              for (int k = 0; k < pillIndices.length; k++) ...[
                if (k > 0) const SizedBox(width: 8),
                Expanded(
                  child: _TappablePill(
                    label: localizedLabel(context, _labels[pillIndices[k]]),
                    actual: _actual(pillIndices[k]),
                    goal: _goal(pillIndices[k]),
                    unit: _units[pillIndices[k]],
                    color: colors[pillIndices[k]],
                    onTap: () => _selectFeatured(pillIndices[k]),
                    isProtein: pillIndices[k] == 1,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _AtTableMacroRow extends StatelessWidget {
  const _AtTableMacroRow({
    required this.label,
    required this.initial,
    required this.actual,
    required this.goal,
    required this.unit,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label, initial, unit;
  final double actual, goal;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final radius = BorderRadius.circular(11);
    final actualLabel = context.number(actual);
    final goalLabel = goal > 0 ? context.number(goal) : '—';
    return Semantics(
      button: true,
      selected: selected,
      label:
          '$label, $actualLabel $unit${goal > 0 ? ' ${context.l10n.localeName.startsWith('fr') ? 'sur' : 'of'} $goalLabel $unit' : ''}',
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: ExcludeSemantics(
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
            decoration: BoxDecoration(
              color: selected ? color.withValues(alpha: 0.08) : null,
              borderRadius: radius,
              border: Border.all(
                color: selected
                    ? color.withValues(alpha: 0.20)
                    : Colors.transparent,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 23,
                  height: 23,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(7),
                    color: color.withValues(alpha: 0.13),
                  ),
                  child: Text(
                    initial,
                    style: TextStyle(
                      color: color,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  flex: 3,
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ),
                Flexible(
                  flex: 2,
                  child: LinearProgressIndicator(
                    value: goal > 0 ? (actual / goal).clamp(0.0, 1.0) : 0,
                    minHeight: 4,
                    borderRadius: BorderRadius.circular(4),
                    backgroundColor: cs.border,
                    color: color,
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  flex: 4,
                  child: Text.rich(
                    TextSpan(
                      text: actualLabel,
                      style: TextStyle(
                        color: cs.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                      children: [
                        TextSpan(
                          text: ' / $goalLabel',
                          style: TextStyle(
                            color: cs.textMuted,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontSize: 11),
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

class _DonutCenter extends StatelessWidget {
  const _DonutCenter({
    super.key,
    required this.actual,
    required this.goal,
    required this.pct,
    required this.label,
    required this.unit,
    required this.color,
    required this.isOver,
  });
  final double actual, goal, pct;
  final String label, unit;
  final Color color;
  final bool isOver;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final c = isOver ? AppColors.danger : color;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          actual.round().toString(),
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            color: isOver ? AppColors.danger : cs.textPrimary,
          ),
        ),
        Text(
          '/ ${goal.round()} $unit',
          style: TextStyle(fontSize: 11, color: cs.textMuted),
        ),
        const SizedBox(height: 2),
        Text(
          '${(pct * 100).round()}%',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c),
        ),
        const SizedBox(height: 1),
        Text(
          label,
          style: TextStyle(
            fontSize: 9,
            color: c.withValues(alpha: 0.8),
            letterSpacing: 0.3,
          ),
        ),
      ],
    );
  }
}

class _TappablePill extends StatelessWidget {
  const _TappablePill({
    required this.label,
    required this.actual,
    required this.goal,
    required this.unit,
    required this.color,
    required this.onTap,
    this.isProtein = false,
  });
  final String label, unit;
  final double actual, goal;
  final Color color;
  final VoidCallback onTap;
  final bool isProtein;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final over = !isProtein && goal > 0 && actual > goal * 1.05;
    final c = over ? AppColors.danger : color;
    final pct = goal > 0 ? (actual / goal).clamp(0.0, 1.0) : 0.0;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: c.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: c.withValues(alpha: 0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 10,
                      color: c,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Icon(
                  Icons.keyboard_arrow_up_rounded,
                  size: 12,
                  color: c.withValues(alpha: 0.5),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${actual.round()}$unit',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: c,
              ),
            ),
            Text(
              '/ ${goal.round()}$unit',
              style: TextStyle(fontSize: 10, color: cs.textMuted),
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: pct,
                backgroundColor: cs.border,
                valueColor: AlwaysStoppedAnimation(c),
                minHeight: 3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  const _DonutPainter({
    required this.progress,
    required this.color,
    required this.isOver,
    required this.borderColor,
    this.strokeWidth = 14,
  });
  final double progress;
  final Color color;
  final bool isOver;
  final Color borderColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - strokeWidth;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -pi / 2,
      2 * pi,
      false,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round,
    );

    if (progress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -pi / 2,
        2 * pi * progress,
        false,
        Paint()
          ..color = isOver ? AppColors.danger : color
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) =>
      old.progress != progress ||
      old.color != color ||
      old.isOver != isOver ||
      old.borderColor != borderColor;
}

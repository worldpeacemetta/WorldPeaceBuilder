import '../l10n/localization.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/utils.dart';
import '../models/food.dart';
import '../providers/settings_provider.dart';
import '../theme.dart';

class AtTable {
  AtTable._();

  static ThemeData theme(ThemeData base) {
    final dark = base.brightness == Brightness.dark;
    final accent = dark ? const Color(0xFFF39579) : const Color(0xFFA93625);
    final ink = dark ? const Color(0xFFF5E7D7) : const Color(0xFF30271F);
    final muted = dark ? const Color(0xFFD0B6A1) : const Color(0xFF69594C);
    final background = dark ? const Color(0xFF221A17) : const Color(0xFFF7EFE2);
    final paper = dark ? const Color(0xFF302521) : const Color(0xFFFFF8EE);
    final border = dark ? const Color(0xFF594337) : const Color(0xFFE6D7C3);
    final onAccent = dark ? const Color(0xFF35170F) : Colors.white;
    final colors = base.colorScheme.copyWith(
      primary: accent,
      onPrimary: onAccent,
      surface: paper,
      onSurface: ink,
      onSurfaceVariant: muted,
      outline: border,
      outlineVariant: border,
    );

    return base.copyWith(
      scaffoldBackgroundColor: background,
      colorScheme: colors,
      textTheme: base.textTheme.apply(bodyColor: ink, displayColor: ink),
      extensions: [
        AppColorScheme(
          bg: background,
          card: paper,
          border: border,
          textPrimary: ink,
          textMuted: muted,
          kcalColor: accent,
          smartInsightColor: accent,
          proteinColor:
              dark ? const Color(0xFFB2CC97) : const Color(0xFF536846),
          carbsColor: dark ? const Color(0xFFF0A9BF) : const Color(0xFF863D54),
          fatColor: dark ? const Color(0xFFE3AE69) : const Color(0xFF99571F),
        ),
      ],
      appBarTheme: base.appBarTheme.copyWith(
        backgroundColor: background,
        foregroundColor: ink,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
      ),
      cardTheme: base.cardTheme.copyWith(
        color: paper,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: border),
        ),
      ),
      dividerTheme: base.dividerTheme.copyWith(color: border),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: paper,
        selectedColor: Color.alphaBlend(accent.withValues(alpha: 0.13), paper),
        labelStyle: TextStyle(color: ink, fontSize: 13),
        checkmarkColor: accent,
        side: BorderSide(color: border),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: accent),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? Color.alphaBlend(accent.withValues(alpha: 0.13), paper)
                : paper,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected) ? accent : ink,
          ),
          side: WidgetStatePropertyAll(BorderSide(color: border)),
        ),
      ),
      inputDecorationTheme: base.inputDecorationTheme.copyWith(
        fillColor: paper,
        hintStyle: TextStyle(color: muted),
        labelStyle: TextStyle(color: muted),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide(color: accent),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: onAccent,
          minimumSize: const Size.fromHeight(48),
        ),
      ),
    );
  }

  static TextStyle display(BuildContext context, double size) => TextStyle(
        fontFamily: 'Instrument Serif',
        fontSize: size,
        height: 0.96,
        letterSpacing: -0.02 * size,
        color: AppColorScheme.of(context).textPrimary,
      );

  static String number(num value) =>
      NumberFormat.decimalPattern().format(value.round());
}

class AtTableSheetTitle extends StatelessWidget {
  const AtTableSheetTitle({
    super.key,
    required this.title,
    required this.closeLabel,
    required this.onClose,
  });

  final String title;
  final String closeLabel;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final colors = AppColorScheme.of(context);
    return Row(
      children: [
        Expanded(child: Text(title, style: AtTable.display(context, 44))),
        const SizedBox(width: 8),
        IconButton(
          tooltip: closeLabel,
          onPressed: onClose,
          style: IconButton.styleFrom(backgroundColor: colors.bg),
          icon: const Icon(Icons.close, size: 19),
        ),
      ],
    );
  }
}

class AtTableEnergy extends StatelessWidget {
  const AtTableEnergy({
    super.key,
    required this.totals,
    required this.goals,
    this.displaySelector,
    this.progressDisplay,
  });

  final MacroValues totals;
  final MacroGoals goals;
  final Widget? displaySelector;
  final Widget? progressDisplay;

  @override
  Widget build(BuildContext context) {
    final colors = AppColorScheme.of(context);
    final remaining = goals.kcal.round() - totals.kcal.round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            children: [
              Text(
                context.l10n.dailyEnergy,
                style: TextStyle(
                  color: colors.textMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (displaySelector case final selector?) selector,
            ],
          ),
        ),
        const SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.number(totals.kcal),
                    style: AtTable.display(context, 56),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    goals.kcal > 0
                        ? context.l10n.ofValueKcal(
                            (context.number(goals.kcal)).toString())
                        : context.l10n.kcalLogged,
                    style: TextStyle(color: colors.textMuted),
                  ),
                ],
              ),
            ),
            if (goals.kcal > 0)
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.only(left: 8, bottom: 3),
                  child: Text(
                    remaining == 0
                        ? context.l10n.energyGoalReached
                        : context.l10n.valueKcalValue(
                            (context.number(remaining.abs())).toString(),
                            (remaining < 0
                                    ? context.l10n.aboveGoal
                                    : context.l10n.remaining2)
                                .toString()),
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      color: colors.kcalColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 11),
        if (progressDisplay case final display?)
          display
        else ...[
          _MacroLine(context.l10n.protein, totals.protein, goals.protein,
              colors.proteinColor),
          _MacroLine(
              context.l10n.carbs, totals.carbs, goals.carbs, colors.carbsColor),
          _MacroLine(context.l10n.fat, totals.fat, goals.fat, colors.fatColor),
        ],
      ],
    );
  }
}

class _MacroLine extends StatelessWidget {
  const _MacroLine(this.label, this.actual, this.goal, this.color);
  final String label;
  final double actual;
  final double goal;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final colors = AppColorScheme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(label, style: TextStyle(color: colors.textPrimary)),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 5,
            child: ExcludeSemantics(
              child: LinearProgressIndicator(
                value: safeProgress(actual, goal),
                minHeight: 5,
                borderRadius: BorderRadius.circular(8),
                backgroundColor: colors.border,
                color: color,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 5,
            child: Text(
              goal > 0
                  ? '${context.number(actual)} / ${context.number(goal)} g'
                  : '${context.number(actual)} g',
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

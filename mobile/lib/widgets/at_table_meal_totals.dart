import '../l10n/localization.dart';
import 'package:flutter/material.dart';

import '../models/food.dart';
import '../theme.dart';

class AtTableMealTotals extends StatelessWidget {
  const AtTableMealTotals({super.key, required this.macros});

  final MacroValues macros;

  @override
  Widget build(BuildContext context) {
    final colors = AppColorScheme.of(context);
    final totals = [
      (context.l10n.protein, macros.protein, colors.proteinColor),
      (context.l10n.carbs, macros.carbs, colors.carbsColor),
      (context.l10n.fat, macros.fat, colors.fatColor),
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 3,
      children: [
        for (final (index, (label, grams, color)) in totals.indexed)
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: index == 0 ? '$label ' : '·  $label '),
                TextSpan(
                  text: '${context.number(grams)} g',
                  style: TextStyle(color: color, fontWeight: FontWeight.w600),
                ),
              ],
            ),
            style: TextStyle(fontSize: 11, color: colors.textMuted),
          ),
      ],
    );
  }
}

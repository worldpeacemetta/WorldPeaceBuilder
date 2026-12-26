import 'package:flutter/material.dart';

import '../models/food.dart';
import '../theme.dart';
import 'at_table.dart';

class AtTableMealTotals extends StatelessWidget {
  const AtTableMealTotals({super.key, required this.macros});

  final MacroValues macros;

  @override
  Widget build(BuildContext context) {
    final colors = AppColorScheme.of(context);
    final totals = [
      ('Protein', macros.protein, colors.proteinColor),
      ('Carbs', macros.carbs, colors.carbsColor),
      ('Fat', macros.fat, colors.fatColor),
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
                  text: '${AtTable.number(grams)} g',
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

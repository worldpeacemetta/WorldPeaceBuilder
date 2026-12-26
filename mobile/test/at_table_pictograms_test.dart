import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macrotracker_mobile/core/constants.dart';
import 'package:macrotracker_mobile/models/entry.dart';
import 'package:macrotracker_mobile/widgets/at_table_meal_mark.dart';
import 'package:macrotracker_mobile/widgets/food_detail/at_table_food_mark.dart';

void main() {
  testWidgets('Each food and meal has its own mark in both themes', (
    tester,
  ) async {
    for (final theme in [ThemeData.light(), ThemeData.dark()]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: Wrap(
              children: [
                for (final category in foodCategories)
                  AtTableFoodMark(category: category),
                for (final meal in mealOrder) AtTableMealMark(meal: meal),
                const AtTableFoodMark(category: null),
                const AtTableMealMark(meal: 'legacy-meal'),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final loaders = tester
          .widgetList<SvgPicture>(find.byType(SvgPicture))
          .map((svg) => svg.bytesLoader)
          .toList();
      final foodCount = foodCategories.length;
      final mealCount = mealOrder.length;
      expect(loaders.length, foodCount + mealCount + 2);
      expect(loaders.toSet().length, foodCount + mealCount);
      expect(
        loaders[foodCount + mealCount],
        loaders[foodCategories.indexOf('other')],
      );
      expect(loaders.last, loaders[foodCount + mealOrder.indexOf('other')]);
      expect(tester.takeException(), isNull);
    }
  });
}

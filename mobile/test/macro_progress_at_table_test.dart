import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macrotracker_mobile/models/food.dart';
import 'package:macrotracker_mobile/providers/settings_provider.dart';
import 'package:macrotracker_mobile/theme.dart';
import 'package:macrotracker_mobile/widgets/at_table.dart';
import 'package:macrotracker_mobile/widgets/macro_progress_card.dart';

void main() {
  testWidgets('À table keeps the ring animation on load and on macro selection',
      (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 660));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: AtTable.theme(AppTheme.light),
        home: const Scaffold(
          body: SizedBox(
            height: 340,
            child: MacroProgressCard(
              totals: MacroValues(kcal: 1441, protein: 93, carbs: 161, fat: 49),
              goals: MacroGoals(kcal: 2000, protein: 150, carbs: 200, fat: 70),
              atTable: true,
              dateLabel: 'Friday, December 18',
            ),
          ),
        ),
      ),
    );
    CustomPainter ring() => tester
        .widget<CustomPaint>(find.byWidgetPredicate(
          (w) =>
              w is CustomPaint &&
              w.size == const Size.square(104) &&
              w.painter != null,
        ))
        .painter!;
    final initial = ring();
    await tester.pump(const Duration(milliseconds: 650));
    expect(ring().shouldRepaint(initial), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('559 kcal left'), findsOneWidget);
    expect(find.text('Carbs'), findsOneWidget);
    final calories = ring();
    await tester.tap(find.text('Protein'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 630));
    final transition = ring();
    expect(transition.shouldRepaint(calories), isTrue);
    await tester.pumpAndSettle();
    expect(ring().shouldRepaint(transition), isTrue);
    expect(find.text('62%'), findsOneWidget);
    expect(find.text('57 g left'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

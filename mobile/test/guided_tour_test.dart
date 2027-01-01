import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macrotracker_mobile/l10n/localization.dart';
import 'package:macrotracker_mobile/screens/guided_tour.dart';
import 'package:macrotracker_mobile/theme.dart';

void main() {
  for (final fr in [true, false]) {
    testWidgets('practice food, serving, meal and exit ($fr)', (t) async {
      await t.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(MaterialApp(
          theme: fr ? AppTheme.dark : AppTheme.light,
          locale: Locale(fr ? 'fr' : 'en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
              builder: (context) => Scaffold(
                  body: TextButton(
                      onPressed: () => showGuidedTour(context),
                      child: const Text('Open'))))));
      final l = t.element(find.text('Open')).l10n;
      Future<void> tap(Finder f) async {
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      Future<void> press(String label) => tap(find.text(label));
      await press('Open');
      await press(l.tourLater);
      await press('Open');
      await press(l.tourBegin);
      await tap(find.byIcon(Icons.add));
      await press(l.newFood);
      await t.enterText(find.byType(TextFormField).first, 'Muesli');
      await press(l.saveFood);
      await t.enterText(find.byType(TextFormField).first, '0');
      await t.pumpAndSettle();
      expect(find.text(l.tourQty), findsOneWidget);
      await t.enterText(find.byType(TextFormField).first, fr ? '45,0' : '45.0');
      await t.pumpAndSettle();
      expect(find.text('203 kcal'), findsOneWidget);
      await tap(find.byType(DropdownButton<int>));
      await tap(find.text(l.dinner).last);
      await press(l.logThisFood);
      expect(find.text(l.tourAdded('203')), findsOneWidget);
      await press(l.tourFinish);
      await press(l.tourView);
      expect(find.text(l.dinner), findsOneWidget);
      expect(find.text('Muesli'), findsOneWidget);
      await press(l.done);
      await press('Open');
      await press(l.tourBegin);
      await tap(find.byIcon(Icons.add));
      expect(find.text('Muesli'), findsNothing);
      await t.enterText(find.byType(TextField), l.banana);
      await t.pumpAndSettle();
      await tap(find.byType(ListTile));
      expect(find.text('89 kcal'), findsOneWidget);
      await press(l.skip);
      expect(find.text('Open'), findsOneWidget);
    });
  }
}

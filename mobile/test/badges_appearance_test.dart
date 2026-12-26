import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macrotracker_mobile/models/badge.dart';
import 'package:macrotracker_mobile/theme.dart';
import 'package:macrotracker_mobile/widgets/at_table.dart';
import 'package:macrotracker_mobile/widgets/at_table_badge.dart';

void main() {
  testWidgets('Every badge renders unlocked and locked in both themes',
      (tester) async {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      await tester.pumpWidget(MaterialApp(
        theme: AtTable.theme(theme),
        home: Scaffold(
          body: SingleChildScrollView(
            child: Wrap(
              children: [
                for (final badge in kBadges)
                  for (final locked in [false, true])
                    AtTableBadge(def: badge, size: 48, locked: locked),
              ],
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.byType(SvgPicture), findsNWidgets(kBadges.length * 2));
      expect(find.byIcon(Icons.lock_outline_rounded),
          findsNWidgets(kBadges.length));
      expect(find.text('200'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    }
  });
}

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/services.dart';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:macrotracker_mobile/core/barcode_lookup.dart';
import 'package:macrotracker_mobile/core/utils.dart';
import 'package:macrotracker_mobile/l10n/app_localizations_en.dart';
import 'package:macrotracker_mobile/l10n/app_localizations_fr.dart';
import 'package:macrotracker_mobile/l10n/food_localization.dart';
import 'package:macrotracker_mobile/l10n/localization.dart';
import 'package:macrotracker_mobile/main.dart';
import 'package:macrotracker_mobile/models/entry.dart';
import 'package:macrotracker_mobile/models/badge.dart';
import 'package:macrotracker_mobile/widgets/badge_widget.dart';
import 'package:macrotracker_mobile/models/food.dart';
import 'package:macrotracker_mobile/providers/entries_provider.dart';
import 'package:macrotracker_mobile/providers/foods_provider.dart';
import 'package:macrotracker_mobile/providers/settings_provider.dart';
import 'package:macrotracker_mobile/screens/daily_log/day_detail_screen.dart';
import 'package:macrotracker_mobile/screens/daily_log/log_history_screen.dart';
import 'package:macrotracker_mobile/screens/dashboard/dashboard_screen.dart';
import 'package:macrotracker_mobile/screens/food_db/food_db_screen.dart';
import 'package:macrotracker_mobile/screens/profile/badges_screen.dart';
import 'package:macrotracker_mobile/screens/profile/body_stats_screen.dart';
import 'package:macrotracker_mobile/screens/profile/daily_goals_screen.dart';
import 'package:macrotracker_mobile/screens/profile/general_screen.dart';
import 'package:macrotracker_mobile/screens/profile/profile_screen.dart';
import 'package:macrotracker_mobile/theme.dart';
import 'package:macrotracker_mobile/widgets/weekly_report_sheet.dart';

const _tomato = Food(
    id: 'seed-tomato',
    userId: 'test',
    name: 'Tomato',
    unit: 'per100g',
    kcal: 18,
    protein: 0.9,
    carbs: 3.9,
    fat: 0.2,
    category: 'vegetable');

class _Entries extends EntriesNotifier {
  _Entries(Ref ref, String date) : super(date, ref);
  @override
  Future<void> fetch() async => state = const AsyncData(<Entry>[]);
}

class _Foods extends FoodsNotifier {
  _Foods(super.ref);
  @override
  Future<void> fetch() async => state = const AsyncData([_tomato]);
}

class _Host extends ConsumerWidget {
  const _Host(this.child, {this.dark = false});
  final Widget child;
  final bool dark;
  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp(
        locale: Locale(ref.watch(settingsProvider).language),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        theme: (dark ? AppTheme.dark : AppTheme.light).copyWith(
            textTheme: (dark ? AppTheme.dark : AppTheme.light)
                .textTheme
                .apply(fontFamily: 'Roboto'),
            primaryTextTheme: (dark ? AppTheme.dark : AppTheme.light)
                .primaryTextTheme
                .apply(fontFamily: 'Roboto')),
        home: child,
      );
}

void main() {
  setUpAll(() async {
    final serif = FontLoader('Instrument Serif')
      ..addFont(rootBundle.load('assets/at_table/InstrumentSerif-Regular.ttf'));
    await serif.load();
    // Flutter ships these fonts with the SDK; no downloads or extra app assets.
    var dir = File(Platform.resolvedExecutable).parent;
    while (dir.parent.path != dir.path) {
      final font =
          File('${dir.path}/artifacts/material_fonts/Roboto-Regular.ttf');
      if (font.existsSync()) {
        final loader = FontLoader('Roboto')
          ..addFont(font.readAsBytes().then((b) => ByteData.sublistView(b)));
        await loader.load();
        final icons = File(
            '${dir.path}/artifacts/material_fonts/MaterialIcons-Regular.otf');
        if (icons.existsSync()) {
          await (FontLoader('MaterialIcons')
                ..addFont(
                    icons.readAsBytes().then((b) => ByteData.sublistView(b))))
              .load();
        }
        break;
      }
      dir = dir.parent;
    }
  });
  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'mt_settings_mobile': jsonEncode(
          const AppSettings(language: 'fr', defaultFoodIds: ['seed-tomato'])
              .toJson())
    });
    await Supabase.initialize(
        url: 'https://example.test',
        anonKey: 'test-key',
        authOptions: const FlutterAuthClientOptions(
            autoRefreshToken: false,
            localStorage: EmptyLocalStorage(),
            detectSessionInUri: false));
  });
  tearDown(() => Supabase.instance.dispose());

  test('catalogs have identical messages and French count messages use plurals',
      () {
    final en =
        jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync()) as Map;
    final fr =
        jsonDecode(File('lib/l10n/app_fr.arb').readAsStringSync()) as Map;
    expect(en.keys.where((k) => !(k as String).startsWith('@')).toSet(),
        fr.keys.where((k) => !(k as String).startsWith('@')).toSet());
    final french = AppLocalizationsFr();
    expect(french.foodCount(1), 'Enregistrer 1 aliment');
    expect(french.foodCount(3), 'Enregistrer 3 aliments');
    expect(french.unlockedBadgeCount(1), '1 badge débloqué');
    expect(french.unlockedBadgeCount(2), '2 badges débloqués');
    expect(french.portionCount(1.5, '1,5'), '1,5 portions');
    expect(french.mealCount(2), '2 repas');
    expect(AppLocalizationsEn().foodCount(2), 'Log 2 foods');
    for (final (raw, expected) in [
      ('72,5', 72.5),
      ('72.5', 72.5),
      ('1\u202f250,75', 1250.75)
    ]) {
      expect(parseDecimal(raw), expected);
    }
    for (final raw in ['NaN', 'Infinity', '1,2.3', '']) {
      expect(parseDecimal(raw), isNull);
    }
  });

  testWidgets(
      'actual app restores French and switches language and Material controls live',
      (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container, child: const MacroTrackerApp()));
    await tester.pumpAndSettle();
    expect(find.text('Se connecter'), findsOneWidget);
    expect(find.text('Mot de passe'), findsOneWidget);
    expect(
        MaterialLocalizations.of(tester.element(find.byType(Scaffold)))
            .cancelButtonLabel,
        'Annuler');
    await container
        .read(settingsProvider.notifier)
        .update(container.read(settingsProvider).copyWith(language: 'en'));
    await tester.pumpAndSettle();
    expect(find.text('Sign In'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
    await container
        .read(settingsProvider.notifier)
        .update(container.read(settingsProvider).copyWith(language: 'fr'));
    await tester.pumpAndSettle();
    expect(find.text('Se connecter'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'seeded names adapt without changing personal names or stored data',
      (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    String? name, personal, edited, number, date;
    const custom = Food(
        id: 'personal',
        userId: 'test',
        name: 'Tomato',
        unit: 'per100g',
        kcal: 18,
        protein: 0.9,
        carbs: 3.9,
        fat: 0.2);
    const renamed = Food(
        id: 'seed-tomato',
        userId: 'test',
        name: 'Mes tomates du jardin',
        unit: 'per100g',
        kcal: 18,
        protein: 0.9,
        carbs: 3.9,
        fat: 0.2);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: _Host(Builder(builder: (context) {
          name = foodName(context, _tomato);
          personal = foodName(context, custom);
          edited = foodName(context, renamed);
          number = context.formatNumber(72.5);
          date = context.dateFull('2026-03-26');
          return const Scaffold();
        }))));
    await tester.pumpAndSettle();
    expect(name, 'Tomate');
    expect(personal, 'Tomato');
    expect(edited, 'Mes tomates du jardin');
    expect(_tomato.name, 'Tomato');
    expect(number, '72,5');
    expect(date, 'jeudi 26 mars');
    await container
        .read(settingsProvider.notifier)
        .update(container.read(settingsProvider).copyWith(language: 'en'));
    await tester.pumpAndSettle();
    expect(name, 'Tomato');
    expect(number, '72.5');
  });

  test('French barcode names fall back when a product has no French name',
      () async {
    Future<String?> lookup(String french) => http.runWithClient(
        () async =>
            (await lookupScannedFood('044000032029', language: 'fr'))?['name']
                as String?,
        () => MockClient((_) async => http.Response(
            jsonEncode({
              'status': 1,
              'product': {
                'product_name': 'Tomato soup',
                'product_name_fr': french,
                'nutriments': {'proteins_100g': 1}
              }
            }),
            200)));
    expect(await lookup('Soupe de tomates'), 'Soupe de tomates');
    expect(await lookup(''), 'Tomato soup');
  });

  for (final width in [360.0, 430.0]) {
    testWidgets('French main screens fit at $width px in light and dark themes',
        (tester) async {
      await tester.binding.setSurfaceSize(Size(width, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final container = ProviderContainer(overrides: [
        foodsProvider.overrideWith(_Foods.new),
        entriesProvider.overrideWith(_Entries.new),
        entriesInRangeProvider.overrideWith((_, __) async => const <Entry>[])
      ]);
      addTearDown(container.dispose);
      final screens = <String, Widget>{
        'accueil': const DashboardScreen(),
        'journal': const LogHistoryScreen(),
        'jour': const DayDetailScreen(date: '2026-03-26'),
        'garde-manger': const FoodDbScreen(),
        'profil': const ProfileScreen(),
        'general': const GeneralScreen(),
        'objectifs': const DailyGoalsScreen(),
        'mesures': const BodyStatsScreen(),
        'badges': const BadgesScreen(),
        'bilans': const WeeklyReportsScreen(),
      };
      for (final dark in [false, true]) {
        for (final entry in screens.entries) {
          final key = GlobalKey();
          await tester.pumpWidget(UncontrolledProviderScope(
              container: container,
              child: _Host(RepaintBoundary(key: key, child: entry.value),
                  dark: dark)));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull,
              reason: '${entry.key}, width=$width, dark=$dark');
          final visible = tester
              .widgetList<Text>(find.byType(Text))
              .map((t) => t.data)
              .whereType<String>()
              .toList();
          for (final english in [
            'My pantry.',
            'Daily Goals',
            'Body Stats',
            'Protein',
            'Carbs',
            'Fat',
            'Your trends',
            'Log food',
            'Appearance',
            'Language',
            'Food & Macro Journal'
          ]) {
            expect(visible, isNot(contains(english)),
                reason: '${entry.key}: $english');
          }
          if (width == 360 && !dark) {
            await tester.runAsync(() async {
              final boundary = key.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
              final image = await boundary.toImage(pixelRatio: 1);
              final bytes =
                  await image.toByteData(format: ui.ImageByteFormat.png);
              final file = File('build/french-review/${entry.key}.png');
              await file.parent.create(recursive: true);
              await file.writeAsBytes(bytes!.buffer.asUint8List());
              image.dispose();
            });
          }
        }
      }
    });
  }

  testWidgets(
      'body measurements accept a French decimal and keep numeric persistence',
      (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container, child: const _Host(BodyStatsScreen())));
    await tester.pumpAndSettle();
    expect(find.text('Informations personnelles'), findsOneWidget);
    expect(find.text('Mensurations'), findsNothing);
    expect(find.text('Activité et profil'), findsNothing);
    expect(find.byType(Card), findsOneWidget);
    expect(find.byType(TextField), findsNWidgets(4));
    expect(find.text('Sexe'), findsOneWidget);
    expect(find.text('Niveau d’activité'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Poids'), '72,5');
    final save = find.text('Enregistrer');
    await tester.scrollUntilVisible(save, 180,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(container.read(settingsProvider).bodyStats.weightKg, 72.5);
    final prefs = await SharedPreferences.getInstance();
    final stored = jsonDecode(prefs.getString('mt_settings_mobile')!) as Map;
    expect((stored['bodyStats'] as Map)['weightKg'], 72.5);
    expect(tester.takeException(), isNull);
  });
  testWidgets('language picker and goal mode sheets follow French selections',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container, child: const _Host(ProfileScreen())));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Langue'), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -120));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Langue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(container.read(settingsProvider).language, 'en');
    expect(find.text('Language'), findsWidgets);
    await tester.tap(find.text('Français'));
    await tester.pumpAndSettle();
    expect(container.read(settingsProvider).language, 'fr');
    expect(find.text('Langue'), findsWidgets);
    await tester.tap(find.byTooltip('Fermer'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container, child: const _Host(DailyGoalsScreen())));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Maintien').first);
    await tester.pumpAndSettle();
    expect(find.text('Prise de masse'), findsOneWidget);
    expect(find.text('Perte de graisse'), findsOneWidget);
    expect(find.text('Bulking'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('food and recipe forms show French labels and validation',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final container = ProviderContainer(overrides: [
      foodsProvider.overrideWith(_Foods.new),
      entriesProvider.overrideWith(_Entries.new)
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container, child: const _Host(FoodDbScreen())));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nouvel aliment'));
    await tester.pumpAndSettle();
    expect(find.text('Nom *'), findsOneWidget);
    expect(find.text('Marque (facultatif)'), findsOneWidget);
    await tester.tap(find.text('Nouvelle recette'));
    await tester.pumpAndSettle();
    expect(find.text('Nom de la recette *'), findsOneWidget);
    final save = find.text('Enregistrer la recette');
    await tester.scrollUntilVisible(save, 180,
        scrollable: find.byType(Scrollable).last);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('Le nom de la recette est obligatoire.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('drawn badge captions repaint when the language changes',
      (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final badge = kBadges.firstWhere((b) => b.icon == 'hatTrick');
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: _Host(Scaffold(body: BadgeWidget(def: badge)))));
    await tester.pumpAndSettle();
    final paint = find.descendant(
        of: find.byType(BadgeWidget), matching: find.byType(CustomPaint));
    final french = tester.widget<CustomPaint>(paint).painter!;
    await container
        .read(settingsProvider.notifier)
        .update(container.read(settingsProvider).copyWith(language: 'en'));
    await tester.pumpAndSettle();
    expect(tester.widget<CustomPaint>(paint).painter!.shouldRepaint(french),
        isTrue);
    expect(AppLocalizationsFr().triplePerfectBadge, '×3 PARFAIT');
  });
}

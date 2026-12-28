import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:macrotracker_mobile/core/utils.dart';
import 'package:macrotracker_mobile/models/entry.dart';
import 'package:macrotracker_mobile/models/food.dart';
import 'package:macrotracker_mobile/providers/entries_provider.dart';
import 'package:macrotracker_mobile/providers/foods_provider.dart';
import 'package:macrotracker_mobile/screens/home_screen.dart';
import 'package:macrotracker_mobile/theme.dart';
import 'package:macrotracker_mobile/widgets/home_screen_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  testWidgets('publishes today and opens the existing food log and dashboard', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://example.test',
      anonKey: 'test-key',
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: false,
        localStorage: EmptyLocalStorage(),
      ),
    );
    addTearDown(() => Supabase.instance.dispose());

    String? pending = 'log';
    Map<Object?, Object?>? snapshot;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(homeWidgetChannel, (call) async {
      switch (call.method) {
        case 'takeAction':
          final action = pending;
          pending = null;
          return action;
        case 'publish':
          snapshot = call.arguments as Map<Object?, Object?>;
          return null;
      }
      fail('Unexpected widget call: ${call.method}');
    });
    addTearDown(
        () => messenger.setMockMethodCallHandler(homeWidgetChannel, null));

    final router = GoRouter(
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (_, __, shell) => HomeScreen(shell: shell),
          branches: [
            StatefulShellBranch(routes: [
              GoRoute(
                  path: '/', builder: (_, __) => const Text('Journal page')),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(
                path: '/dashboard',
                builder: (_, __) => const Text('Dashboard page'),
              ),
            ]),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          entriesProvider.overrideWith(_WidgetEntries.new),
          foodsProvider.overrideWith(_WidgetFoods.new),
        ],
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(snapshot?['date'], todayISO());
    expect(snapshot?['kcal'], 160);
    expect(snapshot?['protein'], 20);
    expect(snapshot?['mode'], isNotEmpty);
    expect(find.text('Log food'), findsOneWidget);
    await tester.tap(find.byTooltip('Close food log'));
    await tester.pumpAndSettle();

    pending = 'energy';
    await messenger.handlePlatformMessage(
      homeWidgetChannel.name,
      const StandardMethodCodec()
          .encodeMethodCall(const MethodCall('widgetTapped')),
      null,
    );
    await tester.pumpAndSettle();
    expect(find.text('Dashboard page'), findsOneWidget);
    expect(find.text('Log food'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}

class _WidgetEntries extends EntriesNotifier {
  _WidgetEntries(Ref ref, String date) : super(date, ref);

  @override
  Future<void> fetch() async {
    state = AsyncData([
      Entry(
        id: 'entry',
        date: todayISO(),
        foodId: 'yogurt',
        qty: 200,
        meal: 'breakfast',
        food: const Food(
          id: 'yogurt',
          userId: 'test',
          name: 'Yogurt',
          unit: 'per100g',
          kcal: 80,
          protein: 10,
          carbs: 6,
          fat: 2,
        ),
      ),
    ]);
  }
}

class _WidgetFoods extends FoodsNotifier {
  _WidgetFoods(super.ref);

  @override
  Future<void> fetch() async {
    state = const AsyncData([]);
  }
}

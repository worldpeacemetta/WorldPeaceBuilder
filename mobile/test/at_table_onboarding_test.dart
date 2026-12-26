import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';
import 'package:macrotracker_mobile/screens/onboarding/at_table_onboarding_art.dart';
import 'package:macrotracker_mobile/screens/onboarding/onboarding_screen.dart';
import 'package:macrotracker_mobile/theme.dart';

void main() {
  testWidgets('Onboarding preview keeps each step and its animation', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light,
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(390, 844),
              disableAnimations: true,
            ),
            child: const OnboardingScreen.preview(),
          ),
        ),
      ),
    );
    Future<void> tap(String label) async {
      final button = find.text(label);
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    void check(String title, String scene) {
      expect(find.text(title), findsOneWidget);
      final motion = tester.widget<LottieBuilder>(find.byType(LottieBuilder));
      expect(
        (motion.lottie as AssetLottie).assetName,
        'assets/lottie/at_table_onboarding_$scene.json',
      );
      expect(motion.controller?.value, 1);
    }

    expect(find.text('Make it yours.'), findsOneWidget);
    expect(find.byType(AtTableOnboardingCover), findsOneWidget);
    expect(find.text('Food & Macro Journal'), findsOneWidget);
    expect(find.text('À Table'), findsOneWidget);
    expect(find.text('MacroTracker'), findsNothing);
    await tap('Get started');
    check('What should we call you?', 'place');
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    await tester.enterText(find.byType(TextField), 'Camille');
    await tester.pumpAndSettle();
    await tap('Continue');
    check('A little about you.', 'profile');
    await tap('Skip');
    check('Your measurements.', 'tape');
    await tap('lb / ft');
    await tap('Continue');
    check('How do you move?', 'rhythm');
    await tap('Continue');
    check('What’s your goal?', 'compass');
    await tap('Train / Rest days');
    await tap('Continue');
    check('Your starting targets.', 'macros');
    expect(find.text('Training days'), findsOneWidget);
    expect(find.text('Rest days'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '2345');
    await tap('Rest days');
    expect(find.text('2345'), findsNothing);
    await tap('Training days');
    expect(find.text('2345'), findsOneWidget);
    await tap('Finish setup');
    expect(find.text('Preview complete'), findsOneWidget);
  });

  testWidgets('Welcome centers its brand and keeps Get started visible', (
    tester,
  ) async {
    const size = Size(320, 568);
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light,
          home: MediaQuery(
            data: const MediaQueryData(
              size: size,
              padding: EdgeInsets.only(top: 24, bottom: 24),
              disableAnimations: true,
            ),
            child: const OnboardingScreen.preview(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final cover = find.byType(AtTableOnboardingCover);
    final images = find.descendant(of: cover, matching: find.byType(Image));
    final logo = images.first;
    final photo = images.last;
    final name = find.text('À Table');
    final subtitle = find.text('Food & Macro Journal');
    final start = find.widgetWithText(FilledButton, 'Get started');

    for (final element in [logo, name, subtitle]) {
      expect(tester.getCenter(element).dx, closeTo(size.width / 2, 1));
      expect(
        tester.getBottomLeft(element).dy,
        lessThan(tester.getTopLeft(photo).dy),
      );
    }
    expect(
      tester.getBottomRight(start).dy,
      lessThanOrEqualTo(size.height - 24),
    );
    expect(start.hitTestable(), findsOneWidget);
    expect(
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .pixels,
      0,
    );

    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(find.text('What should we call you?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Each custom Lottie loads and key animations can replay', (
    tester,
  ) async {
    for (final (index, scene) in [
      'place',
      'profile',
      'tape',
      'rhythm',
      'compass',
      'macros',
    ].indexed) {
      final composition = await tester.runAsync(
        () =>
            AssetLottie('assets/lottie/at_table_onboarding_$scene.json').load(),
      );
      expect(composition?.warnings, isEmpty);
      expect(composition!.duration.inMilliseconds, greaterThan(900));
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: AtTableOnboardingArt(key: ValueKey(scene), step: index + 1),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final animation = tester
          .widget<LottieBuilder>(find.byType(LottieBuilder))
          .controller!;
      expect(animation.value, 1);
      if (index < 3) {
        await tester.tap(find.byTooltip('Replay animation'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(animation.value, inExclusiveRange(0, 1));
        await tester.pumpAndSettle();
        expect(animation.value, 1);
      }
      expect(tester.takeException(), isNull);
    }
  });
}

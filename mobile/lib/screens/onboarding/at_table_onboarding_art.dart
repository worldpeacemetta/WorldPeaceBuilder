import '../../l10n/localization.dart';
import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

import '../../core/app_brand.dart';
import '../../theme.dart';
import '../../widgets/at_table.dart';

class AtTableOnboardingCover extends StatelessWidget {
  const AtTableOnboardingCover({super.key, required this.availableHeight});

  final double availableHeight;

  @override
  Widget build(BuildContext context) {
    final colors = AppColorScheme.of(context);
    final compact = availableHeight < 500;
    final photoHeight = (availableHeight - 245).clamp(96.0, 231.0);
    return Column(
      children: [
        ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (bounds) => const RadialGradient(
            colors: [Colors.white, Colors.transparent],
            stops: [.77, 1],
          ).createShader(bounds),
          child: Image.asset(
            'assets/at_table/onboarding-logo.png',
            width: compact ? 53 : 70,
            height: compact ? 53 : 70,
            excludeFromSemantics: true,
          ),
        ),
        Text(appName, style: AtTable.display(context, compact ? 40 : 48)),
        const SizedBox(height: 4),
        Text(
          context.l10n.foodMacroJournal,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: colors.textMuted,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
        SizedBox(height: compact ? 10 : 15),
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Image.asset(
            'assets/at_table/meal_inspiration/avocado-egg-toast.jpg',
            width: double.infinity,
            height: photoHeight,
            fit: BoxFit.cover,
            alignment: const Alignment(0, .1),
            excludeFromSemantics: true,
          ),
        ),
      ],
    );
  }
}

class AtTableOnboardingArt extends StatefulWidget {
  const AtTableOnboardingArt({super.key, required this.step});

  final int step;

  @override
  State<AtTableOnboardingArt> createState() => _AtTableOnboardingArtState();
}

class _AtTableOnboardingArtState extends State<AtTableOnboardingArt>
    with SingleTickerProviderStateMixin {
  static const _scenes = [
    'place',
    'profile',
    'tape',
    'rhythm',
    'compass',
    'macros',
  ];
  late final _animation = AnimationController(vsync: this);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) _animation.value = 1;
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColorScheme.of(context);
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final scene = _scenes[widget.step - 1];
    return Container(
      height: 129,
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          colors.kcalColor.withValues(alpha: .06),
          colors.card,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Center(
            child: Lottie.asset(
              'assets/lottie/at_table_onboarding_$scene.json',
              width: 240,
              height: 124,
              fit: BoxFit.contain,
              controller: _animation,
              repeat: false,
              onLoaded: (composition) {
                _animation.duration = composition.duration;
                if (MediaQuery.disableAnimationsOf(context)) {
                  _animation.value = 1;
                } else {
                  _animation.forward(from: 0);
                }
              },
            ),
          ),
          if (!reducedMotion && widget.step <= 3)
            Positioned(
              right: 3,
              top: 3,
              child: IconButton(
                tooltip: context.l10n.replayAnimation,
                onPressed: () {
                  if (_animation.duration != null) _animation.forward(from: 0);
                },
                color: colors.kcalColor,
                icon: const Icon(Icons.replay_rounded, size: 19),
              ),
            ),
        ],
      ),
    );
  }
}

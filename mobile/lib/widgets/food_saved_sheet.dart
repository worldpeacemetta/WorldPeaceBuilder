import '../l10n/food_localization.dart';
import '../l10n/localization.dart';
import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

import '../models/food.dart';
import '../theme.dart';
import 'at_table.dart';
import 'at_table_traced_check.dart';

String _nutritionNumber(BuildContext context, num value) =>
    context.formatNumber(value, decimals: 2);

/// Shows an animated confirmation sheet after a food is saved.
/// Returns true if the user tapped "Log Now".
Future<bool> showFoodSavedSheet(
  BuildContext context,
  Food food, {
  required bool atTable,
  bool returnToLog = false,
}) async {
  final theme = AtTable.theme(Theme.of(context));
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: atTable,
    useRootNavigator: atTable,
    backgroundColor: atTable ? theme.colorScheme.surface : Colors.transparent,
    shape: atTable
        ? const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
          )
        : null,
    builder: (_) => atTable
        ? Theme(
            data: theme,
            child: _AtTableFoodSavedSheet(food: food, returnToLog: returnToLog),
          )
        : _FoodSavedSheet(food: food, returnToLog: returnToLog),
  );
  return result == true;
}

class _AtTableFoodSavedSheet extends StatelessWidget {
  const _AtTableFoodSavedSheet({required this.food, required this.returnToLog});

  final bool returnToLog;

  final Food food;

  @override
  Widget build(BuildContext context) {
    final colors = AppColorScheme.of(context);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(19, 10, 19, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                height: 4,
                width: 35,
                decoration: BoxDecoration(
                  color: colors.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 13),
            AtTableSheetTitle(
              title: context.l10n.addedToLibrary,
              closeLabel: context.l10n.closeConfirmation,
              onClose: () => Navigator.pop(context, false),
            ),
            const SizedBox(height: 13),
            Card(
              color: colors.bg,
              elevation: 0,
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 17),
                child: Column(
                  children: [
                    const _LibraryConfirmationMark(),
                    Text(
                      foodDisplayName(context, food),
                      textAlign: TextAlign.center,
                      style: AtTable.display(context, 33),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      food.unit == 'perServing'
                          ? context.l10n.perServing2
                          : context.l10n.per100G2,
                      style: TextStyle(color: colors.textMuted),
                    ),
                    const SizedBox(height: 12),
                    const Divider(height: 1),
                    const SizedBox(height: 12),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 21,
                      runSpacing: 10,
                      children: [
                        _MacroChip(
                          context.l10n.calories,
                          '${_nutritionNumber(context, food.kcal)} kcal',
                          colors.kcalColor,
                        ),
                        _MacroChip(
                          context.l10n.protein,
                          '${_nutritionNumber(context, food.protein)} g',
                          colors.proteinColor,
                        ),
                        _MacroChip(
                          context.l10n.carbs,
                          '${_nutritionNumber(context, food.carbs)} g',
                          colors.carbsColor,
                        ),
                        _MacroChip(
                          context.l10n.fat,
                          '${_nutritionNumber(context, food.fat)} g',
                          colors.fatColor,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 15),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: () => Navigator.pop(context, true),
              icon: const Icon(Icons.playlist_add_rounded, size: 18),
              label: Text(returnToLog
                  ? context.l10n.continueToLog
                  : context.l10n.logNow),
            ),
            if (!returnToLog)
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(context.l10n.done),
              ),
          ],
        ),
      ),
    );
  }
}

class _LibraryConfirmationMark extends StatelessWidget {
  const _LibraryConfirmationMark();

  @override
  Widget build(BuildContext context) {
    final colors = AppColorScheme.of(context);
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final dark = Theme.of(context).brightness == Brightness.dark;

    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: 108,
        child: Stack(
          alignment: Alignment.center,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: reducedMotion ? 1 : 0, end: 1),
              duration: reducedMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 355),
              curve: const Cubic(0.15, 0.7, 0.25, 1),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.proteinColor,
                  shape: BoxShape.circle,
                ),
                child: const SizedBox.square(dimension: 58),
              ),
              builder: (context, progress, child) => Opacity(
                opacity: progress,
                child: Transform.scale(
                  scale: 0.88 + 0.12 * progress,
                  child: child,
                ),
              ),
            ),
            AtTableTracedCheck(
              size: 46,
              delay: const Duration(milliseconds: 163),
              traceDuration: const Duration(milliseconds: 487),
              color: dark ? const Color(0xFF202C1C) : const Color(0xFFFFF8EE),
            ),
          ],
        ),
      ),
    );
  }
}

class _FoodSavedSheet extends StatefulWidget {
  const _FoodSavedSheet({required this.food, required this.returnToLog});

  final bool returnToLog;
  final Food food;

  @override
  State<_FoodSavedSheet> createState() => _FoodSavedSheetState();
}

class _FoodSavedSheetState extends State<_FoodSavedSheet>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _contentFade;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _contentFade = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
    // Delay content reveal slightly so Lottie plays first
    Future.delayed(const Duration(milliseconds: 400), () {
      if (mounted) _ctrl.forward();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      minChildSize: 0.5,
      maxChildSize: 0.9,
      expand: false,
      builder: (ctx, scrollCtrl) {
        final cs = AppColorScheme.of(ctx);
        return Container(
          decoration: BoxDecoration(
            color: cs.card,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              // Handle
              Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 10, bottom: 4),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: cs.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              // Close button
              Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  icon: Icon(Icons.close, size: 20, color: cs.textMuted),
                  onPressed: () => Navigator.pop(context, false),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  controller: scrollCtrl,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Column(
                      children: [
                        const SizedBox(height: 8),

                        // Lottie success animation
                        SizedBox(
                          width: 160,
                          height: 160,
                          child: Lottie.asset(
                            'assets/lottie/LogFoodAnimation.json',
                            repeat: false,
                            fit: BoxFit.contain,
                          ),
                        ),

                        const SizedBox(height: 12),

                        // Food name + details
                        FadeTransition(
                          opacity: _contentFade,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0, 0.15),
                              end: Offset.zero,
                            ).animate(_contentFade),
                            child: Column(
                              children: [
                                Text(
                                  context.l10n.addedToLibrary2,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleLarge
                                      ?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: cs.textPrimary,
                                      ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  foodDisplayName(context, widget.food),
                                  style: TextStyle(
                                    fontSize: 15,
                                    color: cs.textMuted,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 6),
                                // Macro summary row
                                Container(
                                  margin: const EdgeInsets.only(top: 8),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: cs.bg,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: cs.border),
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceAround,
                                    children: [
                                      _MacroChip(
                                        'Kcal',
                                        _nutritionNumber(
                                            context, widget.food.kcal),
                                        AppColorScheme.of(context).kcalColor,
                                      ),
                                      _MacroChip(
                                        context.l10n.protein,
                                        '${_nutritionNumber(context, widget.food.protein)}g',
                                        AppColors.protein,
                                      ),
                                      _MacroChip(
                                        context.l10n.carbs,
                                        '${_nutritionNumber(context, widget.food.carbs)}g',
                                        AppColors.carbs,
                                      ),
                                      _MacroChip(
                                        context.l10n.fat,
                                        '${_nutritionNumber(context, widget.food.fat)}g',
                                        AppColors.fat,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 36),

                                // Log Now CTA
                                SizedBox(
                                  width: double.infinity,
                                  child: ElevatedButton(
                                    onPressed: () =>
                                        Navigator.pop(context, true),
                                    style: ElevatedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 16,
                                      ),
                                      textStyle: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    child: Text(
                                      widget.returnToLog
                                          ? context.l10n.continueToLog
                                          : context.l10n.logNow2,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),

                                if (!widget.returnToLog)
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.pop(context, false),
                                    child: Text(
                                      context.l10n.done,
                                      style: TextStyle(
                                        color: cs.textMuted,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                const SizedBox(height: 24),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ── Macro chip ─────────────────────────────────────────────────────────────────

class _MacroChip extends StatelessWidget {
  const _MacroChip(this.label, this.value, this.color);
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            color: AppColorScheme.of(context).textMuted,
          ),
        ),
      ],
    );
  }
}

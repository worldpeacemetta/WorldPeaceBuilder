import '../l10n/food_localization.dart';
import '../l10n/localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/constants.dart';
import '../models/food.dart';
import '../providers/compare_provider.dart';
import '../providers/entries_provider.dart';
import '../providers/foods_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/visual_style_provider.dart';
import '../theme.dart';
import 'add_entry_sheet.dart';
import 'add_food_sheet.dart';
import 'at_table.dart';
import 'compare_sheet.dart' show compareColor;
import 'food_detail/at_table_food_mark.dart';
import 'food_detail/composition_card.dart';
import 'food_detail/section_card.dart';
import 'food_detail/usage_card.dart';

String _foodMacro(BuildContext context, num value) =>
    context.formatNumber(value, decimals: 2, trimZeros: false);

// ── Entry point ───────────────────────────────────────────────────────────────

void showFoodDetailSheet(
  BuildContext context,
  WidgetRef ref,
  Food food,
  String logDate,
) {
  final container = ProviderScope.containerOf(context);
  showModalBottomSheet(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => ProviderScope(
      parent: container,
      child: _FoodDetailSheet(
        food: food,
        logDate: logDate,
        onLog: (quantity) {
          if (!context.mounted) return;
          showAddEntrySheet(context, ref, logDate,
              preselectedFood: food, preselectedQty: quantity);
        },
        onEdit: () {
          if (!context.mounted) return;
          showAddFoodSheet(context, ref, existing: food);
        },
      ),
    ),
  );
}

// ── Main sheet ────────────────────────────────────────────────────────────────

class _FoodDetailSheet extends ConsumerStatefulWidget {
  const _FoodDetailSheet({
    required this.food,
    required this.logDate,
    required this.onLog,
    required this.onEdit,
  });
  final Food food;
  final String logDate;
  final ValueChanged<double> onLog;
  final VoidCallback onEdit;

  @override
  ConsumerState<_FoodDetailSheet> createState() => _FoodDetailSheetState();
}

class _FoodDetailSheetState extends ConsumerState<_FoodDetailSheet> {
  late double _qty;

  @override
  void initState() {
    super.initState();
    _qty = widget.food.unit == 'perServing' ? 1.0 : 100.0;
  }

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final food = widget.food;
    final scaled = food.scaledMacros(_qty);
    final goals = ref.watch(settingsProvider).goalsForDate(widget.logDate);
    final historyAsync = ref.watch(foodEntriesProvider(food.id));

    final atTable = ref.watch(visualStyleProvider) == VisualStyle.atTable;

    void logFood() {
      Navigator.pop(context);
      widget.onLog(_qty);
    }

    final portion = _GoalContributionCard(
      food: food,
      scaled: scaled,
      qty: _qty,
      goals: goals,
      atTable: atTable,
      onQtyChanged: (value) => setState(() => _qty = value),
    );
    final composition = CompositionCard(food: food, atTable: atTable);
    final recipe = <Widget>[
      if (food.isRecipe) ...[
        const SizedBox(height: 12),
        _IngredientsCard(food: food, atTable: atTable),
        if (food.instructions?.isNotEmpty ?? false) ...[
          const SizedBox(height: 12),
          _InstructionsCard(instructions: food.instructions!, atTable: atTable),
        ],
      ],
    ];
    final history = historyAsync.when(
      loading: () => const SizedBox(
        height: 80,
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      ),
      error: (_, __) => const SizedBox.shrink(),
      data: (entries) =>
          UsageCard(entries: entries, food: food, atTable: atTable),
    );

    return DraggableScrollableSheet(
      initialChildSize: 0.88,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      expand: false,
      builder: (_, scrollController) => Container(
        decoration: BoxDecoration(
          color: cs.bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            // Drag handle
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 8),
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: cs.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Expanded(
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                children: [
                  if (atTable) ...[
                    _AtTableFoodHeader(
                      food: food,
                      onClose: () => Navigator.pop(context),
                      onEdit: () {
                        Navigator.pop(context);
                        widget.onEdit();
                      },
                    ),
                    const SizedBox(height: 12),
                    portion,
                    ...recipe,
                    const SizedBox(height: 12),
                    composition,
                  ] else ...[
                    _buildHeader(context, cs, food),
                    const SizedBox(height: 16),
                    composition,
                    ...recipe,
                    const SizedBox(height: 12),
                    portion,
                  ],
                  const SizedBox(height: 12),
                  history,
                  if (!atTable) ...[
                    const SizedBox(height: 20),
                    _CompareButton(food: food),
                    const SizedBox(height: 8),
                    ElevatedButton(
                      onPressed: logFood,
                      child: Text(context.l10n.logThisFood),
                    ),
                  ],
                ],
              ),
            ),
            if (atTable)
              DecoratedBox(
                decoration: BoxDecoration(
                  color: cs.card,
                  border: Border(top: BorderSide(color: cs.border)),
                ),
                child: SafeArea(
                  top: false,
                  minimum: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: LayoutBuilder(builder: (context, constraints) {
                    final logButton = FilledButton.icon(
                      onPressed: logFood,
                      icon: const Icon(Icons.add, size: 19),
                      label: Text(food.isRecipe
                          ? context.l10n.logRecipe
                          : context.l10n.logThisFood),
                    );
                    if (constraints.maxWidth < 340 ||
                        MediaQuery.textScalerOf(context).scale(14) > 17) {
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [_CompareButton(food: food), logButton],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: _CompareButton(food: food)),
                        const SizedBox(width: 8),
                        Expanded(child: logButton),
                      ],
                    );
                  }),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, AppColorScheme cs, Food food) {
    final emoji = categoryEmojis[food.category] ?? '🍽️';
    final unitLabel =
        food.unit == 'per100g' ? context.l10n.per100G : context.l10n.perServing;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(emoji, style: const TextStyle(fontSize: 36)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Text(
                      foodName(context, food),
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w700),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (food.isRecipe) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.carbs.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        context.l10n.recipe,
                        style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: AppColors.carbs),
                      ),
                    ),
                  ],
                ],
              ),
              if (food.brand != null && food.brand!.isNotEmpty)
                Text(
                  food.brand!,
                  style: TextStyle(fontSize: 13, color: cs.textMuted),
                ),
              const SizedBox(height: 2),
              Text(
                '${_foodMacro(context, food.kcal)} kcal · $unitLabel',
                style: TextStyle(fontSize: 13, color: cs.textMuted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AtTableFoodHeader extends StatelessWidget {
  const _AtTableFoodHeader({
    required this.food,
    required this.onClose,
    required this.onEdit,
  });

  final Food food;
  final VoidCallback onClose;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final colors = AppColorScheme.of(context);
    final category = food.isRecipe
        ? context.l10n.recipe
        : localizedCategoryLabels(context)[food.category] ?? context.l10n.food;
    final unit =
        food.unit == 'per100g' ? context.l10n.per100G : context.l10n.perServing;
    final brand = food.brand?.trim();
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(15, 8, 12, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AtTableFoodMark(category: food.category, size: 43),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    category,
                    style: TextStyle(
                        color: colors.kcalColor, fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  onPressed: onEdit,
                  tooltip: food.isRecipe
                      ? context.l10n.editRecipe2
                      : context.l10n.editFood2,
                  icon: const Icon(Icons.edit_outlined, size: 20),
                ),
                IconButton(
                  onPressed: onClose,
                  tooltip: context.l10n.closeDetails,
                  icon: const Icon(Icons.close, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(foodName(context, food), style: AtTable.display(context, 44)),
            if (brand != null && brand.isNotEmpty) ...[
              const SizedBox(height: 5),
              Text(brand, style: TextStyle(color: colors.textMuted)),
            ],
            const SizedBox(height: 9),
            Text(
              '${_foodMacro(context, food.kcal)} kcal $unit',
              style: TextStyle(
                  color: colors.kcalColor, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Recipe: Ingredients ───────────────────────────────────────────────────────

class _IngredientsCard extends ConsumerWidget {
  const _IngredientsCard({required this.food, required this.atTable});
  final Food food;
  final bool atTable;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = AppColorScheme.of(context);
    final allFoods = ref.watch(foodListProvider);

    final rows = food.components.map((ing) {
      final f = allFoods.where((x) => x.id == ing.foodId).firstOrNull;
      final name = (f == null ? null : foodDisplayName(context, f)) ??
          context.l10n.unknownFood;
      final label = f?.unit == 'perServing'
          ? '${context.formatNumber(ing.quantity / (f!.servingSize ?? 1.0))} ${context.l10n.srv}'
          : '${ing.quantity.round()} g';
      return (name: name, label: label);
    }).toList();

    return SectionCard(
      title: context.l10n.ingredientsValue((rows.length).toString()),
      atTable: atTable,
      child: Column(
        children: rows.asMap().entries.map((e) {
          final isLast = e.key == rows.length - 1;
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: cs.textMuted,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        e.value.name,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                    Text(
                      e.value.label,
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: cs.textMuted),
                    ),
                  ],
                ),
              ),
              if (!isLast) Divider(height: 1, color: cs.border),
            ],
          );
        }).toList(),
      ),
    );
  }
}

// ── Recipe: Instructions ──────────────────────────────────────────────────────

class _InstructionsCard extends StatelessWidget {
  const _InstructionsCard({required this.instructions, required this.atTable});
  final String instructions;
  final bool atTable;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    return SectionCard(
      title: context.l10n.instructions,
      atTable: atTable,
      child: Text(
        instructions,
        style: TextStyle(fontSize: 13, height: 1.55, color: cs.textPrimary),
      ),
    );
  }
}

// ── Goal contribution ─────────────────────────────────────────────────────────

class _GoalContributionCard extends StatelessWidget {
  const _GoalContributionCard({
    required this.food,
    required this.scaled,
    required this.qty,
    required this.goals,
    required this.atTable,
    required this.onQtyChanged,
  });
  final Food food;
  final MacroValues scaled;
  final double qty;
  final MacroGoals goals;
  final bool atTable;
  final ValueChanged<double> onQtyChanged;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final isPer100g = food.unit == 'per100g';
    final sliderMin = isPer100g ? 10.0 : 0.25;
    final sliderMax = isPer100g ? 600.0 : 6.0;
    // steps of 5 g or 0.25 srv
    final divisions = isPer100g ? 118 : 23;
    final qtyLabel = isPer100g
        ? '${qty.round()} g'
        : '${context.formatNumber(qty, decimals: 2)} ${context.l10n.srv}';

    return SectionCard(
      title:
          atTable ? context.l10n.portionGoals : context.l10n.goalContribution,
      atTable: atTable,
      child: Column(
        children: [
          Row(
            children: [
              Text(atTable ? context.l10n.portion : context.l10n.qty,
                  style: TextStyle(fontSize: 12, color: cs.textMuted)),
              Expanded(
                child: Slider(
                  value: qty,
                  min: sliderMin,
                  max: sliderMax,
                  divisions: divisions,
                  onChanged: onQtyChanged,
                  activeColor: cs.kcalColor,
                  inactiveColor: cs.border,
                ),
              ),
              SizedBox(
                width: 64,
                child: Text(
                  qtyLabel,
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w600),
                  textAlign: TextAlign.right,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _GoalBar(
              label: 'Kcal',
              actual: scaled.kcal,
              goal: goals.kcal,
              color: cs.kcalColor,
              unit: 'kcal'),
          const SizedBox(height: 12),
          _GoalBar(
              label: context.l10n.protein,
              actual: scaled.protein,
              goal: goals.protein,
              color: cs.proteinColor,
              unit: 'g'),
          const SizedBox(height: 12),
          _GoalBar(
              label: context.l10n.carbs,
              actual: scaled.carbs,
              goal: goals.carbs,
              color: cs.carbsColor,
              unit: 'g'),
          const SizedBox(height: 12),
          _GoalBar(
              label: context.l10n.fat,
              actual: scaled.fat,
              goal: goals.fat,
              color: cs.fatColor,
              unit: 'g'),
        ],
      ),
    );
  }
}

class _GoalBar extends StatelessWidget {
  const _GoalBar({
    required this.label,
    required this.actual,
    required this.goal,
    required this.color,
    required this.unit,
  });
  final String label, unit;
  final double actual, goal;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final pct = goal > 0 ? (actual / goal).clamp(0.0, 1.0) : 0.0;
    final pctStr = goal > 0 ? '${(actual / goal * 100).round()}%' : '—';
    final isOver = goal > 0 && actual > goal;
    final barColor = isOver ? AppColors.danger : color;

    return Column(
      children: [
        Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration:
                  BoxDecoration(color: barColor, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(label, style: TextStyle(fontSize: 12, color: cs.textMuted)),
            const SizedBox(width: 8),
            Expanded(
              child: Wrap(
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 5,
                runSpacing: 3,
                children: [
                  Text(
                    '${_foodMacro(context, actual)} $unit',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: barColor),
                  ),
                  Text(
                    context.l10n.valueOfGoal((pctStr).toString()),
                    style: TextStyle(fontSize: 11, color: cs.textMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        LayoutBuilder(builder: (ctx, box) {
          return Stack(
            children: [
              Container(
                height: 6,
                decoration: BoxDecoration(
                  color: cs.border,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              Container(
                height: 6,
                width: box.maxWidth * pct,
                decoration: BoxDecoration(
                  color: barColor,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ],
          );
        }),
      ],
    );
  }
}

// ── Compare button (reads compare state, shows slot colour when active) ────────

class _CompareButton extends ConsumerWidget {
  const _CompareButton({required this.food});
  final Food food;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final foods = ref.watch(compareProvider);
    final idx = foods.indexWhere((f) => f.id == food.id);
    final inCompare = idx >= 0;
    final isFull = foods.length >= CompareNotifier.maxFoods && !inCompare;
    final slotColor =
        inCompare ? compareColor(AppColorScheme.of(context), idx) : null;

    return OutlinedButton.icon(
      icon: Icon(
        inCompare ? Icons.check_circle_outline : Icons.compare_arrows_rounded,
        size: 18,
        color: slotColor,
      ),
      label: Text(
        inCompare
            ? context.l10n.inComparisonValueValue((foods.length).toString(),
                (CompareNotifier.maxFoods).toString())
            : isFull
                ? context.l10n.compareFullValueValue(
                    (CompareNotifier.maxFoods).toString(),
                    (CompareNotifier.maxFoods).toString())
                : context.l10n.addToCompare,
        style: TextStyle(color: slotColor),
      ),
      onPressed:
          isFull ? null : () => ref.read(compareProvider.notifier).toggle(food),
      style: slotColor != null
          ? OutlinedButton.styleFrom(
              side: BorderSide(color: slotColor.withValues(alpha: 0.6)),
            )
          : null,
    );
  }
}

// UsageCard, ScatterPlot, MealDistribution live in food_detail/usage_card.dart

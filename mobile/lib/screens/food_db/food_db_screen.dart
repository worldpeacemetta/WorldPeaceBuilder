import '../../l10n/food_localization.dart';
import '../../l10n/localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_brand.dart';
import '../../core/constants.dart';
import '../../core/utils.dart';
import '../../models/food.dart';
import '../../providers/compare_provider.dart';
import '../../providers/date_provider.dart';
import '../../providers/entries_provider.dart';
import '../../providers/foods_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/visual_style_provider.dart';
import '../../theme.dart';
import '../../widgets/at_table.dart';
import '../../widgets/at_table_commit_button.dart';
import '../../widgets/at_table_swipe_actions.dart';
import '../../widgets/add_entry_sheet.dart';
import '../../widgets/add_food_sheet.dart';
import '../../widgets/barcode_scanner_sheet.dart';
import '../../widgets/compare_sheet.dart';
import '../../widgets/food_detail_sheet.dart';
import '../../widgets/food_detail/at_table_food_mark.dart';

// ---------------------------------------------------------------------------
// Screen
// ---------------------------------------------------------------------------
class FoodDbScreen extends ConsumerStatefulWidget {
  const FoodDbScreen({super.key});

  @override
  ConsumerState<FoodDbScreen> createState() => _FoodDbScreenState();
}

class _FoodDbScreenState extends ConsumerState<FoodDbScreen> {
  String _search = '';
  String? _categoryFilter;
  bool _showSearch = false;
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _scan(BuildContext context) async {
    final result = await showBarcodeScannerSheet(context);
    if (result == null || !context.mounted) return;
    showAddFoodSheet(context, ref, scannedData: result);
  }

  List<Food> _filterFoods(List<Food> foods) {
    final query = _search.toLowerCase();
    return foods.where((food) {
      final matchSearch =
          foodName(context, food).toLowerCase().contains(query) ||
              (food.brand?.toLowerCase().contains(query) ?? false);
      final matchCategory =
          _categoryFilter == null || food.category == _categoryFilter;
      return matchSearch && matchCategory;
    }).toList();
  }

  void _refresh() => ref.read(foodsProvider.notifier).fetch();

  @override
  Widget build(BuildContext context) {
    final logDate = todayISO();
    final totals = ref.watch(macroTotalsProvider(logDate));
    final goals = ref.watch(settingsProvider).goalsForDate(logDate);
    final foodsAsync = ref.watch(foodsProvider);

    if (ref.watch(visualStyleProvider) == VisualStyle.atTable) {
      return Theme(
        data: AtTable.theme(Theme.of(context)),
        child: Builder(
          builder: (context) => _buildPantry(
            context,
            foodsAsync,
            logDate,
            totals,
            goals,
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.foodDatabase),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_outlined),
            onPressed: _refresh,
          ),
        ],
      ),
      body: Column(
        children: [
          // ── Four-macro pill bar ──────────────────────────────────────────
          _FourMacroBar(totals: totals, goals: goals),

          // ── Action bar ────────────────────────────────────────────────────
          if (_showSearch)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      autofocus: true,
                      decoration: InputDecoration(
                        hintText: context.l10n.searchFoods,
                        prefixIcon: const Icon(Icons.search, size: 20),
                        suffixIcon: _search.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 18),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  setState(() => _search = '');
                                },
                              )
                            : null,
                      ),
                      onChanged: (v) => setState(() => _search = v),
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(() {
                      _showSearch = false;
                      _search = '';
                      _searchCtrl.clear();
                    }),
                    child: Text(context.l10n.cancel),
                  ),
                ],
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                children: [
                  Expanded(
                    child: _ActionBtn(
                      icon: Icons.qr_code_scanner_outlined,
                      label: context.l10n.scan,
                      onTap: () => _scan(context),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ActionBtn(
                      icon: Icons.add_rounded,
                      label: context.l10n.newFood,
                      onTap: () => showAddFoodSheet(context, ref),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ActionBtn(
                      icon: Icons.search,
                      label: context.l10n.search,
                      onTap: () => setState(() => _showSearch = true),
                    ),
                  ),
                ],
              ),
            ),

          // ── Category chips ────────────────────────────────────────────────
          SizedBox(
            height: 46,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              children: [
                _CategoryChip(
                  label: context.l10n.all,
                  selected: _categoryFilter == null,
                  onTap: () => setState(() => _categoryFilter = null),
                ),
                ...foodCategories.map((cat) => _CategoryChip(
                      label:
                          '${categoryEmojis[cat] ?? ''} ${localizedCategoryLabels(context)[cat] ?? cat}',
                      selected: _categoryFilter == cat,
                      onTap: () => setState(() => _categoryFilter =
                          _categoryFilter == cat ? null : cat),
                    )),
              ],
            ),
          ),

          const Divider(height: 1),

          // ── Food list ─────────────────────────────────────────────────────
          Expanded(
            child: foodsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline,
                        color: AppColors.danger, size: 40),
                    const SizedBox(height: 8),
                    Text('$e',
                        style: TextStyle(
                            color: AppColorScheme.of(context).textMuted,
                            fontSize: 13)),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: _refresh,
                      child: Text(context.l10n.retry),
                    ),
                  ],
                ),
              ),
              data: (foods) {
                final filtered = _filterFoods(foods);

                if (filtered.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.no_food_outlined,
                            size: 48,
                            color: AppColorScheme.of(context).textMuted),
                        const SizedBox(height: 10),
                        Text(
                          foods.isEmpty
                              ? context.l10n.noFoodsYetTapNewFoodToAdd
                              : _search.isNotEmpty
                                  ? context.l10n
                                      .noResultsForValue((_search).toString())
                                  : context.l10n.noFoodsInValue(
                                      (localizedCategoryLabels(
                                                  context)[_categoryFilter] ??
                                              _categoryFilter)
                                          .toString()),
                          style: TextStyle(
                              color: AppColorScheme.of(context).textMuted,
                              fontSize: 14),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.only(bottom: 100),
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) =>
                      const Divider(height: 1, indent: 64),
                  itemBuilder: (ctx, i) => _FoodTile(
                      key: ValueKey(filtered[i].id),
                      food: filtered[i],
                      logDate: logDate),
                );
              },
            ),
          ),
          // ── Compare bar (slides in when ≥1 food is queued) ───────────────
          const CompareBar(),
        ],
      ),
    );
  }

  Widget _buildPantry(
    BuildContext context,
    AsyncValue<List<Food>> foods,
    String logDate,
    MacroValues totals,
    MacroGoals goals,
  ) {
    final colors = AppColorScheme.of(context);
    final recipes = _categoryFilter == 'homeRecipe';
    final filtered = foods.valueOrNull == null
        ? const <Food>[]
        : _filterFoods(foods.valueOrNull!);

    return Scaffold(
      appBar: AppBar(
        title: Text(appName, style: AtTable.display(context, 28)),
        titleSpacing: 20,
        actions: [
          IconButton(
            tooltip: context.l10n.refreshPantry,
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_outlined, size: 20),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: CustomScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              key: const PageStorageKey('at-table-pantry-scroll'),
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(context.l10n.myPantry,
                            style: AtTable.display(context, 54)),
                        const SizedBox(height: 17),
                        TextField(
                          controller: _searchCtrl,
                          textInputAction: TextInputAction.search,
                          decoration: InputDecoration(
                            hintText: context.l10n.searchFoodsAndRecipes,
                            prefixIcon: const Icon(Icons.search),
                            suffixIcon: _search.isEmpty
                                ? null
                                : IconButton(
                                    tooltip: context.l10n.clearSearch,
                                    onPressed: () {
                                      _searchCtrl.clear();
                                      setState(() => _search = '');
                                    },
                                    icon: const Icon(Icons.close, size: 19),
                                  ),
                          ),
                          onChanged: (value) => setState(() => _search = value),
                          onSubmitted: (_) => FocusScope.of(context).unfocus(),
                        ),
                        const SizedBox(height: 9),
                        Wrap(
                          spacing: 8,
                          runSpacing: 5,
                          children: [
                            FilledButton.icon(
                              onPressed: () => showAddFoodSheet(
                                context,
                                ref,
                                startWithRecipe: recipes,
                              ),
                              icon: const Icon(Icons.add, size: 19),
                              label: Text(recipes
                                  ? context.l10n.newRecipe
                                  : context.l10n.newFood2),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => _scan(context),
                              icon: const Icon(Icons.qr_code_scanner, size: 19),
                              label: Text(context.l10n.scanBarcode),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        _PantryTotals(totals: totals, goals: goals),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 49,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      key: const PageStorageKey('at-table-pantry-categories'),
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      children: [
                        _pantryFilter(context, context.l10n.all, null),
                        _pantryFilter(
                            context, context.l10n.recipes, 'homeRecipe'),
                        for (final category in foodCategories)
                          if (category != 'homeRecipe')
                            _pantryFilter(
                              context,
                              localizedCategoryLabels(context)[category] ??
                                  category,
                              category,
                            ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 7, 20, 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Text(
                            recipes
                                ? context.l10n.recipes
                                : context.l10n.foodsRecipes,
                            style: AtTable.display(context, 33),
                          ),
                        ),
                        if (foods.hasValue)
                          Text(
                            context.l10n.itemCount(filtered.length),
                            style: TextStyle(color: colors.textMuted),
                          ),
                      ],
                    ),
                  ),
                ),
                foods.when(
                  loading: () => const SliverToBoxAdapter(
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (_, __) => SliverToBoxAdapter(
                    child: Center(
                      child: TextButton(
                        onPressed: _refresh,
                        child: Text(context.l10n.couldNotLoadYourPantryRetry),
                      ),
                    ),
                  ),
                  data: (list) {
                    if (filtered.isEmpty) {
                      return SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 26),
                          child: Text(
                            list.isEmpty
                                ? context
                                    .l10n.addYourFirstFoodOrRecipeToGetStarted
                                : context.l10n.noMatchesInThisView,
                            style: TextStyle(color: colors.textMuted),
                          ),
                        ),
                      );
                    }
                    return SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                      sliver: SliverList.separated(
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, index) {
                          final food = filtered[index];
                          return _FoodTile(
                            key: ValueKey(food.id),
                            food: food,
                            logDate: logDate,
                            atTable: true,
                          );
                        },
                      ),
                    );
                  },
                ),
                if (ref.watch(compareProvider).isEmpty)
                  SliverToBoxAdapter(
                    child:
                        SizedBox(height: MediaQuery.paddingOf(context).bottom),
                  ),
              ],
            ),
          ),
          const CompareBar(),
        ],
      ),
    );
  }

  Widget _pantryFilter(BuildContext context, String label, String? category) {
    final colors = AppColorScheme.of(context);
    final selected = _categoryFilter == category;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        avatar: category == null
            ? null
            : AtTableFoodMark(category: category, size: 27),
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        selectedColor: colors.kcalColor.withValues(alpha: 0.13),
        backgroundColor: colors.card,
        shape: const StadiumBorder(),
        side: BorderSide(color: selected ? colors.kcalColor : colors.border),
        labelStyle: TextStyle(
          color: selected ? colors.kcalColor : colors.textPrimary,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        ),
        onSelected: (active) =>
            setState(() => _categoryFilter = active ? category : null),
      ),
    );
  }
}

class _PantryTotals extends StatelessWidget {
  const _PantryTotals({required this.totals, required this.goals});

  final MacroValues totals;
  final MacroGoals goals;

  @override
  Widget build(BuildContext context) {
    final colors = AppColorScheme.of(context);
    final values = [
      (
        context.l10n.calories,
        totals.kcal,
        goals.kcal,
        'kcal',
        colors.kcalColor
      ),
      (
        context.l10n.protein,
        totals.protein,
        goals.protein,
        'g',
        colors.proteinColor
      ),
      (context.l10n.carbs, totals.carbs, goals.carbs, 'g', colors.carbsColor),
      (context.l10n.fat, totals.fat, goals.fat, 'g', colors.fatColor),
    ];

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: colors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 11),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.l10n.todaySTotals,
                style: AtTable.display(context, 24)),
            const SizedBox(height: 8),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth < 280 ? 2 : 4;
                return Wrap(
                  runSpacing: 9,
                  children: [
                    for (final (label, actual, target, unit, color) in values)
                      SizedBox(
                        width: (constraints.maxWidth / columns).floorToDouble(),
                        child: Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(label,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: colors.textMuted,
                                  )),
                              Text(
                                '${context.number(actual)} $unit',
                                style: TextStyle(
                                    color: color, fontWeight: FontWeight.w700),
                              ),
                              Text(
                                target > 0
                                    ? context.l10n
                                        .targetAmount(context.number(target))
                                    : context.l10n.noGoal,
                                style: TextStyle(
                                    fontSize: 10, color: colors.textMuted),
                              ),
                              const SizedBox(height: 5),
                              ExcludeSemantics(
                                child: LinearProgressIndicator(
                                  value: safeProgress(actual, target),
                                  color: color,
                                  backgroundColor: colors.border,
                                  minHeight: 4,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Four-macro pill bar — one pill-arc per macro, all in a row
// ---------------------------------------------------------------------------
class _FourMacroBar extends StatelessWidget {
  const _FourMacroBar({required this.totals, required this.goals});
  final MacroValues totals;
  final MacroGoals goals;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Row(
        children: [
          Expanded(
              child: _PillArc(
                  label: 'K',
                  actual: totals.kcal,
                  goal: goals.kcal,
                  unit: 'kcal',
                  color: AppColorScheme.of(context).kcalColor)),
          const SizedBox(width: 8),
          Expanded(
              child: _PillArc(
                  label: 'P',
                  actual: totals.protein,
                  goal: goals.protein,
                  unit: 'g',
                  color: AppColors.protein,
                  isProtein: true)),
          const SizedBox(width: 8),
          Expanded(
              child: _PillArc(
                  label: context.macroInitial('carbs'),
                  actual: totals.carbs,
                  goal: goals.carbs,
                  unit: 'g',
                  color: AppColors.carbs)),
          const SizedBox(width: 8),
          Expanded(
              child: _PillArc(
                  label: context.macroInitial('fat'),
                  actual: totals.fat,
                  goal: goals.fat,
                  unit: 'g',
                  color: AppColors.fat)),
        ],
      ),
    );
  }
}

class _PillArc extends StatelessWidget {
  const _PillArc({
    required this.label,
    required this.actual,
    required this.goal,
    required this.unit,
    required this.color,
    this.isProtein = false,
  });
  final String label, unit;
  final double actual, goal;
  final Color color;
  final bool isProtein;

  @override
  Widget build(BuildContext context) {
    final progress = goal > 0 ? (actual / goal).clamp(0.0, 1.0) : 0.0;
    final c = (!isProtein && goal > 0 && actual > goal * 1.05)
        ? AppColors.danger
        : color;
    final cs = AppColorScheme.of(context);
    return CustomPaint(
      painter:
          _PillArcPainter(progress: progress, color: c, borderColor: cs.border),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(label,
                style: TextStyle(
                    fontSize: 9,
                    color: c,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5)),
            const SizedBox(height: 2),
            Text(actual.round().toString(),
                style: TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w700, color: c)),
            Text('/ ${goal.round()} $unit',
                style: TextStyle(fontSize: 9, color: cs.textMuted)),
          ],
        ),
      ),
    );
  }
}

class _PillArcPainter extends CustomPainter {
  const _PillArcPainter(
      {required this.progress, required this.color, required this.borderColor});
  final double progress;
  final Color color;
  final Color borderColor;

  static const _sw = 2.5;
  static const _r = 8.0;

  @override
  void paint(Canvas canvas, Size size) {
    final inset = _sw / 2 + 1;
    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(
          inset, inset, size.width - inset * 2, size.height - inset * 2),
      const Radius.circular(_r),
    );

    // Background border
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = _sw,
    );

    // Progress arc traced along the pill border
    if (progress > 0) {
      final path = Path()..addRRect(rrect);
      final m = path.computeMetrics().first;
      canvas.drawPath(
        m.extractPath(0, m.length * progress),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = _sw
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_PillArcPainter old) =>
      old.progress != progress ||
      old.color != color ||
      old.borderColor != borderColor;
}

// ---------------------------------------------------------------------------
// Action bar button
// ---------------------------------------------------------------------------
class _ActionBtn extends StatelessWidget {
  const _ActionBtn(
      {required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: cs.card,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: cs.border),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: cs.textPrimary),
            const SizedBox(height: 3),
            Text(label, style: TextStyle(fontSize: 11, color: cs.textMuted)),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Category filter chip
// ---------------------------------------------------------------------------
class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: FilterChip(
        label: Text(label, style: const TextStyle(fontSize: 12)),
        selected: selected,
        onSelected: (_) => onTap(),
        padding: const EdgeInsets.symmetric(horizontal: 4),
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Food tile — emoji left, + quick-log right, swipe edit/delete
// ---------------------------------------------------------------------------
class _FoodTile extends ConsumerStatefulWidget {
  const _FoodTile(
      {super.key,
      required this.food,
      required this.logDate,
      this.atTable = false});
  final Food food;
  final String logDate;
  final bool atTable;

  @override
  ConsumerState<_FoodTile> createState() => _FoodTileState();
}

class _FoodTileState extends ConsumerState<_FoodTile>
    with SingleTickerProviderStateMixin {
  static const _revealWidth = 144.0;
  late final AnimationController _ctrl;
  late final Animation<double> _slideAnim;
  bool _open = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 220));
    _slideAnim = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _toggle() {
    _open ? _ctrl.reverse() : _ctrl.forward();
    _open = !_open;
  }

  void _close() {
    if (_open) {
      _ctrl.reverse();
      _open = false;
    }
  }

  Future<void> _delete() async {
    _close();
    if (widget.atTable) {
      final food = widget.food;
      final notifier = ref.read(foodsProvider.notifier);
      await showDialog<void>(
        context: context,
        builder: (_) => _AtTableDeleteDialog(
          food: food,
          onDelete: () => notifier.deleteFood(food.id),
        ),
      );
      return;
    }
    final confirm = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(context.l10n.deleteFood),
        content: Text(context.l10n.removeValueFromYourDatabase(
            (foodName(context, widget.food)).toString())),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: Text(context.l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(d, true),
            child: Text(context.l10n.delete,
                style: const TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
    if (confirm == true && mounted) {
      await ref.read(foodsProvider.notifier).deleteFood(widget.food.id);
    }
  }

  void _edit() {
    _close();
    showAddFoodSheet(context, ref, existing: widget.food);
  }

  void _quickLog() {
    setAllDates(ref, widget.logDate);
    showAddEntrySheet(context, ref, widget.logDate,
        preselectedFood: widget.food);
  }

  Widget _pantryTile(AppColorScheme colors) {
    final food = widget.food;
    final brand = food.brand?.trim();
    final unit =
        food.unit == 'per100g' ? context.l10n.per100G : context.l10n.perServing;
    final subtitle = [
      if (brand != null && brand.isNotEmpty) brand,
      if (food.isRecipe) context.l10n.recipe,
      unit,
    ].join(' · ');
    return Container(
      color: colors.card,
      padding: const EdgeInsets.fromLTRB(10, 11, 0, 11),
      child: Row(
        children: [
          AtTableFoodMark(category: food.category),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  foodName(context, food),
                  style: AtTable.display(context, 25),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(subtitle,
                    style: TextStyle(fontSize: 11, color: colors.textMuted)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Text('${context.number(food.kcal)} kcal',
                        style: TextStyle(
                            color: colors.kcalColor,
                            fontSize: 11,
                            fontWeight: FontWeight.w700)),
                    Text(
                      'P ${context.number(food.protein)}g · ${context.macroInitial('carbs')} ${context.number(food.carbs)}g · ${context.macroInitial('fat')} ${context.number(food.fat)}g',
                      style: TextStyle(fontSize: 11, color: colors.textMuted),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                _MacroRatioBar(
                    protein: food.protein, carbs: food.carbs, fat: food.fat),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    return Container(
      clipBehavior: widget.atTable ? Clip.antiAlias : Clip.none,
      decoration: BoxDecoration(
        color: cs.card,
        border: widget.atTable ? Border.all(color: cs.border) : null,
        borderRadius: widget.atTable ? BorderRadius.circular(15) : null,
      ),
      child: Row(
        children: [
          // ── Swipeable tile area ─────────────────────────────────────────
          Expanded(
            child: GestureDetector(
              onHorizontalDragUpdate: (d) {
                if (d.delta.dx < -4 && !_open) _toggle();
                if (d.delta.dx > 4 && _open) _toggle();
              },
              onTap: () {
                if (_open) {
                  _close();
                } else {
                  showFoodDetailSheet(
                      context, ref, widget.food, widget.logDate);
                }
              },
              child: AnimatedBuilder(
                animation: _slideAnim,
                builder: (_, __) {
                  final offset = -_revealWidth * _slideAnim.value;
                  return Stack(
                    children: [
                      if (widget.atTable && _slideAnim.value > 0)
                        Positioned(
                          right: 0,
                          top: 0,
                          bottom: 0,
                          width: _revealWidth,
                          child: IgnorePointer(
                            ignoring: !_slideAnim.isCompleted,
                            child: ExcludeSemantics(
                              excluding: !_slideAnim.isCompleted,
                              child: Opacity(
                                opacity: _slideAnim.value,
                                child: AtTableSwipeActions(
                                  onEdit: _edit,
                                  onDelete: _delete,
                                ),
                              ),
                            ),
                          ),
                        )
                      else if (!widget.atTable)
                        Positioned(
                          right: 0,
                          top: 0,
                          bottom: 0,
                          child: _MorphButtons(
                            progress: _slideAnim.value,
                            onEdit: _edit,
                            onDelete: _delete,
                          ),
                        ),
                      // Tile content (slides left)
                      Transform.translate(
                        offset: Offset(offset, 0),
                        child: widget.atTable
                            ? _pantryTile(cs)
                            : Container(
                                color: cs.card,
                                child: ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 4),
                                  // Category emoji on the LEFT
                                  leading: Text(
                                    categoryEmojis[widget.food.category] ??
                                        '🍽️',
                                    style: const TextStyle(fontSize: 22),
                                  ),
                                  title: Text(
                                    foodDisplayName(context, widget.food),
                                    style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  subtitle: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${widget.food.kcal.round()} kcal · P ${widget.food.protein.round()}g · ${context.macroInitial('carbs')} ${widget.food.carbs.round()}g · ${context.macroInitial('fat')} ${widget.food.fat.round()}g'
                                        '  ·  per ${widget.food.unit == 'per100g' ? '100 g' : context.l10n.serving}',
                                        style: TextStyle(
                                            fontSize: 12, color: cs.textMuted),
                                      ),
                                      const SizedBox(height: 6),
                                      _MacroRatioBar(
                                        protein: widget.food.protein,
                                        carbs: widget.food.carbs,
                                        fat: widget.food.fat,
                                      ),
                                      const SizedBox(height: 2),
                                    ],
                                  ),
                                ),
                              ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),

          // ── Quick-log + button (always visible) ─────────────────────────
          if (widget.atTable)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5),
              child: IconButton(
                tooltip: context.l10n
                    .logValue((foodName(context, widget.food)).toString()),
                onPressed: _quickLog,
                color: cs.kcalColor,
                icon: const Icon(Icons.add_circle_outline, size: 23),
              ),
            )
          else
            GestureDetector(
              onTap: _quickLog,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 16),
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: cs.border,
                  ),
                  child: Icon(Icons.add, size: 18, color: cs.textPrimary),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AtTableDeleteDialog extends StatefulWidget {
  const _AtTableDeleteDialog({required this.food, required this.onDelete});

  final Food food;
  final Future<bool> Function() onDelete;

  @override
  State<_AtTableDeleteDialog> createState() => _AtTableDeleteDialogState();
}

class _AtTableDeleteDialogState extends State<_AtTableDeleteDialog> {
  bool _deleting = false;
  bool _confirmed = false;
  bool _failed = false;

  Future<void> _delete() async {
    if (_deleting) return;
    setState(() {
      _deleting = true;
      _failed = false;
    });
    final deleted = await widget.onDelete();
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    if (!deleted) {
      setState(() {
        _deleting = false;
        _failed = true;
      });
      return;
    }

    setState(() => _confirmed = true);
    await Future<void>.delayed(atTableConfirmationDuration);
    if (mounted && ModalRoute.of(context)?.isCurrent == true) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColorScheme.of(context);
    final food = widget.food;
    return PopScope(
      canPop: !_deleting,
      child: AlertDialog(
        scrollable: true,
        backgroundColor: colors.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: colors.border),
        ),
        titlePadding: const EdgeInsets.fromLTRB(22, 20, 22, 8),
        contentPadding: const EdgeInsets.fromLTRB(22, 0, 22, 16),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Color.alphaBlend(
                  colors.kcalColor.withValues(alpha: .12),
                  colors.card,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.delete_outline,
                size: 21,
                color: colors.kcalColor,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              food.isRecipe
                  ? context.l10n.deleteRecipe
                  : context.l10n.deleteFood,
              style: AtTable.display(context, 32),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.l10n.removeValueFromYourPantry(
                  (foodName(context, food)).toString()),
              style: TextStyle(color: colors.textMuted),
            ),
            if (_failed) ...[
              const SizedBox(height: 8),
              Text(
                context.l10n.couldNotConfirmTheDeletionTryAgain,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
        actions: [
          OutlinedButton(
            onPressed: _deleting ? null : () => Navigator.pop(context),
            child: Text(context.l10n.cancel),
          ),
          AtTableCommitButton(
            label: context.l10n.delete,
            progressLabel: context.l10n.deleting,
            confirmationLabel: context.l10n.deleted,
            saving: _deleting,
            confirmed: _confirmed,
            onPressed: _delete,
          ),
        ],
      ),
    );
  }
}

// ── Morph buttons (circle → rectangle) ───────────────────────────────────────

class _MorphButtons extends StatelessWidget {
  const _MorphButtons({
    required this.progress,
    required this.onEdit,
    required this.onDelete,
  });

  final double progress;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  static double _lerp(double a, double b, double t) => a + (b - a) * t;

  @override
  Widget build(BuildContext context) {
    const fullW = 72.0;
    const circleD = 44.0;
    final btnW = _lerp(circleD, fullW, progress);
    final radius = _lerp(circleD / 2, 5.0, progress);
    final labelOpacity = ((progress - 0.6) / 0.4).clamp(0.0, 1.0);
    final pad = _lerp(8.0, 0.0, progress);

    return Opacity(
      opacity: progress.clamp(0.0, 1.0),
      child: Padding(
        padding: EdgeInsets.all(pad),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _MorphBtn(
              width: btnW,
              radius: radius,
              color: AppColors.protein,
              icon: Icons.edit_outlined,
              label: context.l10n.edit,
              labelOpacity: labelOpacity,
              onTap: onEdit,
            ),
            SizedBox(width: _lerp(6.0, 0.0, progress)),
            _MorphBtn(
              width: btnW,
              radius: radius,
              color: AppColors.danger,
              icon: Icons.delete_outline,
              label: context.l10n.delete,
              labelOpacity: labelOpacity,
              onTap: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}

class _MorphBtn extends StatelessWidget {
  const _MorphBtn({
    required this.width,
    required this.radius,
    required this.color,
    required this.icon,
    required this.label,
    required this.labelOpacity,
    required this.onTap,
  });

  final double width, radius, labelOpacity;
  final Color color;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: width,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(radius),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: Colors.white, size: 20),
            if (labelOpacity > 0) ...[
              const SizedBox(height: 3),
              Opacity(
                opacity: labelOpacity,
                child: Text(
                  label,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ── Macro ratio bar ───────────────────────────────────────────────────────────

class _MacroRatioBar extends StatelessWidget {
  const _MacroRatioBar({
    required this.protein,
    required this.carbs,
    required this.fat,
  });

  final double protein;
  final double carbs;
  final double fat;

  @override
  Widget build(BuildContext context) {
    final proteinKcal = protein * 4;
    final carbsKcal = carbs * 4;
    final fatKcal = fat * 9;
    final total = proteinKcal + carbsKcal + fatKcal;

    if (total <= 0) return const SizedBox.shrink();

    return Container(
      height: 4,
      child: CustomPaint(
        painter: _MacroBarPainter(
          colors: AppColorScheme.of(context),
          carbsFraction: carbsKcal / total,
          fatFraction: fatKcal / total,
          proteinFraction: proteinKcal / total,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _MacroBarPainter extends CustomPainter {
  const _MacroBarPainter({
    required this.colors,
    required this.carbsFraction,
    required this.fatFraction,
    required this.proteinFraction,
  });

  final AppColorScheme colors;
  final double carbsFraction;
  final double fatFraction;
  final double proteinFraction;

  @override
  void paint(Canvas canvas, Size size) {
    final barWidth = size.width * 0.5;
    final paint = Paint()..isAntiAlias = false;

    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, barWidth, size.height),
        const Radius.circular(2),
      ),
    );

    double x = 0;
    if (carbsFraction > 0) {
      final w = barWidth * carbsFraction;
      canvas.drawRect(Rect.fromLTWH(x, 0, w, size.height),
          paint..color = colors.carbsColor);
      x += w;
    }
    if (fatFraction > 0) {
      final w = barWidth * fatFraction;
      canvas.drawRect(
          Rect.fromLTWH(x, 0, w, size.height), paint..color = colors.fatColor);
      x += w;
    }
    if (proteinFraction > 0) {
      final w = barWidth * proteinFraction;
      canvas.drawRect(Rect.fromLTWH(x, 0, w, size.height),
          paint..color = colors.proteinColor);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(_MacroBarPainter old) =>
      old.colors != colors ||
      old.carbsFraction != carbsFraction ||
      old.fatFraction != fatFraction ||
      old.proteinFraction != proteinFraction;
}

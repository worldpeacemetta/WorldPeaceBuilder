import '../../l10n/food_localization.dart';
import '../../l10n/localization.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../models/entry.dart';
import '../../models/food.dart';
import '../../providers/entries_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/visual_style_provider.dart';
import '../../theme.dart';
import '../../widgets/at_table.dart';
import '../../widgets/at_table_meal_mark.dart';
import '../../widgets/at_table_meal_totals.dart';
import '../../widgets/at_table_swipe_actions.dart';
import '../../widgets/food_detail/at_table_food_mark.dart';
import '../../widgets/add_entry_sheet.dart';
import '../../widgets/macro_progress_card.dart';
import '../../widgets/mode_pill.dart';
import '../daily_log/daily_log_screen.dart';

// ---------------------------------------------------------------------------
// Screen
// ---------------------------------------------------------------------------
class DayDetailScreen extends ConsumerStatefulWidget {
  final String date;
  const DayDetailScreen({super.key, required this.date});

  @override
  ConsumerState<DayDetailScreen> createState() => _DayDetailScreenState();
}

class _DayDetailScreenState extends ConsumerState<DayDetailScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  String _topFoodsMacro = 'kcal';
  static const _pageCount = 4;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final atTable = ref.watch(visualStyleProvider) == VisualStyle.atTable;
    if (atTable) {
      return Theme(
        data: AtTable.theme(Theme.of(context)),
        child: Builder(builder: (context) => _buildDay(context, atTable: true)),
      );
    }
    return _buildDay(context, atTable: false);
  }

  Widget _buildDay(BuildContext context, {required bool atTable}) {
    final entriesAsync = ref.watch(entriesProvider(widget.date));
    final entries = entriesAsync.valueOrNull ?? [];
    final goals = ref.watch(settingsProvider).goalsForDate(widget.date);
    final totals = MacroValues.sum(entries.map((e) => e.macros));

    final entriesByMeal = <String, List<Entry>>{};
    for (final meal in mealOrder) {
      final list = entries.where((e) => e.meal == meal).toList();
      if (list.isNotEmpty) entriesByMeal[meal] = list;
    }

    final cs = AppColorScheme.of(context);
    final charts = SliverToBoxAdapter(
      child: Column(
        children: [
          SizedBox(
            height: 340,
            child: PageView(
              controller: _pageController,
              scrollBehavior: const ScrollBehavior().copyWith(dragDevices: {
                PointerDeviceKind.touch,
                PointerDeviceKind.mouse,
              }),
              onPageChanged: (p) => setState(() => _currentPage = p),
              children: [
                // 1 — Macro breakdown donuts
                MacroProgressCard(
                  totals: totals,
                  goals: goals,
                  atTable: atTable,
                  dateLabel: atTable ? null : context.dateFull(widget.date),
                ),
                // 2 — Meal breakdown (stacked bar + rows)
                _MealBreakdownPanel(entries: entries, atTable: atTable),
                // 3 — Top foods by macro
                _TopFoodsPanel(
                  entries: entries,
                  atTable: atTable,
                  goals: goals,
                  macro: _topFoodsMacro,
                  onMacroChanged: (m) => setState(() => _topFoodsMacro = m),
                ),
                // 4 — Macro split: logged vs target
                _MacroSplitPanel(
                    totals: totals, goals: goals, atTable: atTable),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(_pageCount, (i) {
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == _currentPage ? 14 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: i == _currentPage ? cs.textPrimary : cs.border,
                  borderRadius: BorderRadius.circular(3),
                ),
              );
            }),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          if (atTable)
            SliverAppBar(
              pinned: true,
              title: Text(context.l10n.myJournal,
                  style: AtTable.display(context, 28)),
              actions: [
                IconButton(
                  tooltip: context.l10n.logFoodForThisDay,
                  onPressed: () => showAddEntrySheet(context, ref, widget.date),
                  icon: const Icon(Icons.add),
                ),
              ],
            )
          else
            SliverAppBar(
              pinned: true,
              leading: IconButton(
                icon: Icon(Icons.arrow_back, color: cs.textPrimary),
                onPressed: () => context.pop(),
              ),
              title: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(context.dateFull(widget.date),
                      style: TextStyle(
                          color: cs.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.bold)),
                  const SizedBox(width: 8),
                  ModePill(date: widget.date),
                ],
              ),
              actions: [
                IconButton(
                  icon: Icon(Icons.add_outlined, color: cs.textPrimary),
                  onPressed: () => showAddEntrySheet(context, ref, widget.date),
                ),
              ],
            ),
          if (atTable)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.dateFull(widget.date),
                        style: AtTable.display(context, 46)),
                    const SizedBox(height: 8),
                    ModePill(date: widget.date),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () =>
                          showAddEntrySheet(context, ref, widget.date),
                      icon: const Icon(Icons.add),
                      label: Text(context.l10n.logFood),
                    ),
                  ],
                ),
              ),
            ),
          if (!atTable || entriesAsync.hasValue) charts,
          if (atTable && entriesAsync.isLoading)
            const SliverToBoxAdapter(
              child: Center(child: CircularProgressIndicator()),
            )
          else if (atTable && entriesAsync.hasError)
            SliverToBoxAdapter(
              child: TextButton(
                onPressed: () =>
                    ref.read(entriesProvider(widget.date).notifier).fetch(),
                child: Text(context.l10n.couldNotLoadThisDayRetry),
              ),
            )
          else if (entries.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Center(
                  child: Text(context.l10n.noEntriesForThisDay,
                      style: TextStyle(color: cs.textMuted)),
                ),
              ),
            )
          else
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final meal = mealOrder
                      .where((m) => entriesByMeal.containsKey(m))
                      .toList()[index];
                  final mealEntries = entriesByMeal[meal]!;
                  final mt = MacroValues.sum(mealEntries.map((e) => e.macros));

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ── Meal header ──────────────────────────────────────
                      Container(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                                color: cs.border.withValues(alpha: 0.5)),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                if (atTable) ...[
                                  AtTableMealMark(meal: meal),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      localizedMealLabels(context)[meal] ??
                                          meal,
                                      style: AtTable.display(context, 27),
                                    ),
                                  ),
                                ] else ...[
                                  Text(
                                    '${_mealEmoji(meal)}  ${(localizedMealLabels(context)[meal] ?? meal).toUpperCase()}',
                                    style: TextStyle(
                                      color: cs.textMuted,
                                      fontSize: 11,
                                      letterSpacing: 0.8,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const Spacer(),
                                ],
                                if (atTable)
                                  Text('${context.number(mt.kcal)} kcal',
                                      style: TextStyle(
                                          color: cs.kcalColor,
                                          fontWeight: FontWeight.w700))
                                else
                                  _MealHeaderMacros(macros: mt),
                                IconButton(
                                  tooltip: context.l10n.addToValue(
                                      (localizedMealLabels(context)[meal]!)
                                          .toString()),
                                  onPressed: () => showAddEntrySheet(
                                    context,
                                    ref,
                                    widget.date,
                                    initialMeal: meal,
                                  ),
                                  icon: Icon(Icons.add_rounded,
                                      color: cs.kcalColor),
                                ),
                              ],
                            ),
                            if (atTable)
                              Padding(
                                padding: const EdgeInsets.only(left: 28),
                                child: AtTableMealTotals(macros: mt),
                              ),
                          ],
                        ),
                      ),
                      ...mealEntries.map((entry) => _DetailEntryTile(
                          key: ValueKey(entry.id),
                          entry: entry,
                          date: widget.date,
                          atTable: atTable)),
                      Divider(height: 1, color: cs.border),
                    ],
                  );
                },
                childCount: entriesByMeal.length,
              ),
            ),
        ],
      ),
    );
  }
}

String _mealEmoji(String meal) =>
    const {
      'breakfast': '🌅',
      'lunch': '☀️',
      'dinner': '🌙',
      'snack': '🍎',
      'other': '🍽️',
    }[meal] ??
    '🍽️';

// ---------------------------------------------------------------------------
// Meal header macro summary
// ---------------------------------------------------------------------------
class _MealHeaderMacros extends StatelessWidget {
  const _MealHeaderMacros({required this.macros});
  final MacroValues macros;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _M('K', macros.kcal.round(), AppColorScheme.of(context).kcalColor),
        const SizedBox(width: 6),
        _M('P', macros.protein.round(), AppColors.protein),
        const SizedBox(width: 6),
        _M(context.macroInitial('carbs'), macros.carbs.round(),
            AppColors.carbs),
        const SizedBox(width: 6),
        _M(context.macroInitial('fat'), macros.fat.round(), AppColors.fat),
      ],
    );
  }

  Widget _M(String label, int value, Color color) => Text(
        '$label$value',
        style:
            TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: color),
      );
}

// ---------------------------------------------------------------------------
// Chart 2 — Meal breakdown: stacked bar + compact rows
// ---------------------------------------------------------------------------
Map<String, Color> _mealColorsFor(BuildContext ctx) => {
      'breakfast': const Color(0xFFFFB347),
      'lunch': AppColors.protein,
      'dinner': AppColorScheme.of(ctx).kcalColor,
      'snack': AppColors.carbs,
      'other': AppColors.fat,
    };

class _MealBreakdownPanel extends StatefulWidget {
  const _MealBreakdownPanel({required this.entries, required this.atTable});
  final List<Entry> entries;
  final bool atTable;

  @override
  State<_MealBreakdownPanel> createState() => _MealBreakdownPanelState();
}

class _MealBreakdownPanelState extends State<_MealBreakdownPanel>
    with SingleTickerProviderStateMixin {
  String? _expanded;
  late final AnimationController _fill;

  @override
  void initState() {
    super.initState();
    _fill = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 840))
      ..forward();
  }

  @override
  void dispose() {
    _fill.dispose();
    super.dispose();
  }

  void _toggle(String meal) =>
      setState(() => _expanded = _expanded == meal ? null : meal);

  Widget _atTableMeals(
    BuildContext context,
    Map<String, MacroValues> totals,
    Map<String, List<Entry>> entries,
  ) {
    final cs = AppColorScheme.of(context);
    final meals = totals.keys.toList();
    final palette = {
      'breakfast': cs.fatColor,
      'lunch': cs.proteinColor,
      'dinner': cs.kcalColor,
      'snack': cs.carbsColor,
      'other': cs.textMuted,
    };
    final values = meals.map((meal) => totals[meal]!.kcal).toList();
    final total = values.fold(0.0, (sum, value) => sum + value);
    final expanded = entries[_expanded];
    return _AtTableBreakdownCard(
      title: context.l10n.mealBreakdown,
      subtitle: context.l10n.energyAcrossYourMeals,
      trailing: totals.isEmpty ? null : '${context.number(total)} kcal',
      children: [
        if (meals.isEmpty)
          Text(context.l10n.noMealsLogged,
              style: TextStyle(color: cs.textMuted))
        else ...[
          _BreakdownStrip(
            values: values,
            colors: meals.map((meal) => palette[meal]!).toList(),
            selected: meals.indexOf(_expanded ?? ''),
            onSelected: (index) => _toggle(meals[index]),
          ),
          const SizedBox(height: 10),
          for (final meal in meals) ...[
            InkWell(
              borderRadius: BorderRadius.circular(13),
              onTap: () => _toggle(meal),
              child: Ink(
                decoration: BoxDecoration(
                  color: _expanded == meal ? cs.bg : cs.card,
                  borderRadius: BorderRadius.circular(13),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(
                  children: [
                    AtTableMealMark(meal: meal, size: 16, surfaceSize: 31),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        localizedMealLabels(context)[meal] ?? meal,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    Text(
                      '${context.number(totals[meal]!.kcal)} kcal',
                      style: TextStyle(
                        color: cs.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 36,
                      child: Text(
                        total > 0
                            ? '${(totals[meal]!.kcal / total * 100).round()}%'
                            : '—',
                        textAlign: TextAlign.right,
                        style: TextStyle(fontSize: 11, color: cs.textMuted),
                      ),
                    ),
                    Icon(
                      _expanded == meal ? Icons.expand_less : Icons.expand_more,
                      size: 17,
                      color: cs.textMuted,
                    ),
                  ],
                ),
              ),
            ),
            if (_expanded == meal && expanded != null) ...[
              const Divider(height: 18),
              const SizedBox(height: 6),
              Wrap(
                spacing: 14,
                runSpacing: 4,
                children: [
                  Text(
                    context.l10n.proteinValueG(
                        (context.number(totals[meal]!.protein)).toString()),
                    style: TextStyle(color: cs.proteinColor, fontSize: 11),
                  ),
                  Text(
                    context.l10n.carbsValueG(
                        (context.number(totals[meal]!.carbs)).toString()),
                    style: TextStyle(color: cs.carbsColor, fontSize: 11),
                  ),
                  Text(
                    context.l10n.fatValueG(
                        (context.number(totals[meal]!.fat)).toString()),
                    style: TextStyle(color: cs.fatColor, fontSize: 11),
                  ),
                ],
              ),
              for (final entry in [
                ...expanded,
              ]..sort((a, b) => b.macros.kcal.compareTo(a.macros.kcal)))
                Padding(
                  padding: const EdgeInsets.only(top: 7),
                  child: Row(
                    children: [
                      Expanded(
                          child: Text((entry.food == null
                                  ? null
                                  : foodName(context, entry.food!)) ??
                              entry.foodId)),
                      const SizedBox(width: 8),
                      Text(
                        '${context.number(entry.macros.kcal)} kcal',
                        style: TextStyle(color: cs.textMuted),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final mealColors = _mealColorsFor(context);
    final mealTotals = <String, MacroValues>{};
    final mealEntries = <String, List<Entry>>{};
    for (final meal in mealOrder) {
      final items = widget.entries.where((e) => e.meal == meal).toList();
      if (items.isEmpty) continue;
      mealTotals[meal] = MacroValues.sum(items.map((e) => e.macros));
      mealEntries[meal] = items;
    }
    if (widget.atTable) {
      return _atTableMeals(context, mealTotals, mealEntries);
    }
    if (mealTotals.isEmpty) {
      return Center(
          child: Text(context.l10n.noMealsLogged,
              style: TextStyle(color: cs.textMuted)));
    }
    final totalKcal = mealTotals.values.fold(0.0, (s, m) => s + m.kcal);

    return Container(
      color: cs.card,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title row
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(context.l10n.mealBreakdown,
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w700)),
              const Spacer(),
              Text(context.l10n.valueKcalTotal((totalKcal.round()).toString()),
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: cs.kcalColor)),
            ],
          ),
          const SizedBox(height: 2),
          Text(context.l10n.tapAMealToRevealDetails,
              style: TextStyle(
                  fontSize: 10,
                  color: cs.textMuted,
                  fontStyle: FontStyle.italic)),
          const SizedBox(height: 10),
          // Stacked bar — segments tappable
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: SizedBox(
              height: 10,
              child: Row(
                children: mealTotals.entries.map((e) {
                  final flex = totalKcal > 0
                      ? ((e.value.kcal / totalKcal) * 1000).round()
                      : 0;
                  final color = mealColors[e.key] ?? cs.kcalColor;
                  final isExp = _expanded == e.key;
                  return Flexible(
                    flex: flex,
                    child: GestureDetector(
                      onTap: () => _toggle(e.key),
                      child: Container(
                        color: color,
                        foregroundDecoration: isExp
                            ? BoxDecoration(
                                border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.6),
                                    width: 1.5))
                            : null,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(height: 10),
          // Meal rows
          AnimatedBuilder(
              animation: _fill,
              builder: (_, __) {
                final t = Curves.easeOut.transform(_fill.value);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: mealTotals.entries.map((e) {
                    final color = mealColors[e.key] ?? cs.kcalColor;
                    final share = (totalKcal > 0
                            ? (e.value.kcal / totalKcal).clamp(0.0, 1.0)
                            : 0.0) *
                        t;
                    final pct = (share * 100).round();
                    final isExp = _expanded == e.key;
                    // Hide progress bar on collapsed meals when another is open → frees space
                    final showBar = isExp || _expanded == null;
                    final mt = e.value;
                    final foods = (mealEntries[e.key] ?? [])
                      ..sort((a, b) => b.macros.kcal.compareTo(a.macros.kcal));

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // ── Tappable header row ────────────────────────────
                          GestureDetector(
                            onTap: () => _toggle(e.key),
                            behavior: HitTestBehavior.opaque,
                            child: Row(
                              children: [
                                Container(
                                    width: 5,
                                    height: 5,
                                    decoration: BoxDecoration(
                                        color: color, shape: BoxShape.circle)),
                                const SizedBox(width: 7),
                                Text(_mealEmoji(e.key),
                                    style: const TextStyle(fontSize: 13)),
                                const SizedBox(width: 7),
                                Expanded(
                                  child: Text(
                                      localizedMealLabels(context)[e.key] ??
                                          e.key,
                                      style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500)),
                                ),
                                Text('${mt.kcal.round()}',
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: color)),
                                Text(' kcal',
                                    style: TextStyle(
                                        fontSize: 11, color: cs.textMuted)),
                                const SizedBox(width: 4),
                                Text('· $pct%',
                                    style: TextStyle(
                                        fontSize: 10, color: cs.textMuted)),
                                const SizedBox(width: 6),
                                AnimatedRotation(
                                  turns: isExp ? 0.5 : 0.0,
                                  duration: const Duration(milliseconds: 200),
                                  child: Icon(Icons.keyboard_arrow_down,
                                      size: 14, color: cs.textMuted),
                                ),
                              ],
                            ),
                          ),
                          // Mini proportion bar — hidden on collapsed meals when one is open
                          AnimatedSize(
                            duration: const Duration(milliseconds: 180),
                            curve: Curves.easeInOut,
                            child: showBar
                                ? Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(2),
                                      child: LinearProgressIndicator(
                                        value: share,
                                        minHeight: 3,
                                        backgroundColor: cs.border,
                                        valueColor:
                                            AlwaysStoppedAnimation<Color>(
                                                color),
                                      ),
                                    ),
                                  )
                                : const SizedBox.shrink(),
                          ),
                          // ── Expandable detail ──────────────────────────────
                          AnimatedSize(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeInOut,
                            child: isExp
                                ? Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: AnimatedOpacity(
                                      opacity: isExp ? 1.0 : 0.0,
                                      duration:
                                          const Duration(milliseconds: 200),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          // Macro chips
                                          Row(children: [
                                            _MacroChip('P', mt.protein,
                                                AppColors.protein, cs),
                                            const SizedBox(width: 6),
                                            _MacroChip(
                                                context.macroInitial('carbs'),
                                                mt.carbs,
                                                AppColors.carbs,
                                                cs),
                                            const SizedBox(width: 6),
                                            _MacroChip(
                                                context.macroInitial('fat'),
                                                mt.fat,
                                                AppColors.fat,
                                                cs),
                                          ]),
                                          const SizedBox(height: 6),
                                          Divider(height: 1, color: cs.border),
                                          const SizedBox(height: 4),
                                          // Food list with fade + scroll
                                          SizedBox(
                                            height: 80,
                                            child: ShaderMask(
                                              shaderCallback: (rect) =>
                                                  LinearGradient(
                                                begin: Alignment.topCenter,
                                                end: Alignment.bottomCenter,
                                                colors: [
                                                  Colors.white,
                                                  Colors.white,
                                                  Colors.white
                                                      .withValues(alpha: 0),
                                                ],
                                                stops: const [0, 0.75, 1],
                                              ).createShader(rect),
                                              blendMode: BlendMode.dstIn,
                                              child: ListView.builder(
                                                padding: EdgeInsets.zero,
                                                physics:
                                                    const ClampingScrollPhysics(),
                                                itemCount: foods.length,
                                                itemBuilder: (_, idx) {
                                                  final f = foods[idx];
                                                  return Padding(
                                                    padding:
                                                        const EdgeInsets.only(
                                                            bottom: 5),
                                                    child: Row(children: [
                                                      Expanded(
                                                        child: Text(
                                                          (f.food == null
                                                                  ? null
                                                                  : foodName(
                                                                      context,
                                                                      f.food!)) ??
                                                              f.foodId,
                                                          style: TextStyle(
                                                              fontSize: 11,
                                                              color: cs
                                                                  .textPrimary),
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                        ),
                                                      ),
                                                      Text(
                                                        '${f.macros.kcal.round()} kcal',
                                                        style: TextStyle(
                                                            fontSize: 11,
                                                            fontWeight:
                                                                FontWeight.w600,
                                                            color: color),
                                                      ),
                                                    ]),
                                                  );
                                                },
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ); // Column
              }), // AnimatedBuilder
        ],
      ),
    );
  }
}

// ── Macro chip for meal detail ────────────────────────────────────────────────
class _MacroChip extends StatelessWidget {
  const _MacroChip(this.label, this.grams, this.color, this.cs);
  final String label;
  final double grams;
  final Color color;
  final AppColorScheme cs;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text('$label  ${grams.round()}g',
          style: TextStyle(
              fontSize: 10, fontWeight: FontWeight.w700, color: color)),
    );
  }
}

// ---------------------------------------------------------------------------
// Chart 3 — Top food contributors
// ---------------------------------------------------------------------------
class _TopFoodsPanel extends StatefulWidget {
  const _TopFoodsPanel({
    required this.entries,
    required this.atTable,
    required this.goals,
    required this.macro,
    required this.onMacroChanged,
  });
  final List<Entry> entries;
  final bool atTable;
  final MacroGoals goals;
  final String macro;
  final ValueChanged<String> onMacroChanged;

  @override
  State<_TopFoodsPanel> createState() => _TopFoodsPanelState();
}

class _TopFoodsPanelState extends State<_TopFoodsPanel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fill;

  @override
  void initState() {
    super.initState();
    _fill = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 840))
      ..forward();
  }

  @override
  void didUpdateWidget(_TopFoodsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.macro != widget.macro) {
      _fill.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _fill.dispose();
    super.dispose();
  }

  double _goalValue() => switch (widget.macro) {
        'protein' => widget.goals.protein,
        'carbs' => widget.goals.carbs,
        'fat' => widget.goals.fat,
        _ => widget.goals.kcal.toDouble(),
      };

  double _macroValue(MacroValues m) => switch (widget.macro) {
        'protein' => m.protein,
        'carbs' => m.carbs,
        'fat' => m.fat,
        _ => m.kcal,
      };

  Color _color(BuildContext context) =>
      AppColorScheme.of(context).macroColor(widget.macro);

  String get _unit => widget.macro == 'kcal' ? 'kcal' : 'g';

  Widget _atTableRanking(
    BuildContext context,
    List<({String name, MacroValues macros})> ranked,
    double total,
    double goal,
    double goalFraction,
  ) {
    final cs = AppColorScheme.of(context);
    final accent = _color(context);
    final filters = {
      'kcal': context.l10n.calories,
      'protein': context.l10n.protein,
      'carbs': context.l10n.carbs,
      'fat': context.l10n.fat,
    };
    return _AtTableBreakdownCard(
      title: context.l10n.topContributors,
      subtitle: context.l10n.whereYourValueCameFrom(
          (filters[widget.macro]!.toLowerCase()).toString()),
      children: [
        Wrap(
          spacing: 5,
          runSpacing: 4,
          children: [
            for (final item in filters.entries)
              ChoiceChip(
                label: Text(
                  item.value,
                  style: Theme.of(context)
                      .textTheme
                      .labelMedium
                      ?.copyWith(fontSize: 11),
                ),
                selected: widget.macro == item.key,
                showCheckmark: false,
                labelPadding: const EdgeInsets.symmetric(horizontal: 3),
                visualDensity: VisualDensity.compact,
                selectedColor: accent.withValues(alpha: 0.13),
                onSelected: (_) => widget.onMacroChanged(item.key),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.fromLTRB(11, 6, 11, 7),
          decoration: BoxDecoration(
            color: cs.bg,
            borderRadius: BorderRadius.circular(13),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 2,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    '${context.number(total)} $_unit',
                    style: AtTable.display(context, 25).copyWith(color: accent),
                  ),
                  Text(
                    goal > 0
                        ? context.l10n.ofValueValueGoalValue(
                            (context.number(goal)).toString(),
                            (_unit).toString(),
                            ((total / goal * 100).round()).toString())
                        : context.l10n.loggedToday,
                    style: TextStyle(fontSize: 11, color: cs.textMuted),
                  ),
                ],
              ),
              if (goal > 0) ...[
                const SizedBox(height: 6),
                LinearProgressIndicator(
                  value: goalFraction,
                  minHeight: 4,
                  borderRadius: BorderRadius.circular(4),
                  backgroundColor: cs.border,
                  color: accent,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (ranked.isEmpty || total <= 0)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              ranked.isEmpty
                  ? context.l10n.noFoodsLogged
                  : context.l10n.noValueLogged(
                      (filters[widget.macro]!.toLowerCase()).toString()),
              style: TextStyle(color: cs.textMuted),
            ),
          )
        else
          for (final (index, entry) in ranked.indexed)
            if (_macroValue(entry.macros) > 0)
              _AtTableContributor(
                name: entry.name,
                rank: index + 1,
                value: _macroValue(entry.macros),
                unit: _unit,
                share: (_macroValue(entry.macros) / total).clamp(0.0, 1.0),
                accent: accent,
              ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final totals = <String, MacroValues>{};
    final names = <String, String>{};
    for (final entry in widget.entries) {
      totals.update(
        entry.foodId,
        (previous) => previous + entry.macros,
        ifAbsent: () => entry.macros,
      );
      final food = entry.food;
      if (food != null) names[entry.foodId] = foodDisplayName(context, food);
    }
    final sorted = [
      for (final item in totals.entries)
        (name: names[item.key] ?? item.key, macros: item.value),
    ]..sort((a, b) => _macroValue(b.macros).compareTo(_macroValue(a.macros)));
    final top5 = sorted.take(5).toList();
    final maxVal = top5.isNotEmpty ? _macroValue(top5.first.macros) : 1.0;
    final totalVal = _macroValue(MacroValues.sum(totals.values));
    final cs = AppColorScheme.of(context);

    final goalVal = _goalValue();
    final goalFrac = goalVal > 0 ? (totalVal / goalVal).clamp(0.0, 1.0) : 0.0;
    final goalPct = goalVal > 0 ? (totalVal / goalVal * 100).round() : 0;

    if (widget.atTable) {
      return _atTableRanking(context, top5, totalVal, goalVal, goalFrac);
    }

    return Container(
      color: cs.card,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title
          Text(context.l10n.topContributors,
              style:
                  const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
          const SizedBox(height: 3),
          Text(context.l10n.highestImpactFoodsForThisDay,
              style: TextStyle(
                  fontSize: 10,
                  color: cs.textMuted,
                  fontStyle: FontStyle.italic)),
          const SizedBox(height: 10),
          // Toggle row
          Row(
            children: [
              const Spacer(),
              ...List.generate(4, (i) {
                const keys = ['kcal', 'protein', 'carbs', 'fat'];
                final labels = [
                  context.l10n.cal,
                  context.l10n.pro,
                  context.l10n.carb,
                  context.l10n.fat
                ];
                final colors = <Color>[
                  cs.kcalColor,
                  cs.proteinColor,
                  cs.carbsColor,
                  cs.fatColor
                ];
                final sel = keys[i] == widget.macro;
                return GestureDetector(
                  onTap: () => widget.onMacroChanged(keys[i]),
                  child: Container(
                    margin: const EdgeInsets.only(left: 4),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: sel
                          ? colors[i].withValues(alpha: 0.15)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: sel ? colors[i] : cs.border),
                    ),
                    child: Text(labels[i],
                        style: TextStyle(
                          color: sel ? colors[i] : cs.textMuted,
                          fontSize: 10,
                          fontWeight: sel ? FontWeight.w600 : FontWeight.normal,
                        )),
                  ),
                );
              }),
            ],
          ),
          const SizedBox(height: 10),
          AnimatedBuilder(
            animation: _fill,
            builder: (animCtx, __) {
              final t = Curves.easeOut.transform(_fill.value);
              final barColor = _color(animCtx);
              return Column(
                children: [
                  // Day total vs goal summary bar
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: goalFrac * t,
                            minHeight: 6,
                            backgroundColor: cs.border,
                            valueColor: AlwaysStoppedAnimation<Color>(barColor),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                          '${totalVal.round()} / ${goalVal.round()} $_unit  ·  $goalPct%',
                          style: TextStyle(fontSize: 10, color: cs.textMuted)),
                    ],
                  ),
                  const SizedBox(height: 18),
                  ...top5.map((entry) {
                    final val = _macroValue(entry.macros);
                    final share =
                        (maxVal > 0 ? (val / maxVal).clamp(0.0, 1.0) : 0.0) * t;
                    final pct =
                        totalVal > 0 ? (val / totalVal * 100).round() : 0;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  entry.name,
                                  style: TextStyle(
                                      color: cs.textPrimary, fontSize: 12),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Text('${val.round()} $_unit',
                                  style: TextStyle(
                                      color: barColor,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold)),
                              const SizedBox(width: 4),
                              Text('· $pct%',
                                  style: TextStyle(
                                      color: cs.textMuted, fontSize: 11)),
                            ],
                          ),
                          const SizedBox(height: 3),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(2),
                            child: LinearProgressIndicator(
                              value: share,
                              minHeight: 3,
                              backgroundColor: cs.border,
                              valueColor:
                                  AlwaysStoppedAnimation<Color>(barColor),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ],
              ); // Column inside AnimatedBuilder
            },
          ), // AnimatedBuilder
        ],
      ),
    );
  }
}

class _AtTableContributor extends StatelessWidget {
  const _AtTableContributor({
    required this.name,
    required this.rank,
    required this.value,
    required this.unit,
    required this.share,
    required this.accent,
  });

  final String name;
  final int rank;
  final double value;
  final String unit;
  final double share;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: rank == 1 ? accent.withValues(alpha: 0.075) : null,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 23,
            child: Text(
              '$rank',
              textAlign: TextAlign.center,
              style: AtTable.display(
                context,
                rank == 1 ? 25 : 21,
              ).copyWith(color: rank == 1 ? accent : cs.textMuted),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: rank == 1 ? FontWeight.w700 : FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                LinearProgressIndicator(
                  value: share,
                  minHeight: 3,
                  borderRadius: BorderRadius.circular(3),
                  backgroundColor: cs.border,
                  color: accent,
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${context.number(value)} $unit',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: accent,
                ),
              ),
              Text(
                context.l10n.valueOfDay(((share * 100).round()).toString()),
                style: TextStyle(fontSize: 10, color: cs.textMuted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Chart 4 — Macro split: interactive, one macro at a time
// ---------------------------------------------------------------------------
class _MacroSplitPanel extends StatefulWidget {
  const _MacroSplitPanel(
      {required this.totals, required this.goals, required this.atTable});
  final bool atTable;
  final MacroValues totals;
  final MacroGoals goals;

  @override
  State<_MacroSplitPanel> createState() => _MacroSplitPanelState();
}

class _MacroSplitPanelState extends State<_MacroSplitPanel> {
  int _active = 0; // 0=protein, 1=carbs, 2=fat

  static const _colors = [AppColors.protein, AppColors.carbs, AppColors.fat];
  static const _names = ['PROTEIN', 'CARBS', 'FAT'];
  static const _macroNames = ['protein', 'carbs', 'fat'];
  static const _kcalPerGram = [4.0, 4.0, 9.0];
  static const _kcalPerGLabel = ['4 kcal/g', '4 kcal/g', '9 kcal/g'];

  List<double> _split(double p, double c, double f) {
    final pk = p * 4.0, ck = c * 4.0, fk = f * 9.0;
    final t = pk + ck + fk;
    if (t <= 0) return [1, 1, 1];
    return [pk / t, ck / t, fk / t];
  }

  String _insight(int i, int diff) {
    final n = localizedLabel(
            context,
            _macroNames[i] == 'protein'
                ? 'Protein'
                : _macroNames[i] == 'carbs'
                    ? 'Carbs'
                    : 'Fat')
        .toLowerCase();
    if (diff > 10) {
      return context.l10n
          .valueRepresentsALargerShareOfYourCaloriesThan((n).toString());
    }
    if (diff > 5) {
      return context.l10n
          .valueSCalorieShareIsSlightlyAboveYourTarget((n).toString());
    }
    if (diff >= -5) {
      return context.l10n
          .valueSContributionToYourTotalCaloriesIsRight((n).toString());
    }
    if (diff >= -10) {
      return context.l10n
          .valueIsSlightlyUnderRepresentedInTodaySCalorie((n).toString());
    }
    return context.l10n.valueSCalorieShareIsWellBelowYourTarget((n).toString());
  }

  Widget _bar(List<double> fracs, AppColorScheme cs) => ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: SizedBox(
          height: 18,
          child: Row(
              children: List.generate(3, (i) {
            final flex = (fracs[i] * 1000).clamp(1, 999).round();
            return Flexible(
              flex: flex,
              child: GestureDetector(
                onTap: () => setState(() => _active = i),
                child: Container(
                  color: _colors[i],
                  foregroundDecoration: _active == i
                      ? BoxDecoration(
                          border: Border.all(
                              color: Colors.white.withValues(alpha: 0.5),
                              width: 1.5))
                      : null,
                ),
              ),
            );
          })),
        ),
      );

  Widget _atTableSplit(
    BuildContext context,
    List<double> grams,
    List<double> targetGrams,
  ) {
    final cs = AppColorScheme.of(context);
    final colors = [cs.proteinColor, cs.carbsColor, cs.fatColor];
    final labels = [context.l10n.protein, context.l10n.carbs, context.l10n.fat];
    final actual = List.generate(3, (i) => grams[i] * _kcalPerGram[i]);
    final target = List.generate(3, (i) => targetGrams[i] * _kcalPerGram[i]);
    int? share(List<double> values) {
      final sum = values.fold(0.0, (a, b) => a + b);
      return sum > 0 ? (values[_active] * 100 / sum).round() : null;
    }

    final actualShare = share(actual);
    final targetShare = share(target);
    final diff = actualShare != null && targetShare != null
        ? actualShare - targetShare
        : null;
    final accent = colors[_active];

    return _AtTableBreakdownCard(
      title: context.l10n.macroSplit,
      subtitle: context.l10n.shareOfCaloriesByMacro,
      children: [
        for (final (label, values) in [
          (context.l10n.logged, actual),
          (context.l10n.target, target)
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                SizedBox(
                  width: 50,
                  child: Text(
                    label,
                    style: TextStyle(fontSize: 12, color: cs.textMuted),
                  ),
                ),
                Expanded(
                  child: _BreakdownStrip(
                    values: values,
                    colors: colors,
                    selected: _active,
                    onSelected: (index) => setState(() => _active = index),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 2),
        Wrap(
          spacing: 6,
          runSpacing: 5,
          children: List.generate(3, (i) {
            final selected = _active == i;
            return ChoiceChip(
              label: Text(labels[i],
                  style: Theme.of(context).textTheme.labelMedium),
              selected: selected,
              showCheckmark: false,
              avatar: Icon(Icons.circle, size: 8, color: colors[i]),
              visualDensity: VisualDensity.compact,
              labelPadding: const EdgeInsets.only(right: 6),
              selectedColor: colors[i].withValues(alpha: 0.14),
              onSelected: (_) => setState(() => _active = i),
            );
          }),
        ),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          decoration: BoxDecoration(
            color: cs.bg,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 3,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    actualShare == null ? '—' : '$actualShare%',
                    style: AtTable.display(context, 30).copyWith(color: accent),
                  ),
                  Text(
                    targetShare == null
                        ? context.l10n.noTargetSet
                        : context.l10n.valueTarget((targetShare).toString()),
                    style: TextStyle(color: cs.textMuted),
                  ),
                  if (diff != null)
                    Text(
                      '${diff > 0 ? '+' : ''}$diff pp',
                      style: TextStyle(
                        color: accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
              Text(
                '${context.number(grams[_active])} g · '
                '${context.number(actual[_active])} kcal · '
                '${_kcalPerGLabel[_active]}'
                '${targetShare == null ? '' : context.l10n.valueKcalTarget((context.number(target[_active])).toString())}',
                style: TextStyle(color: cs.textMuted, fontSize: 11),
              ),
              const SizedBox(height: 4),
              Text(
                actualShare == null
                    ? context.l10n.logAMealToSeeYourMacroSplit
                    : diff == null
                        ? context.l10n.setYourMacroGoalsToCompareYourSplit
                        : _insight(_active, diff),
                style: TextStyle(color: cs.textPrimary, fontSize: 11),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final actual =
        _split(widget.totals.protein, widget.totals.carbs, widget.totals.fat);
    final target =
        _split(widget.goals.protein, widget.goals.carbs, widget.goals.fat);
    final grams = [
      widget.totals.protein,
      widget.totals.carbs,
      widget.totals.fat
    ];
    final targetGrams = [
      widget.goals.protein.toDouble(),
      widget.goals.carbs.toDouble(),
      widget.goals.fat.toDouble()
    ];
    final cs = AppColorScheme.of(context);

    if (widget.atTable) {
      return _atTableSplit(context, grams, targetGrams);
    }

    final i = _active;
    final aPct = (actual[i] * 100).round();
    final tPct = (target[i] * 100).round();
    final diff = aPct - tPct;
    final diffStr = diff == 0 ? '±0%' : (diff > 0 ? '+$diff%' : '$diff%');
    final diffColor = diff == 0 ? cs.textMuted : _colors[i];
    final kcal = (grams[i] * _kcalPerGram[i]).round();
    final targetKcal = (targetGrams[i] * _kcalPerGram[i]).round();

    return Container(
      color: cs.card,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title + italic subtitle
          Text(context.l10n.macroSplit,
              style:
                  const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
          const SizedBox(height: 3),
          Text(context.l10n.calorieContributionByMacronutrient,
              style: TextStyle(
                  fontSize: 10,
                  color: cs.textMuted,
                  fontStyle: FontStyle.italic)),
          const Spacer(),
          // Bars (tappable segments)
          Row(children: [
            SizedBox(
                width: 46,
                child: Text(context.l10n.logged,
                    style: TextStyle(fontSize: 11, color: cs.textMuted))),
            Expanded(child: _bar(actual, cs)),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            SizedBox(
                width: 46,
                child: Text(context.l10n.target,
                    style: TextStyle(fontSize: 11, color: cs.textMuted))),
            Expanded(child: _bar(target, cs)),
          ]),
          const SizedBox(height: 12),
          // Hint + selector dots
          Row(children: [
            Text(context.l10n.tapADotToExploreEachMacro,
                style: TextStyle(
                    fontSize: 9,
                    color: cs.textMuted,
                    fontStyle: FontStyle.italic)),
            const Spacer(),
            ...List.generate(
                3,
                (j) => GestureDetector(
                      onTap: () => setState(() => _active = j),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.only(left: 10),
                        width: _active == j ? 13 : 8,
                        height: _active == j ? 13 : 8,
                        decoration: BoxDecoration(
                          color: _active == j
                              ? _colors[j]
                              : _colors[j].withValues(alpha: 0.3),
                          shape: BoxShape.circle,
                        ),
                      ),
                    )),
          ]),
          const SizedBox(height: 14),
          // Animated report
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            transitionBuilder: (child, anim) => FadeTransition(
              opacity: anim,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.08),
                  end: Offset.zero,
                ).animate(CurvedAnimation(parent: anim, curve: Curves.easeOut)),
                child: child,
              ),
            ),
            child: _MacroReport(
              key: ValueKey(_active),
              color: _colors[i],
              name: localizedLabel(context, _names[i]),
              kcalPerGramLabel: _kcalPerGLabel[i],
              kcal: kcal,
              aPct: aPct,
              targetKcal: targetKcal,
              tPct: tPct,
              grams: grams[i],
              diffStr: diffStr,
              diffColor: diffColor,
              insight: _insight(i, diff),
              cs: cs,
            ),
          ),
          const Spacer(),
        ],
      ),
    );
  }
}

class _AtTableBreakdownCard extends StatelessWidget {
  const _AtTableBreakdownCard({
    required this.title,
    required this.subtitle,
    required this.children,
    this.trailing,
  });

  final String title;
  final String subtitle;
  final String? trailing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 14),
      clipBehavior: Clip.antiAlias,
      elevation: 0,
      child: ListView(
        primary: false,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 3,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(title, style: AtTable.display(context, 32)),
              if (trailing != null)
                Text(
                  trailing!,
                  style: TextStyle(
                    color: cs.kcalColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          Text(subtitle, style: TextStyle(color: cs.textMuted, fontSize: 12)),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }
}

class _BreakdownStrip extends StatelessWidget {
  const _BreakdownStrip({
    required this.values,
    required this.colors,
    required this.selected,
    required this.onSelected,
  });

  final List<double> values;
  final List<Color> colors;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final sum = values.where((value) => value > 0).fold(0.0, (a, b) => a + b);
    return SizedBox(
      height: 13,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: ColoredBox(
          color: cs.border,
          child: Row(
            children: [
              for (var i = 0; i < values.length; i++)
                if (values[i] > 0)
                  Expanded(
                    flex: ((values[i] / sum) * 1000).round().clamp(1, 1000),
                    child: GestureDetector(
                      onTap: () => onSelected(i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        color: colors[i].withValues(
                          alpha: selected < 0 || selected == i ? 1 : 0.48,
                        ),
                        margin: const EdgeInsets.only(right: 1),
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Per-macro report (swapped via AnimatedSwitcher) ──────────────────────────
class _MacroReport extends StatelessWidget {
  const _MacroReport({
    super.key,
    required this.color,
    required this.name,
    required this.kcalPerGramLabel,
    required this.kcal,
    required this.aPct,
    required this.targetKcal,
    required this.tPct,
    required this.grams,
    required this.diffStr,
    required this.diffColor,
    required this.insight,
    required this.cs,
  });

  final Color color;
  final String name;
  final String kcalPerGramLabel;
  final int kcal;
  final int aPct;
  final int targetKcal;
  final int tPct;
  final double grams;
  final String diffStr;
  final Color diffColor;
  final String insight;
  final AppColorScheme cs;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Name header + kcal/g label
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
                width: 7,
                height: 7,
                decoration:
                    BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(width: 5),
            Text(name,
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: color,
                    letterSpacing: 0.8)),
            const Spacer(),
            Text(kcalPerGramLabel,
                style: TextStyle(
                    fontSize: 9,
                    color: cs.textMuted,
                    fontStyle: FontStyle.italic)),
          ],
        ),
        const SizedBox(height: 8),
        // Big kcal + formula + diff badge
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text('$kcal kcal',
                        style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: color)),
                    const SizedBox(width: 6),
                    Text('($kcalPerGramLabel × ${grams.round()}g)',
                        style: TextStyle(fontSize: 10, color: cs.textMuted)),
                  ],
                ),
              ],
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: diffColor.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(diffStr,
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: diffColor)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        // Logged / Target symmetric rows
        _PctRow(
            label: context.l10n.logged,
            pct: aPct,
            kcalVal: kcal,
            color: color,
            cs: cs),
        const SizedBox(height: 4),
        _PctRow(
            label: context.l10n.target,
            pct: tPct,
            kcalVal: targetKcal,
            color: color,
            cs: cs),
        const SizedBox(height: 8),
        // Insight box
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(insight,
              style: TextStyle(
                  fontSize: 10,
                  color: cs.textPrimary,
                  fontStyle: FontStyle.italic,
                  height: 1.4)),
        ),
      ],
    );
  }
}

// ── Symmetric Today / Target percentage row ───────────────────────────────────
class _PctRow extends StatelessWidget {
  const _PctRow({
    required this.label,
    required this.pct,
    required this.kcalVal,
    required this.color,
    required this.cs,
  });
  final String label;
  final int pct;
  final int kcalVal;
  final Color color;
  final AppColorScheme cs;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 46,
          child:
              Text(label, style: TextStyle(fontSize: 10, color: cs.textMuted)),
        ),
        Text('$pct%',
            style: TextStyle(
                fontSize: 13, fontWeight: FontWeight.w700, color: color)),
        const SizedBox(width: 6),
        Text(context.l10n.ofCaloriesValueKcal((kcalVal).toString()),
            style: TextStyle(fontSize: 10, color: cs.textMuted)),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Entry tile — emoji leading, formatted qty, inline colored macros
// ---------------------------------------------------------------------------
class _DetailEntryTile extends ConsumerStatefulWidget {
  final Entry entry;
  final String date;
  final bool atTable;

  const _DetailEntryTile({
    super.key,
    required this.entry,
    required this.date,
    required this.atTable,
  });

  @override
  ConsumerState<_DetailEntryTile> createState() => _DetailEntryTileState();
}

class _DetailEntryTileState extends ConsumerState<_DetailEntryTile>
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

  void _edit() {
    _close();
    showEditEntrySheet(context, ref, widget.entry, widget.date);
  }

  Future<void> _delete() async {
    _close();
    final cs = AppColorScheme.of(context);
    final deleteColor = widget.atTable ? cs.kcalColor : AppColors.danger;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: cs.card,
        title: Text(context.l10n.deleteEntry2,
            style: TextStyle(color: cs.textPrimary)),
        content: Text(context.l10n.removeThisFoodFromTheLog,
            style: TextStyle(color: cs.textMuted)),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(context.l10n.cancel,
                  style: TextStyle(color: cs.textMuted))),
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(context.l10n.delete,
                  style: TextStyle(color: deleteColor))),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      ref
          .read(entriesProvider(widget.date).notifier)
          .deleteEntry(widget.entry.id);
    }
  }

  String _fmtQty() {
    final food = widget.entry.food;
    final n = widget.entry.qty % 1 == 0
        ? widget.entry.qty.toInt().toString()
        : context.formatNumber(widget.entry.qty, decimals: 1, trimZeros: false);
    if (food?.unit == 'per100g') return '${n}g';
    return context.l10n.portionCount(widget.entry.qty, n);
  }

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final macros = widget.entry.macros;
    final food = widget.entry.food;
    final emoji = categoryEmojis[food?.category] ?? '🍽️';

    return GestureDetector(
      onHorizontalDragUpdate: (d) {
        if (d.delta.dx < -4 && !_open) _toggle();
        if (d.delta.dx > 4 && _open) _toggle();
      },
      onTap: () {
        if (_open || !widget.atTable) {
          _close();
        } else {
          showEditEntrySheet(context, ref, widget.entry, widget.date);
        }
      },
      child: AnimatedBuilder(
        animation: _slideAnim,
        builder: (_, __) {
          final offset = -_revealWidth * _slideAnim.value;
          return Stack(
            children: [
              if (_slideAnim.value > 0)
                Positioned(
                  right: 0,
                  top: 0,
                  bottom: 0,
                  width: widget.atTable ? _revealWidth : null,
                  child: IgnorePointer(
                    ignoring: !_slideAnim.isCompleted,
                    child: ExcludeSemantics(
                      excluding: !_slideAnim.isCompleted,
                      child: widget.atTable
                          ? Opacity(
                              opacity: _slideAnim.value,
                              child: AtTableSwipeActions(
                                onEdit: _edit,
                                onDelete: _delete,
                              ),
                            )
                          : _MorphButtons(
                              progress: _slideAnim.value,
                              onEdit: _edit,
                              onDelete: _delete,
                            ),
                    ),
                  ),
                ),
              Transform.translate(
                offset: Offset(offset, 0),
                child: Container(
                  color: cs.card,
                  constraints: widget.atTable
                      ? const BoxConstraints(minHeight: 56)
                      : null,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      if (widget.atTable)
                        AtTableFoodMark(category: food?.category, size: 36)
                      else
                        Text(emoji, style: const TextStyle(fontSize: 22)),
                      const SizedBox(width: 12),
                      // Name + qty + macro chips
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              (food == null ? null : foodName(context, food)) ??
                                  widget.entry.foodId,
                              style: TextStyle(
                                  color: cs.textPrimary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                Text(_fmtQty(),
                                    style: TextStyle(
                                        fontSize: 10, color: cs.textMuted)),
                                Text('  ·  ',
                                    style: TextStyle(
                                        fontSize: 10, color: cs.textMuted)),
                                _MC('K', macros.kcal.round(), cs.kcalColor),
                                const SizedBox(width: 5),
                                _MC('P', macros.protein.round(),
                                    cs.proteinColor, 'g'),
                                const SizedBox(width: 5),
                                _MC(context.macroInitial('carbs'),
                                    macros.carbs.round(), cs.carbsColor, 'g'),
                                const SizedBox(width: 5),
                                _MC(context.macroInitial('fat'),
                                    macros.fat.round(), cs.fatColor, 'g'),
                              ],
                            ),
                          ],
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
    );
  }
}

Widget _MC(String label, int value, Color color, [String unit = '']) => Text(
    '$label$value$unit',
    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: color));

// ── Morph buttons (circle → rectangle) ───────────────────────────────────────

class _MorphButtons extends StatelessWidget {
  const _MorphButtons(
      {required this.progress, required this.onEdit, required this.onDelete});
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
                onTap: onEdit),
            SizedBox(width: _lerp(6.0, 0.0, progress)),
            _MorphBtn(
                width: btnW,
                radius: radius,
                color: AppColors.danger,
                icon: Icons.delete_outline,
                label: context.l10n.delete,
                labelOpacity: labelOpacity,
                onTap: onDelete),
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
            color: color, borderRadius: BorderRadius.circular(radius)),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: Colors.white, size: 20),
            if (labelOpacity > 0) ...[
              const SizedBox(height: 3),
              Opacity(
                opacity: labelOpacity,
                child: Text(label,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w600)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

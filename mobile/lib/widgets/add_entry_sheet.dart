import 'package:intl/intl.dart';
import '../l10n/food_localization.dart';
import '../l10n/localization.dart';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/utils.dart';
import '../providers/smart_insight_provider.dart';
import '../providers/settings_provider.dart';
import '../models/entry.dart';
import '../models/food.dart';
import '../providers/entries_provider.dart';
import '../providers/foods_provider.dart';
import '../providers/visual_style_provider.dart';
import '../theme.dart';
import 'add_food_sheet.dart';
import 'at_table.dart';
import 'at_table_commit_button.dart';
import 'form_keyboard_lifecycle.dart';
import 'at_table_meal_mark.dart';
import 'barcode_scanner_sheet.dart';
import 'food_detail/at_table_food_mark.dart';

/// Returns the most appropriate meal based on current time of day.
String suggestedMeal({Map<String, int> typical = const {}, DateTime? at}) {
  final now = at ?? DateTime.now();
  final minutes = now.hour * 60 + now.minute;
  // Shift the usual windows only when the journal has enough same-day logs.
  final breakfastEnd = typical['breakfast'] == null
      ? 600
      : (typical['breakfast']! + 90).clamp(540, 690);
  final lunchEnd =
      typical['lunch'] == null ? 825 : (typical['lunch']! + 75).clamp(780, 930);
  final dinnerStart = typical['dinner'] == null
      ? 1020
      : (typical['dinner']! - 90).clamp(960, 1140);
  final dinnerEnd = typical['dinner'] == null
      ? 1305
      : (typical['dinner']! + 120).clamp(1200, 1380);
  if (minutes < breakfastEnd) return 'breakfast';
  if (minutes < lunchEnd) return 'lunch';
  if (minutes < dinnerStart) return 'snack';
  if (minutes < dinnerEnd) return 'dinner';
  return 'snack';
}

Future<void> showAddEntrySheet(
  BuildContext context,
  WidgetRef ref,
  String date, {
  Food? preselectedFood,
  double? preselectedQty,
  String? initialMeal,
  Map<String, List<MealInsight>>? ideas,
}) {
  final container = ProviderScope.containerOf(context);
  final atTable = ref.read(visualStyleProvider) == VisualStyle.atTable;
  final base = Theme.of(context);
  final theme = atTable ? AtTable.theme(base) : base;
  final cardColor = theme.extension<AppColorScheme>()!.card;
  final unfold = ideas != null && !MediaQuery.disableAnimationsOf(context);
  const corners = BorderRadius.vertical(top: Radius.circular(30));
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    useSafeArea: atTable,
    isScrollControlled: true,
    backgroundColor: unfold ? Colors.transparent : cardColor,
    elevation: unfold ? 0 : null,
    constraints:
        ideas == null ? null : const BoxConstraints(maxWidth: double.infinity),
    sheetAnimationStyle: unfold
        ? const AnimationStyle(duration: Duration(milliseconds: 340))
        : null,
    shape: RoundedRectangleBorder(
      borderRadius:
          BorderRadius.vertical(top: Radius.circular(atTable ? 30 : 20)),
    ),
    builder: (ctx) {
      final content = UncontrolledProviderScope(
        container: container,
        child: Theme(
          data: theme,
          child: FormKeyboardLifecycle(
            child: _AddEntrySheet(
              date: date,
              preselectedFood: preselectedFood,
              preselectedQty: preselectedQty,
              initialMeal: initialMeal,
              ideas: ideas,
              atTable: atTable,
            ),
          ),
        ),
      );
      if (!unfold) return content;
      return ScaleTransition(
        alignment: Alignment.bottomRight,
        scale: ModalRoute.of(ctx)!
            .animation!
            .drive(CurveTween(curve: Curves.easeOutCubic)),
        child: Material(
            color: cardColor,
            borderRadius: corners,
            clipBehavior: Clip.antiAlias,
            child: content),
      );
    },
  );
}

class _AddEntrySheet extends ConsumerStatefulWidget {
  const _AddEntrySheet({
    required this.date,
    required this.atTable,
    this.preselectedFood,
    this.preselectedQty,
    this.initialMeal,
    this.ideas,
  });
  final String date;
  final bool atTable;
  final Food? preselectedFood;
  final double? preselectedQty;
  final String? initialMeal;
  final Map<String, List<MealInsight>>? ideas;

  @override
  ConsumerState<_AddEntrySheet> createState() => _AddEntrySheetState();
}

class _AddEntrySheetState extends ConsumerState<_AddEntrySheet> {
  late Food? _selectedFood;
  late String _meal;
  final _draft = <DraftFood>[];
  int _ideaIndex = 0;
  bool _customized = false;
  bool _dismissed = false;
  int _extraIndex = 0;

  bool get _browsing =>
      widget.ideas != null && !_customized && _submission == null;
  void _selectIdea(String meal, int index) {
    _meal = meal;
    final options = widget.ideas![meal]!;
    _ideaIndex = index % options.length;
    _draft
      ..clear()
      ..addAll(
          options[_ideaIndex].items.map((e) => (food: e.food, qty: e.qty)));
    _reviewing = true;
  }

  int? _editingIndex;
  bool _reviewing = false;
  List<MealPortion>? _submission;
  bool _saveFailed = false;
  late final TextEditingController _qtyCtrl;
  final _searchCtrl = TextEditingController();
  String _search = '';
  bool _saving = false;
  bool _confirmed = false;

  @override
  void initState() {
    super.initState();
    _selectedFood = widget.preselectedFood;
    _meal = widget.initialMeal ?? suggestedMeal();
    if (widget.ideas != null) _selectIdea(_meal, 0);
    final defaultQty = widget.preselectedQty != null
        ? _formatQty(widget.preselectedQty!)
        : (widget.preselectedFood?.unit == 'perServing' ? '1' : '100');
    _qtyCtrl = TextEditingController(text: defaultQty);
  }

  bool _localizedInputs = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_localizedInputs) return;
    _localizedInputs = true;
    context.localizeInputs([_qtyCtrl]);
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  static String _formatQty(double qty, {String locale = 'en'}) {
    return NumberFormat('0.##', locale).format(qty);
  }

  MacroValues get _preview {
    if (_selectedFood == null) return const MacroValues();
    final qty = _validQuantity ?? 0;
    return _selectedFood!.scaledMacros(qty);
  }

  double? get _validQuantity {
    final qty = parseDecimal(_qtyCtrl.text);
    return qty != null && qty.isFinite && qty > 0 ? qty : null;
  }

  Future<void> _save() async {
    if (_selectedFood == null) return;
    final qty = _validQuantity;
    if (qty == null || _saving) return;

    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    final ok = await ref.read(entriesProvider(widget.date).notifier).addEntry(
          foodId: _selectedFood!.id,
          qty: qty,
          meal: _meal,
        );
    if (!mounted) return;
    if (ok) {
      await _finishLogging();
    } else {
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.failedToAddEntryTryAgain)),
      );
    }
  }

  void _stageFood({required bool review}) {
    final food = _selectedFood;
    final qty = _validQuantity;
    if (food == null || qty == null) return;
    final index = _editingIndex;
    FocusScope.of(context).unfocus();
    setState(() {
      _customized = true;
      if (index == null) {
        _draft.add((food: food, qty: qty));
      } else {
        _draft[index] = (food: food, qty: qty);
      }
      _selectedFood = null;
      _editingIndex = null;
      _reviewing = review;
      _searchCtrl.clear();
      _search = '';
    });
  }

  void _editPortion(int index) {
    final item = _draft[index];
    setState(() {
      _editingIndex = index;
      _selectedFood = item.food;
      _qtyCtrl.text = _formatQty(item.qty, locale: context.l10n.localeName);
      _reviewing = false;
    });
  }

  Future<void> _saveMeal() async {
    if (_saving || _draft.isEmpty) return;
    final portions = _submission ??= [
      for (final item in _draft)
        (id: _newEntryId(), foodId: item.food.id, qty: item.qty),
    ];
    setState(() {
      _saving = true;
      _saveFailed = false;
    });
    final ok = await ref
        .read(entriesProvider(widget.date).notifier)
        .addMeal(_meal, portions);
    if (!mounted) return;
    if (ok) {
      await _finishLogging();
    } else {
      setState(() {
        _saving = false;
        _saveFailed = true;
      });
    }
  }

  Future<void> _finishLogging() async {
    if (widget.atTable) {
      setState(() => _confirmed = true);
      await Future<void>.delayed(atTableConfirmationDuration);
    }
    if (mounted && ModalRoute.of(context)?.isCurrent == true) {
      Navigator.pop(context);
    }
  }

  String _newEntryId() {
    final random = Random.secure();
    final bytes = List.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex =
        bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  Widget _mealField({bool enabled = true}) {
    return DropdownButtonFormField<String>(
      initialValue: _meal,
      isExpanded: true,
      decoration: InputDecoration(labelText: context.l10n.meal),
      items: [
        for (final meal in mealOrder)
          DropdownMenuItem(
            value: meal,
            child: widget.atTable
                ? Row(
                    children: [
                      AtTableMealMark(meal: meal, size: 15, surfaceSize: 24),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          localizedMealLabels(context)[meal]!,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  )
                : Text(localizedMealLabels(context)[meal]!),
          ),
      ],
      onChanged: enabled ? (meal) => setState(() => _meal = meal!) : null,
    );
  }

  Widget _ideaPicker() {
    final options = widget.ideas![_meal]!;
    final idea = options[_ideaIndex];
    final red = Theme.of(context).colorScheme.primary;
    void pick(int i) => setState(() => _selectIdea(_meal, i));
    String name(int i) {
      final foods =
          options[i].items.map((e) => foodDisplayName(context, e.food));
      return foods.take(2).join(' & ') +
          (foods.length > 2 ? '  +${foods.length - 2}' : '');
    }

    String info(int i) {
      final m = options[i].totalMacros;
      return context.l10n.valueKcalValueGProtein(
          context.number(m.kcal).toString(),
          context.number(m.protein).toString());
    }

    const shadow = BoxShadow(
        color: Color(0x383c1d0d), blurRadius: 14, offset: Offset(0, 6));
    Widget card(int i) {
      final tones = const [
        [Color(0xff506958), Color(0xff172c24)],
        [Color(0xffb85839), Color(0xff6d241a)],
        [Color(0xff997040), Color(0xff51321d)]
      ][i % 3];
      return Container(
          decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(21),
              boxShadow: const [shadow],
              gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: tones)),
          clipBehavior: Clip.antiAlias,
          child: Stack(children: [
            for (int n = 0; n < 11; n++)
              Positioned(
                  right: -91.0 + n * 4,
                  bottom: -87.0 + n * 4,
                  child: Container(
                      width: 218.0 - n * 8,
                      height: 218.0 - n * 8,
                      decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: Colors.white.withValues(alpha: .14),
                              width: .8)))),
            Positioned.fill(
                child: Container(
                    margin: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0x55ffe5b6))))),
            if (i == _ideaIndex)
              Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 19, vertical: 16),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          const Icon(Icons.menu_book_rounded,
                              size: 15, color: Color(0xffffdfad)),
                          const SizedBox(width: 8),
                          Expanded(
                              child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                      context.l10n.ideasFromJournal
                                          .toUpperCase(),
                                      style: const TextStyle(
                                          color: Color(0xffffdfad),
                                          letterSpacing: 1.55,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600)))),
                          const SizedBox(width: 4),
                          Text('0${i + 1}',
                              style: AtTable.display(context, 21).copyWith(
                                  color: const Color(0xffffdfad), height: 1))
                        ]),
                        Expanded(
                            child: Align(
                                alignment: Alignment.centerLeft,
                                child: Text(name(i),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: AtTable.display(context, 31)
                                        .copyWith(
                                            color: Colors.white,
                                            height: 1.03)))),
                        FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(info(i),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white,
                                    fontSize: 13)))
                      ]))
          ]));
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(children: [
        for (final slot in kSmartInsightMealSlots)
          if (widget.ideas![slot]?.isNotEmpty == true)
            InkWell(
                onTap: () => setState(() => _selectIdea(slot, 0)),
                child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    padding:
                        const EdgeInsets.symmetric(vertical: 9, horizontal: 11),
                    decoration: BoxDecoration(
                        border: Border(
                            bottom: BorderSide(
                                width: 2,
                                color:
                                    slot == _meal ? red : Colors.transparent))),
                    child: Text(localizedMealLabels(context)[slot]!,
                        style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: slot == _meal
                                ? red
                                : Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant)))),
      ]),
      const SizedBox(height: 12),
      SizedBox(
          height: 152 +
              max(0.0, MediaQuery.textScalerOf(context).scale(31) - 31) * 3,
          child: Stack(clipBehavior: Clip.none, children: [
            for (int distance = options.length - 1; distance >= 0; distance--)
              AnimatedPositioned(
                  key: ValueKey(
                      '$_meal-${(_ideaIndex + distance) % options.length}'),
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 390),
                  curve: Curves.easeOutCubic,
                  top: distance * 9.0,
                  bottom: distance * 9.0,
                  left: distance * 22.0,
                  right: (options.length - 1 - distance) * 18.0,
                  child: GestureDetector(
                      onTap: options.length == 1
                          ? null
                          : () =>
                              pick(_ideaIndex + (distance == 0 ? 1 : distance)),
                      child: Semantics(
                          label: context.l10n.ideaValueOfValue(
                              ((distance + _ideaIndex) % options.length + 1)
                                  .toString(),
                              options.length.toString()),
                          selected: distance == 0,
                          child:
                              card((_ideaIndex + distance) % options.length)))),
          ])),
      if (options.length > 1)
        Row(children: [
          for (int i = 0; i < options.length; i++)
            InkWell(
                onTap: () => pick(i),
                child: Padding(
                    padding: const EdgeInsets.fromLTRB(0, 15, 5, 15),
                    child: AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        width: i == _ideaIndex ? 23 : 7,
                        height: 6,
                        decoration: BoxDecoration(
                            color:
                                i == _ideaIndex ? red : const Color(0xffddc9b4),
                            borderRadius: BorderRadius.circular(9))))),
          const Spacer(),
          IconButton(
              tooltip: context.l10n.previousIdea,
              onPressed: () => pick(_ideaIndex - 1),
              icon: const Icon(Icons.arrow_back_rounded, size: 19)),
          IconButton(
              tooltip: context.l10n.anotherIdea,
              onPressed: () => pick(_ideaIndex + 1),
              icon: const Icon(Icons.arrow_forward_rounded, size: 19))
        ]),
      Row(children: [
        Expanded(
            child: Text(
                '${idea.occurrences == 1 ? context.l10n.loggedOnceBefore : context.l10n.loggedValueTimesBefore(idea.occurrences.toString())} · ${context.l10n.tapEditPortions}',
                style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurfaceVariant))),
        PopupMenuButton<String>(
            tooltip: context.l10n.suggestionFeedback,
            onSelected: (action) {
              final editor = ref.read(settingsProvider.notifier);
              if (action == 'hide') {
                editor.setComboBlocked(_meal, idea.comboKey);
              } else {
                editor.setComboReduced(_meal, idea.comboKey);
              }
              Navigator.pop(context);
            },
            itemBuilder: (_) => [
                  PopupMenuItem(
                      value: 'less',
                      child: Text(context.l10n.suggestLessOften)),
                  PopupMenuItem(
                      value: 'hide',
                      child: Text(context.l10n.donTSuggestAgain)),
                ]),
      ]),
    ]);
  }

  Widget _projection(MacroValues added) {
    final entries = ref.watch(entriesProvider(widget.date)).asData?.value;
    if (entries == null || _saving) return const SizedBox.shrink();
    final before = MacroValues.sum(entries.map((e) => e.macros));
    final after = before + added;
    final goals = ref.watch(settingsProvider).goalsForDate(widget.date);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = dark ? const Color(0xffa1c9b0) : const Color(0xff354f41),
        gold = dark ? const Color(0xffffac77) : const Color(0xffc66a39);
    Widget line(
        String label, double from, double to, double target, String unit) {
      double fraction(double n) =>
          target <= 0 ? 0 : (n / target).clamp(0, 1).toDouble();
      Widget fill(double n, Color c) => AnimatedFractionallySizedBox(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 450),
          curve: Curves.easeOutCubic,
          alignment: Alignment.centerLeft,
          widthFactor: fraction(n),
          child: ColoredBox(color: c));
      return Padding(
          padding: const EdgeInsets.only(top: 9),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Wrap(alignment: WrapAlignment.spaceBetween, children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                Text(label,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 12)),
                const SizedBox(width: 7),
                Text('+${context.number(to - from)}',
                    style: TextStyle(
                        color: dark ? gold : const Color(0xff9f421f),
                        fontSize: 12,
                        fontWeight: FontWeight.w600)),
              ]),
              Text('${context.number(to)} / ${context.number(target)} $unit',
                  style: TextStyle(
                      fontSize: 12,
                      color: to > target
                          ? (dark ? Colors.red.shade200 : Colors.red.shade900)
                          : ink))
            ]),
            const SizedBox(height: 4),
            SizedBox(
                height: 6,
                child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: Stack(fit: StackFit.expand, children: [
                      ColoredBox(
                          color:
                              dark ? Colors.white12 : const Color(0xffe6dece)),
                      fill(to, gold),
                      fill(from, ink)
                    ])))
          ]));
    }

    return Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.fromLTRB(15, 10, 15, 16),
        decoration: BoxDecoration(
            gradient: dark
                ? const LinearGradient(
                    colors: [Color(0xff332a26), Color(0xff28221e)])
                : const LinearGradient(
                    colors: [Color(0xfffffcf5), Color(0xfff8f2e6)]),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
                color: dark ? Colors.white12 : const Color(0xffe7dcca)),
            boxShadow: const [
              BoxShadow(
                  color: Color(0x0e543119),
                  offset: Offset(0, 4),
                  blurRadius: 10)
            ]),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                    context.l10n.afterValue(context.l10n.localeName == 'fr'
                        ? localizedMeal(context, _meal)
                        : _meal),
                    style: AtTable.display(context, 26)),
                Wrap(spacing: 12, children: [
                  for (final pair in [
                    (ink, context.l10n.logged),
                    (gold, context.l10n.thisMealLegend)
                  ])
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.circle, size: 8, color: pair.$1),
                      const SizedBox(width: 4),
                      Text(pair.$2, style: const TextStyle(fontSize: 10))
                    ])
                ])
              ]),
          line(
              context.l10n.energy, before.kcal, after.kcal, goals.kcal, 'kcal'),
          line(context.l10n.protein, before.protein, after.protein,
              goals.protein, 'g'),
          line(context.l10n.carbs, before.carbs, after.carbs, goals.carbs, 'g'),
          line(context.l10n.fat, before.fat, after.fat, goals.fat, 'g'),
        ]));
  }

  Widget _completion(List<DraftFood> draft) {
    if (!widget.atTable || _dismissed || widget.date != todayISO()) {
      return const SizedBox.shrink();
    }
    final settings = ref.watch(settingsProvider);
    if (!settings.mealCompletion) return const SizedBox.shrink();
    final history =
        ref.watch(suggestionHistoryProvider(widget.date)).asData?.value;
    if (history == null || history.isEmpty) return const SizedBox.shrink();
    final entries = ref.watch(entriesProvider(widget.date)).asData?.value;
    if (entries == null) return const SizedBox.shrink();
    final options = completionIdeas(
        history: history,
        entries: entries,
        draft: draft,
        settings: settings,
        today: widget.date,
        meal: _meal);
    if (options.isEmpty) return const SizedBox.shrink();
    final item = options[_extraIndex % options.length];
    final colors = AppColorScheme.of(context);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.fromLTRB(13, 8, 10, 12),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
            colors.kcalColor.withValues(alpha: .10), colors.card),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(
          color: Color.alphaBlend(
              colors.kcalColor.withValues(alpha: .15), colors.border),
        ),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(context.l10n.toRoundOutYourMeal,
                style: AtTable.display(context, 26)),
          ),
          IconButton(
            tooltip: context.l10n.dismissSuggestion,
            onPressed: () => setState(() => _dismissed = true),
            icon: const Icon(Icons.close, size: 18),
          ),
        ]),
        Text(foodDisplayName(context, item.food),
            style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text(
          '${_formatQty(item.qty, locale: context.l10n.localeName)} ${item.food.unit == "perServing" ? context.l10n.serv : "g"}'
          ' · +${context.number(item.macros.kcal)} kcal'
          ' · +${context.number(item.macros.protein)} g protein',
          style: TextStyle(color: colors.textMuted, fontSize: 13),
        ),
        const SizedBox(height: 8),
        Wrap(
            spacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: colors.kcalColor,
                  backgroundColor: colors.card,
                  side: BorderSide(
                      color: colors.kcalColor.withValues(alpha: .65)),
                ),
                onPressed: () {
                  if (_draft.isEmpty) _stageFood(review: true);
                  setState(() {
                    _draft.add((food: item.food, qty: item.qty));
                    _dismissed = true;
                  });
                },
                icon: const Icon(Icons.add, size: 16),
                label: Text(context.l10n.addToMeal),
              ),
              if (options.length > 1)
                TextButton(
                  onPressed: () => setState(() => _extraIndex++),
                  child: Text(context.l10n.anotherIdea),
                ),
            ]),
      ]),
    );
  }

  Widget _reviewMeal(BuildContext context, double keyboard) {
    final colors = AppColorScheme.of(context);
    final totals = MacroValues.sum(
      _draft.map((item) => item.food.scaledMacros(item.qty)),
    );
    final canEdit = _submission == null;
    return Padding(
        padding: EdgeInsets.only(bottom: keyboard),
        child: SafeArea(
          top: false,
          child: GestureDetector(
            onHorizontalDragEnd: _browsing
                ? (details) {
                    final speed = details.primaryVelocity ?? 0;
                    if (speed.abs() > 100) {
                      setState(() => _selectIdea(
                          _meal, _ideaIndex + (speed < 0 ? 1 : -1)));
                    }
                  }
                : null,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(19),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.atTable)
                    AtTableSheetTitle(
                      title: _browsing
                          ? context.l10n.mealIdeasTitle
                          : context.l10n.reviewMeal,
                      closeLabel: context.l10n.closeMealDraft,
                      onClose: () => Navigator.pop(context),
                    )
                  else
                    Row(
                      children: [
                        Expanded(
                            child: Text(context.l10n.reviewMeal,
                                style: Theme.of(context).textTheme.titleLarge)),
                        IconButton(
                          tooltip: context.l10n.closeMealDraft,
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                  const SizedBox(height: 12),
                  if (_browsing)
                    _ideaPicker()
                  else
                    _mealField(enabled: canEdit),
                  for (final (index, item) in _draft.indexed) ...[
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: widget.ideas != null ? true : null,
                      visualDensity:
                          widget.ideas != null ? VisualDensity.compact : null,
                      title: Text(foodDisplayName(context, item.food)),
                      leading: widget.ideas == null
                          ? null
                          : Text(
                              '${_formatQty(item.qty, locale: context.l10n.localeName)} ${item.food.unit == 'perServing' ? context.l10n.serv : 'g'}',
                            ),
                      subtitle: widget.ideas != null
                          ? null
                          : Text(
                              '${_formatQty(item.qty, locale: context.l10n.localeName)} ${item.food.unit == 'perServing' ? context.l10n.serv : 'g'}',
                            ),
                      onTap: canEdit ? () => _editPortion(index) : null,
                      trailing: canEdit
                          ? IconButton(
                              tooltip: context.l10n.removeValue(
                                  (foodName(context, item.food)).toString()),
                              icon: const Icon(Icons.remove_circle_outline),
                              onPressed: () => setState(() {
                                _customized = true;
                                _draft.removeAt(index);
                                if (_draft.isEmpty) _reviewing = false;
                              }),
                            )
                          : null,
                    ),
                    const Divider(height: 1),
                  ],
                  if (!_browsing)
                    Text(
                      context.l10n.valueKcalValueGProtein(
                          (context.number(totals.kcal)).toString(),
                          (context.number(totals.protein)).toString()),
                      style: TextStyle(
                          color: colors.kcalColor, fontWeight: FontWeight.w700),
                    ),
                  if (widget.ideas != null) _projection(totals),
                  if (canEdit && widget.ideas == null) _completion(_draft),
                  if (canEdit)
                    TextButton.icon(
                      onPressed: () => setState(() => _reviewing = false),
                      icon: const Icon(Icons.add),
                      label: Text(context.l10n.addAnotherFood),
                    ),
                  if (_saveFailed)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text(context
                          .l10n.couldNotConfirmTheSaveRetryToFinishLogging),
                    ),
                  const SizedBox(height: 8),
                  if (widget.atTable)
                    AtTableCommitButton(
                      label: _saveFailed
                          ? context.l10n.retrySave
                          : widget.ideas != null
                              ? context.l10n.logValueValueKcal(
                                  (localizedMeal(context, _meal)).toString(),
                                  (context.number(totals.kcal)).toString())
                              : context.l10n.foodCount(_draft.length),
                      onPressed: _saveMeal,
                      saving: _saving,
                      confirmed: _confirmed,
                      logging: true,
                      confirmationLabel: _draft.length == 1
                          ? context.l10n.foodLogged
                          : context.l10n.mealLogged,
                    )
                  else
                    FilledButton(
                      onPressed: _saving ? null : _saveMeal,
                      child: Text(_saving
                          ? context.l10n.logging
                          : _saveFailed
                              ? context.l10n.retrySave
                              : context.l10n.foodCount(_draft.length)),
                    ),
                ],
              ),
            ),
          ),
        ));
  }

  Widget _reviewButton() => TextButton(
        onPressed: () {
          FocusScope.of(context).unfocus();
          setState(() => _reviewing = true);
        },
        child: Text(context.l10n.reviewMealValue((_draft.length).toString())),
      );

  void _selectFood(Food food) {
    FocusScope.of(context).unfocus();
    setState(() {
      _selectedFood = food;
      _editingIndex = null;
      _qtyCtrl.text = food.unit == 'per100g' ? '100' : '1';
    });
  }

  void _newFood({Map<String, dynamic>? scannedData}) {
    FocusScope.of(context).unfocus();
    showAddFoodSheet(
      context,
      ref,
      scannedData: scannedData,
      logDate: widget.date,
      onFoodCreated: (food) {
        if (mounted) _selectFood(food);
      },
    );
  }

  Future<void> _scan() async {
    FocusScope.of(context).unfocus();
    final result = await showBarcodeScannerSheet(context);
    if (result != null && mounted) _newFood(scannedData: result);
  }

  @override
  Widget build(BuildContext context) {
    final foods = ref.watch(foodListProvider);
    final isLoading = ref.watch(foodsProvider).isLoading;
    final query = _search.trim().toLowerCase();
    final filtered = query.isEmpty
        ? foods
        : foods
            .where((f) =>
                foodName(context, f).toLowerCase().contains(query) ||
                (f.brand?.toLowerCase().contains(query) ?? false))
            .toList();
    final bottom = MediaQuery.of(context).viewInsets.bottom;

    final cs = AppColorScheme.of(context);
    if (_reviewing) return _reviewMeal(context, bottom);
    if (widget.atTable && _selectedFood == null) {
      return _buildAtTablePicker(context, filtered, bottom, isLoading);
    }

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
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
        // Header row: title + New Food shortcut
        if (widget.atTable)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: AtTableSheetTitle(
              title: context.l10n.logFood,
              closeLabel: context.l10n.closeFoodLog,
              onClose: () => Navigator.pop(context),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
            child: Row(
              children: [
                Text(
                  context.l10n.logFood2,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                IconButton(
                  onPressed: _scan,
                  tooltip: context.l10n.scanBarcode,
                  icon: const Icon(Icons.qr_code_scanner_rounded, size: 20),
                ),
                TextButton.icon(
                  onPressed: _newFood,
                  icon: const Icon(Icons.add, size: 16),
                  label: Text(context.l10n.newFood),
                  style: TextButton.styleFrom(
                    foregroundColor: cs.proteinColor,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    textStyle: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),

        // Food search / selection
        if (_selectedFood == null) ...[
          if (_draft.isNotEmpty) _reviewButton(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _searchCtrl,
              autofocus: true,
              decoration: InputDecoration(
                hintText: context.l10n.searchFoods,
                prefixIcon: const Icon(Icons.search, size: 18),
              ),
              onChanged: (v) => setState(() => _search = v),
            ),
          ),
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 260),
              child: filtered.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Center(
                        child: Text(context.l10n.noFoodsFound,
                            style: TextStyle(color: cs.textMuted)),
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) =>
                          const Divider(height: 1, indent: 16),
                      itemBuilder: (ctx, i) {
                        final f = filtered[i];
                        return ListTile(
                          dense: true,
                          title: Text(foodDisplayName(context, f),
                              style: const TextStyle(fontSize: 14)),
                          subtitle: Text(
                            context.l10n.valueKcalPValueg(
                                (f.kcal.round()).toString(),
                                (f.protein.round()).toString()),
                            style: TextStyle(fontSize: 11, color: cs.textMuted),
                          ),
                          onTap: () => _selectFood(f),
                        );
                      },
                    ),
            ),
          ),
        ] else ...[
          // Selected food details + qty
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    foodDisplayName(context, _selectedFood!),
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 15),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  tooltip: context.l10n.changeSelectedFood,
                  onPressed: _saving
                      ? null
                      : () => setState(() {
                            _selectedFood = null;
                            _reviewing = _editingIndex != null;
                            _editingIndex = null;
                          }),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                SizedBox(
                  width: 120,
                  child: TextField(
                    controller: _qtyCtrl,
                    enabled: !_saving,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: _selectedFood!.unit == 'per100g'
                          ? context.l10n.grams
                          : context.l10n.servings,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _mealField(enabled: !_saving),
                ),
              ],
            ),
          ),
          // Macro preview
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: cs.bg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: cs.border),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _PreviewMacro('Kcal', _preview.kcal,
                      AppColorScheme.of(context).kcalColor),
                  _PreviewMacro(
                      context.l10n.protein, _preview.protein, cs.proteinColor),
                  _PreviewMacro(
                      context.l10n.carbs, _preview.carbs, cs.carbsColor),
                  _PreviewMacro(context.l10n.fat, _preview.fat, cs.fatColor),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_draft.isEmpty && _validQuantity != null && !_saving)
                  _completion([(food: _selectedFood!, qty: _validQuantity!)]),
                if (widget.atTable && _draft.isEmpty)
                  AtTableCommitButton(
                    label: _selectedFood!.isRecipe
                        ? context.l10n.logRecipe
                        : context.l10n.logThisFood,
                    onPressed: _validQuantity == null ? null : _save,
                    saving: _saving,
                    confirmed: _confirmed,
                    logging: true,
                    confirmationLabel: _selectedFood!.isRecipe
                        ? context.l10n.recipeLogged
                        : context.l10n.foodLogged,
                  )
                else
                  ElevatedButton(
                    onPressed: _saving || _validQuantity == null
                        ? null
                        : _draft.isEmpty
                            ? _save
                            : () => _stageFood(review: true),
                    child: Text(
                      _saving
                          ? context.l10n.logging
                          : _editingIndex != null
                              ? context.l10n.updatePortion
                              : _draft.isEmpty
                                  ? context.l10n.addToLog
                                  : context.l10n.addToMeal,
                    ),
                  ),
                if (_editingIndex == null)
                  TextButton.icon(
                    onPressed: _saving || _validQuantity == null
                        ? null
                        : () => _stageFood(review: false),
                    icon: const Icon(Icons.playlist_add_rounded),
                    label: Text(context.l10n.addAnotherFood),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
      ],
    );
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: _selectedFood == null
          ? content
          : SafeArea(
              top: false,
              child: SingleChildScrollView(child: content),
            ),
    );
  }

  Widget _buildAtTablePicker(
    BuildContext context,
    List<Food> foods,
    double keyboard,
    bool isLoading,
  ) {
    final colors = AppColorScheme.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: SafeArea(
        top: false,
        child: FractionallySizedBox(
          heightFactor: 0.83,
          child: CustomScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(19, 10, 19, 0),
                sliver: SliverList.list(
                  children: [
                    Center(
                      child: Container(
                        width: 35,
                        height: 4,
                        decoration: BoxDecoration(
                          color: colors.border,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 13),
                    AtTableSheetTitle(
                      title: context.l10n.logFood,
                      closeLabel: context.l10n.closeFoodLog,
                      onClose: () => Navigator.pop(context),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _searchCtrl,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: context.l10n.searchFoodsRecipes,
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _search.isEmpty
                            ? null
                            : IconButton(
                                tooltip: context.l10n.clearSearch,
                                onPressed: () {
                                  _searchCtrl.clear();
                                  setState(() => _search = '');
                                },
                                icon: const Icon(Icons.close, size: 18),
                              ),
                      ),
                      onChanged: (value) => setState(() => _search = value),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 10),
                              minimumSize: const Size.fromHeight(48),
                            ),
                            onPressed: _scan,
                            icon: const Icon(Icons.qr_code_scanner_rounded,
                                size: 20),
                            label: Text(context.l10n.scanBarcodeCompact),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: colors.textPrimary,
                              side: BorderSide(color: colors.border),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 10),
                              minimumSize: const Size.fromHeight(48),
                            ),
                            onPressed: _newFood,
                            icon: const Icon(Icons.add, size: 20),
                            label: Text(context.l10n.newFood2),
                          ),
                        ),
                      ],
                    ),
                    if (_draft.isNotEmpty) _reviewButton(),
                    const SizedBox(height: 21),
                    Text(
                        _search.trim().isEmpty
                            ? context.l10n.yourFoods
                            : context.l10n.searchResults,
                        style: AtTable.display(context, 31)),
                    const SizedBox(height: 7),
                  ],
                ),
              ),
              if (foods.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Center(
                      child: isLoading
                          ? const CircularProgressIndicator()
                          : Text(
                              _search.trim().isEmpty
                                  ? context.l10n.yourFoodLibraryIsEmpty
                                  : context.l10n.noFoodsFound,
                              style: TextStyle(color: colors.textMuted),
                            ),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(19, 0, 19, 14),
                  sliver: SliverList.separated(
                    itemCount: foods.length,
                    separatorBuilder: (_, __) =>
                        const Divider(height: 1, indent: 54),
                    itemBuilder: (_, index) {
                      final food = foods[index];
                      final protein = context.l10n.valueGProtein(
                          (context.number(food.protein)).toString());
                      return ListTile(
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 3),
                        minVerticalPadding: 8,
                        horizontalTitleGap: 10,
                        leading:
                            AtTableFoodMark(category: food.category, size: 40),
                        title: Text(
                          foodName(context, food),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          [
                            if (food.brand?.trim().isNotEmpty ?? false)
                              food.brand!,
                            protein
                          ].join(' · '),
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: colors.textMuted),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text('${context.number(food.kcal)} kcal',
                                    style: TextStyle(
                                        color: colors.kcalColor,
                                        fontWeight: FontWeight.w700)),
                                Text(
                                    food.unit == 'perServing'
                                        ? context.l10n.perServing
                                        : context.l10n.per100G,
                                    style: theme.textTheme.bodySmall),
                              ],
                            ),
                            const SizedBox(width: 4),
                            Icon(Icons.chevron_right_rounded,
                                color: colors.textMuted, size: 18),
                          ],
                        ),
                        onTap: () => _selectFood(food),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PreviewMacro extends StatelessWidget {
  const _PreviewMacro(this.label, this.value, this.color);
  final String label;
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value.round().toString(),
          style: TextStyle(
              fontWeight: FontWeight.w700, fontSize: 15, color: color),
        ),
        Text(label,
            style: TextStyle(
                fontSize: 10, color: AppColorScheme.of(context).textMuted)),
      ],
    );
  }
}

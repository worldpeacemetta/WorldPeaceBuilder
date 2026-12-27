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

void showAddEntrySheet(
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
  showModalBottomSheet(
    context: context,
    useRootNavigator: true,
    useSafeArea: atTable,
    isScrollControlled: true,
    backgroundColor: cardColor,
    shape: RoundedRectangleBorder(
      borderRadius:
          BorderRadius.vertical(top: Radius.circular(atTable ? 30 : 20)),
    ),
    builder: (ctx) => UncontrolledProviderScope(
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
    ),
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

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  static String _formatQty(double qty) {
    if (qty == qty.roundToDouble()) return qty.round().toString();
    return qty
        .toStringAsFixed(2)
        .replaceAll(RegExp(r'0+$'), '')
        .replaceAll(RegExp(r'\.$'), '');
  }

  MacroValues get _preview {
    if (_selectedFood == null) return const MacroValues();
    final qty = _validQuantity ?? 0;
    return _selectedFood!.scaledMacros(qty);
  }

  double? get _validQuantity {
    final qty = double.tryParse(_qtyCtrl.text);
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
        const SnackBar(content: Text('Failed to add entry. Try again.')),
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
      _qtyCtrl.text = _formatQty(item.qty);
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
      decoration: const InputDecoration(labelText: 'Meal'),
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
                          mealLabels[meal]!,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  )
                : Text(mealLabels[meal]!),
          ),
      ],
      onChanged: enabled ? (meal) => setState(() => _meal = meal!) : null,
    );
  }

  Widget _ideaPicker() {
    final options = widget.ideas![_meal]!;
    final idea = options[_ideaIndex];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(idea.occurrences == 1
          ? 'Logged once before'
          : 'Logged ${idea.occurrences} times before'),
      Wrap(spacing: 6, children: [
        for (final slot in kSmartInsightMealSlots)
          if (widget.ideas![slot]?.isNotEmpty == true)
            ChoiceChip(
                label: Text(mealLabels[slot]!),
                selected: slot == _meal,
                showCheckmark: false,
                onSelected: (_) => setState(() => _selectIdea(slot, 0))),
      ]),
      Row(children: [
        Expanded(
            child: Semantics(
                label: 'Idea ${_ideaIndex + 1} of ${options.length}',
                child: Row(children: [
                  for (int i = 0; i < options.length; i++)
                    Icon(Icons.circle,
                        size: 12,
                        color: i == _ideaIndex
                            ? Theme.of(context).colorScheme.primary
                            : Theme.of(context).colorScheme.outline)
                ]))),
        if (options.length > 1)
          TextButton(
              onPressed: () =>
                  setState(() => _selectIdea(_meal, _ideaIndex + 1)),
              child: const Text('Another idea →')),
        PopupMenuButton<String>(
            tooltip: 'Suggestion feedback',
            onSelected: (action) {
              final editor = ref.read(settingsProvider.notifier);
              if (action == 'hide') {
                editor.setComboBlocked(_meal, idea.comboKey);
              } else {
                editor.setComboReduced(_meal, idea.comboKey);
              }
              Navigator.pop(context);
            },
            itemBuilder: (_) => const [
                  PopupMenuItem(
                      value: 'less', child: Text('Suggest less often')),
                  PopupMenuItem(
                      value: 'hide', child: Text("Don’t suggest again")),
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
    Widget line(
            String label, double from, double to, double target, String unit) =>
        Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 10,
                children: [
                  Text(label),
                  Text(
                      '${AtTable.number(from)} → ${AtTable.number(to)} / ${AtTable.number(target)} $unit')
                ]));
    return Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            borderRadius: BorderRadius.circular(14)),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('After $_meal', style: AtTable.display(context, 24)),
          line('Energy', before.kcal, after.kcal, goals.kcal, 'kcal'),
          line('Protein', before.protein, after.protein, goals.protein, 'g'),
          line('Carbs', before.carbs, after.carbs, goals.carbs, 'g'),
          line('Fat', before.fat, after.fat, goals.fat, 'g'),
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
            child: Text('To round out your meal',
                style: AtTable.display(context, 26)),
          ),
          IconButton(
            tooltip: 'Dismiss suggestion',
            onPressed: () => setState(() => _dismissed = true),
            icon: const Icon(Icons.close, size: 18),
          ),
        ]),
        Text(item.food.displayName,
            style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text(
          '${_formatQty(item.qty)} ${item.food.unit == "perServing" ? "serv." : "g"}'
          ' · +${AtTable.number(item.macros.kcal)} kcal'
          ' · +${AtTable.number(item.macros.protein)} g protein',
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
                label: const Text('Add to meal'),
              ),
              if (options.length > 1)
                TextButton(
                  onPressed: () => setState(() => _extraIndex++),
                  child: const Text('Another idea →'),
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
                      title: 'Review meal',
                      closeLabel: 'Close meal draft',
                      onClose: () => Navigator.pop(context),
                    )
                  else
                    Row(
                      children: [
                        Expanded(
                            child: Text('Review meal',
                                style: Theme.of(context).textTheme.titleLarge)),
                        IconButton(
                          tooltip: 'Close meal draft',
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
                  if (_browsing)
                    Text(
                        'From your journal · Tap a food to adjust its portion.',
                        style: TextStyle(color: colors.textMuted)),
                  const SizedBox(height: 10),
                  for (final (index, item) in _draft.indexed) ...[
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(item.food.displayName),
                      subtitle: Text(
                        '${_formatQty(item.qty)} ${item.food.unit == 'perServing' ? 'serv.' : 'g'}',
                      ),
                      onTap: canEdit ? () => _editPortion(index) : null,
                      trailing: canEdit
                          ? IconButton(
                              tooltip: 'Remove ${item.food.name}',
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
                  const SizedBox(height: 12),
                  Text(
                    '${AtTable.number(totals.kcal)} kcal · ${AtTable.number(totals.protein)} g protein',
                    style: TextStyle(
                        color: colors.kcalColor, fontWeight: FontWeight.w700),
                  ),
                  if (widget.ideas != null) _projection(totals),
                  if (canEdit && widget.ideas == null) _completion(_draft),
                  if (canEdit)
                    TextButton.icon(
                      onPressed: () => setState(() => _reviewing = false),
                      icon: const Icon(Icons.add),
                      label: const Text('Add another food'),
                    ),
                  if (_saveFailed)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                          'Could not confirm the save. Retry to finish logging this meal.'),
                    ),
                  const SizedBox(height: 8),
                  if (widget.atTable)
                    AtTableCommitButton(
                      label: _saveFailed
                          ? 'Retry save'
                          : widget.ideas != null
                              ? 'Log $_meal · ${AtTable.number(totals.kcal)} kcal'
                              : 'Log ${_draft.length} ${_draft.length == 1 ? 'food' : 'foods'}',
                      onPressed: _saveMeal,
                      saving: _saving,
                      confirmed: _confirmed,
                      logging: true,
                      confirmationLabel:
                          _draft.length == 1 ? 'Food logged' : 'Meal logged',
                    )
                  else
                    FilledButton(
                      onPressed: _saving ? null : _saveMeal,
                      child: Text(_saving
                          ? 'Logging…'
                          : _saveFailed
                              ? 'Retry save'
                              : 'Log ${_draft.length} ${_draft.length == 1 ? 'food' : 'foods'}'),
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
        child: Text('Review meal (${_draft.length})'),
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
                f.name.toLowerCase().contains(query) ||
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
              title: 'Log food',
              closeLabel: 'Close food log',
              onClose: () => Navigator.pop(context),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
            child: Row(
              children: [
                Text(
                  'Log Food',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                IconButton(
                  onPressed: _scan,
                  tooltip: 'Scan barcode',
                  icon: const Icon(Icons.qr_code_scanner_rounded, size: 20),
                ),
                TextButton.icon(
                  onPressed: _newFood,
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('New Food'),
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
              decoration: const InputDecoration(
                hintText: 'Search foods…',
                prefixIcon: Icon(Icons.search, size: 18),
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
                        child: Text('No foods found',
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
                          title: Text(f.displayName,
                              style: const TextStyle(fontSize: 14)),
                          subtitle: Text(
                            '${f.kcal.round()} kcal · P ${f.protein.round()}g',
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
                    _selectedFood!.displayName,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 15),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  tooltip: 'Change selected food',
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
                          ? 'Grams'
                          : 'Servings',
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
                  _PreviewMacro('Protein', _preview.protein, cs.proteinColor),
                  _PreviewMacro('Carbs', _preview.carbs, cs.carbsColor),
                  _PreviewMacro('Fat', _preview.fat, cs.fatColor),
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
                        ? 'Log recipe'
                        : 'Log this food',
                    onPressed: _validQuantity == null ? null : _save,
                    saving: _saving,
                    confirmed: _confirmed,
                    logging: true,
                    confirmationLabel: _selectedFood!.isRecipe
                        ? 'Recipe logged'
                        : 'Food logged',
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
                          ? 'Logging…'
                          : _editingIndex != null
                              ? 'Update portion'
                              : _draft.isEmpty
                                  ? 'Add to Log'
                                  : 'Add to meal',
                    ),
                  ),
                if (_editingIndex == null)
                  TextButton.icon(
                    onPressed: _saving || _validQuantity == null
                        ? null
                        : () => _stageFood(review: false),
                    icon: const Icon(Icons.playlist_add_rounded),
                    label: const Text('Add another food'),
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
                      title: 'Log food',
                      closeLabel: 'Close food log',
                      onClose: () => Navigator.pop(context),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _searchCtrl,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: 'Search foods & recipes',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _search.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Clear search',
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
                            label: const Text('Scan barcode'),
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
                            label: const Text('New food'),
                          ),
                        ),
                      ],
                    ),
                    if (_draft.isNotEmpty) _reviewButton(),
                    const SizedBox(height: 21),
                    Text(
                        _search.trim().isEmpty
                            ? 'Your foods'
                            : 'Search results',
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
                                  ? 'Your food library is empty.'
                                  : 'No foods found',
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
                      final basis =
                          food.unit == 'perServing' ? 'serving' : '100 g';
                      final protein =
                          '${AtTable.number(food.protein)} g protein';
                      return ListTile(
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 3),
                        minVerticalPadding: 8,
                        horizontalTitleGap: 10,
                        leading:
                            AtTableFoodMark(category: food.category, size: 40),
                        title: Text(
                          food.name,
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
                                Text('${AtTable.number(food.kcal)} kcal',
                                    style: TextStyle(
                                        color: colors.kcalColor,
                                        fontWeight: FontWeight.w700)),
                                Text('per $basis',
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

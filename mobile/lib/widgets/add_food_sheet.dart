import '../l10n/food_localization.dart';
import '../l10n/localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../core/utils.dart';
import '../models/food.dart';
import '../providers/date_provider.dart';
import '../providers/foods_provider.dart';
import '../providers/visual_style_provider.dart';
import '../theme.dart';
import 'add_entry_sheet.dart';
import 'add_recipe_sheet.dart';
import 'at_table_commit_button.dart';
import 'at_table.dart';
import 'food_detail/at_table_food_mark.dart';
import 'barcode_scanner_sheet.dart';
import 'food_saved_sheet.dart';
import 'form_keyboard_lifecycle.dart';

void showAddFoodSheet(
  BuildContext context,
  WidgetRef ref, {
  Food? existing,
  Map<String, dynamic>? scannedData,
  bool startWithRecipe = false,
  String? logDate,
  ValueChanged<Food>? onFoodCreated,
}) {
  final container = ProviderScope.containerOf(context);
  final atTable = ref.read(visualStyleProvider) == VisualStyle.atTable;
  showModalBottomSheet(
    context: context,
    useRootNavigator: atTable,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).extension<AppColorScheme>()!.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => ProviderScope(
      parent: container,
      child: FormKeyboardLifecycle(
        child: _AddFoodSheet(
          existing: existing,
          scannedData: scannedData,
          startWithRecipe: startWithRecipe,
          logDate: logDate,
          onFoodCreated: onFoodCreated,
          parentContext: context,
          parentRef: ref,
        ),
      ),
    ),
  );
}

class _AddFoodSheet extends ConsumerStatefulWidget {
  const _AddFoodSheet({
    this.existing,
    this.scannedData,
    required this.startWithRecipe,
    this.logDate,
    this.onFoodCreated,
    required this.parentContext,
    required this.parentRef,
  });
  final Food? existing;
  final Map<String, dynamic>? scannedData;
  final bool startWithRecipe;
  final String? logDate;
  final ValueChanged<Food>? onFoodCreated;
  final BuildContext parentContext;
  final WidgetRef parentRef;

  @override
  ConsumerState<_AddFoodSheet> createState() => _AddFoodSheetState();
}

class _AddFoodSheetState extends ConsumerState<_AddFoodSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _brandCtrl;
  late final TextEditingController _kcalCtrl;
  late final TextEditingController _proteinCtrl;
  late final TextEditingController _carbsCtrl;
  late final TextEditingController _fatCtrl;
  late final TextEditingController _servingCtrl;
  late String _unit;
  late String? _category;
  bool _saving = false;
  bool _confirmed = false;
  bool _scanned = false;
  final _scannedPer100g = <TextEditingController, double?>{};

  bool get _convertsServing => _scannedPer100g.isNotEmpty;
  double? get _servingGrams {
    final grams = _parseDecimal(_servingCtrl.text);
    return grams != null && grams > 0 ? grams : null;
  }

  String _tab = 'food'; // 'food' | 'recipe'  (new-food mode only)

  @override
  void initState() {
    super.initState();
    final f = widget.existing;
    final s = widget.scannedData;
    if (f == null && s == null && widget.startWithRecipe) _tab = 'recipe';
    _nameCtrl =
        TextEditingController(text: f?.name ?? (s?['name'] as String?) ?? '');
    _brandCtrl =
        TextEditingController(text: f?.brand ?? (s?['brand'] as String?) ?? '');
    _kcalCtrl = TextEditingController(text: _formatForInput(f?.kcal));
    _proteinCtrl = TextEditingController(text: _formatForInput(f?.protein));
    _carbsCtrl = TextEditingController(text: _formatForInput(f?.carbs));
    _fatCtrl = TextEditingController(text: _formatForInput(f?.fat));
    _servingCtrl =
        TextEditingController(text: f?.servingSize?.toString() ?? '');
    _unit = f?.unit ?? 'per100g';
    final cat = f?.category;
    _category = (cat != null && foodCategories.contains(cat)) ? cat : null;
    if (s != null && f == null) _applyScan(s);
  }

  bool _localizedInitialValues = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_localizedInitialValues) return;
    _localizedInitialValues = true;
    final food = widget.existing;
    if (food != null) _nameCtrl.text = foodName(context, food);
    if (context.l10n.localeName.startsWith('fr')) {
      for (final controller in [
        _kcalCtrl,
        _proteinCtrl,
        _carbsCtrl,
        _fatCtrl,
        _servingCtrl
      ]) {
        final value = parseDecimal(controller.text);
        if (value != null) {
          controller.text =
              context.formatNumber(value, decimals: 2, grouping: false);
        }
      }
    }
  }

  @override
  void dispose() {
    for (final c in [
      _nameCtrl,
      _brandCtrl,
      _kcalCtrl,
      _proteinCtrl,
      _carbsCtrl,
      _fatCtrl,
      _servingCtrl
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  static double? _parseDecimal(String input) {
    final value = parseDecimal(input.trim().replaceAll(',', '.'));
    return value != null && value.isFinite ? value : null;
  }

  String _formatForInput(num? value) {
    if (value == null) return '';
    return _localizedInitialValues
        ? context.formatNumber(value, decimals: 2, grouping: false)
        : value.toStringAsFixed(2);
  }

  void _applyScan(Map<String, dynamic> result) {
    _nameCtrl.text = result['name'] as String? ?? '';
    _brandCtrl.text = result['brand'] as String? ?? '';
    _unit = result['unit'] as String? ?? 'per100g';
    _scanned = true;
    final values = {
      _kcalCtrl: (result['kcal'] as num?)?.toDouble(),
      _proteinCtrl: (result['protein'] as num?)?.toDouble(),
      _carbsCtrl: (result['carbs'] as num?)?.toDouble(),
      _fatCtrl: (result['fat'] as num?)?.toDouble(),
    };
    _scannedPer100g.clear();
    if (_unit == 'per100g') {
      _scannedPer100g.addAll(values);
      _servingCtrl.clear();
    }
    for (final entry in values.entries) {
      entry.key.text = _formatForInput(entry.value);
    }
  }

  void _refreshScannedMacros() {
    final grams = _unit == 'perServing' ? _servingGrams : 100.0;
    for (final entry in _scannedPer100g.entries) {
      final per100g = entry.value;
      entry.key.text = _formatForInput(
        grams == null || per100g == null ? null : per100g * (grams / 100),
      );
    }
  }

  Future<void> _save() async {
    if (_saving ||
        _nameCtrl.text.trim().isEmpty ||
        (_convertsServing && _unit == 'perServing' && _servingGrams == null)) {
      return;
    }

    // Duplicate check — only for new foods, not edits
    if (widget.existing == null) {
      final name = _normalizeFoodName(_nameCtrl.text);
      final brand = _brandCtrl.text.trim().toLowerCase();
      final kcal = _parseDecimal(_kcalCtrl.text) ?? 0;
      final protein = _parseDecimal(_proteinCtrl.text) ?? 0;
      final carbs = _parseDecimal(_carbsCtrl.text) ?? 0;
      final fat = _parseDecimal(_fatCtrl.text) ?? 0;
      final allFoods = ref.read(foodListProvider);

      // Trigger on: name ≥75% similar, OR name >50% similar + macros ≥95% match
      Food? match;
      bool macroTriggered = false;
      for (final f in allFoods) {
        final sim =
            _nameSimilarity(name, _normalizeFoodName(foodName(context, f)));
        if (sim >= 0.75) {
          match = f;
          break;
        }
        if (sim > 0.50 && _macrosSimilar(f, kcal, protein, carbs, fat)) {
          match = f;
          macroTriggered = true;
          break;
        }
      }

      if (match != null && mounted) {
        final matchLabel = match.brand != null && match.brand!.isNotEmpty
            ? context.l10n.valueByValue(
                (foodName(context, match)).toString(), (match.brand).toString())
            : '"${foodName(context, match)}"';
        final isSameBrand = (match.brand ?? '').trim().toLowerCase() == brand;
        final subtitle = macroTriggered
            ? context.l10n.aFoodWithASimilarNameAndIdenticalMacros
            : isSameBrand
                ? context.l10n.anIdenticalFoodIsAlreadyInYourDatabase
                : context.l10n.aFoodWithThisNameAlreadyExistsDifferentBrand;
        final confirm = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(context.l10n.possibleDuplicate),
            content: Text(context.l10n.valueExistingValueSaveAnyway(
                (subtitle).toString(), (matchLabel).toString())),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(context.l10n.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(context.l10n.saveAnyway),
              ),
            ],
          ),
        );
        if (confirm != true || !mounted) return;
      }
    }

    setState(() => _saving = true);

    final data = {
      'name': _nameCtrl.text.trim(),
      'brand': _brandCtrl.text.trim().isEmpty ? null : _brandCtrl.text.trim(),
      'unit': _unit,
      'serving_size': _unit == 'perServing' ? _servingGrams : null,
      'kcal': _parseDecimal(_kcalCtrl.text) ?? 0,
      'protein': _parseDecimal(_proteinCtrl.text) ?? 0,
      'carbs': _parseDecimal(_carbsCtrl.text) ?? 0,
      'fat': _parseDecimal(_fatCtrl.text) ?? 0,
      'category': _category,
    };

    final parentCtx = widget.parentContext;

    if (widget.existing != null) {
      final atTable = ref.read(visualStyleProvider) == VisualStyle.atTable;
      final ok = await ref
          .read(foodsProvider.notifier)
          .updateFood(widget.existing!.id, data);
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      if (atTable && ok) {
        FocusScope.of(context).unfocus();
        setState(() => _confirmed = true);
        await Future<void>.delayed(atTableConfirmationDuration);
        if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      }
      if (!atTable || ok) Navigator.pop(context);
      if (!ok) {
        if (atTable) setState(() => _saving = false);
        if (parentCtx.mounted) {
          ScaffoldMessenger.of(parentCtx).showSnackBar(
            SnackBar(content: Text(context.l10n.failedToSaveFood)),
          );
        }
      }
    } else {
      final newFood = await ref.read(foodsProvider.notifier).addFood(data);
      if (mounted && parentCtx.mounted) {
        Navigator.pop(context);
        if (newFood == null) {
          ScaffoldMessenger.of(parentCtx).showSnackBar(
            SnackBar(content: Text(context.l10n.failedToSaveFood)),
          );
        } else {
          await _afterCreate(newFood);
        }
      }
    }
  }

  Future<void> _afterCreate(Food food) async {
    final onFoodCreated = widget.onFoodCreated;
    final parent = widget.parentContext;
    final parentRef = widget.parentRef;
    final date = widget.logDate ?? todayISO();
    if (!parent.mounted) return;
    final logNow = await showFoodSavedSheet(
      parent,
      food,
      atTable: parentRef.read(visualStyleProvider) == VisualStyle.atTable,
      returnToLog: onFoodCreated != null,
    );
    if (!parent.mounted) return;
    if (onFoodCreated != null) {
      onFoodCreated(food);
    } else if (logNow) {
      setAllDates(parentRef, date);
      showAddEntrySheet(parent, parentRef, date, preselectedFood: food);
    }
  }

  Future<void> _scanBarcode() async {
    final result = await showBarcodeScannerSheet(context);
    if (result == null || !mounted) return;
    setState(() => _applyScan(result));
  }

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    final isEdit = widget.existing != null;
    final atTable = ref.watch(visualStyleProvider) == VisualStyle.atTable;

    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.85,
        maxChildSize: 0.95,
        builder: (ctx, scrollCtrl) => Column(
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
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      isEdit
                          ? (widget.existing!.isRecipe
                              ? context.l10n.editRecipe
                              : context.l10n.editFood)
                          : (_tab == 'recipe'
                              ? context.l10n.newRecipe2
                              : context.l10n.newFood),
                      style: atTable
                          ? AtTable.display(context, 34)
                          : Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  TextButton(
                    onPressed: Navigator.of(context).pop,
                    child: Text(context.l10n.cancel),
                  ),
                ],
              ),
            ),
            // Tab toggle (new food mode only)
            if (!isEdit)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: SegmentedButton<String>(
                  segments: [
                    ButtonSegment(
                        value: 'food', label: Text(context.l10n.newFood)),
                    ButtonSegment(
                        value: 'recipe', label: Text(context.l10n.newRecipe2)),
                  ],
                  selected: {_tab},
                  onSelectionChanged: (v) => setState(() => _tab = v.first),
                ),
              ),
            Expanded(
              child: ListView(
                controller: scrollCtrl,
                padding: EdgeInsets.fromLTRB(16, atTable ? 9 : 0, 16, 0),
                children: [
                  // ── Recipe edit form ──────────────────────────────────
                  if (isEdit && widget.existing!.isRecipe) ...[
                    AddRecipeForm(
                      existing: widget.existing,
                      onSaved: (_) => Navigator.of(context).pop(),
                    ),
                    // ── Recipe creation form ──────────────────────────────
                  ] else if (!isEdit && _tab == 'recipe') ...[
                    AddRecipeForm(
                      onSaved: (food) {
                        if (!mounted) return;
                        Navigator.of(context).pop();
                        _afterCreate(food);
                      },
                    ),
                  ] else ...[
                    // ── Barcode hero (new food only) ──────────────────────
                    if (!isEdit) ...[
                      _BarcodeScanHero(
                        scanned: _scanned,
                        onTap: _scanBarcode,
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          const Expanded(child: Divider(endIndent: 12)),
                          Text(
                            _scanned
                                ? context.l10n.reviewSave
                                : context.l10n.orEnterManually,
                            style: TextStyle(
                              fontSize: 12,
                              color: cs.textMuted,
                            ),
                          ),
                          const Expanded(child: Divider(indent: 12)),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],

                    // ── Manual form ───────────────────────────────────────
                    _field(context.l10n.name, _nameCtrl),
                    const SizedBox(height: 12),
                    _field(context.l10n.brandOptional, _brandCtrl),
                    const SizedBox(height: 12),

                    SegmentedButton<String>(
                      segments: [
                        ButtonSegment(
                            value: 'per100g',
                            label: Text(context.l10n.per100G2)),
                        ButtonSegment(
                            value: 'perServing',
                            label: Text(context.l10n.perServing2)),
                      ],
                      selected: {_unit},
                      onSelectionChanged: (selection) {
                        setState(() {
                          _unit = selection.first;
                          _refreshScannedMacros();
                        });
                      },
                    ),
                    if (_unit == 'perServing') ...[
                      const SizedBox(height: 12),
                      _field(context.l10n.servingSizeG, _servingCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          onChanged: _convertsServing
                              ? (_) => setState(_refreshScannedMacros)
                              : null,
                          helperText: _convertsServing
                              ? context
                                  .l10n.enterGramsToCalculateMacrosPerServing
                              : null),
                    ],
                    const SizedBox(height: 16),

                    Row(
                      children: [
                        Expanded(
                            child: _macroField(context.l10n.calories, _kcalCtrl,
                                AppColorScheme.of(context).kcalColor, 'kcal')),
                        const SizedBox(width: 10),
                        Expanded(
                            child: _macroField(context.l10n.protein,
                                _proteinCtrl, cs.proteinColor, 'g')),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                            child: _macroField(context.l10n.carbs, _carbsCtrl,
                                cs.carbsColor, 'g')),
                        const SizedBox(width: 10),
                        Expanded(
                            child: _macroField(
                                context.l10n.fat, _fatCtrl, cs.fatColor, 'g')),
                      ],
                    ),
                    const SizedBox(height: 16),

                    DropdownButtonFormField<String?>(
                      value: _category,
                      isExpanded: atTable,
                      decoration: InputDecoration(
                          labelText: context.l10n.categoryOptional),
                      items: [
                        DropdownMenuItem<String?>(
                            value: null, child: Text(context.l10n.none)),
                        ...foodCategories.map((c) => DropdownMenuItem<String?>(
                              value: c,
                              child: atTable
                                  ? Row(
                                      children: [
                                        AtTableFoodMark(category: c, size: 32),
                                        const SizedBox(width: 8),
                                        Flexible(
                                          child: Text(
                                            localizedCategoryLabels(
                                                    context)[c] ??
                                                c,
                                            style:
                                                const TextStyle(fontSize: 13),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    )
                                  : Text(
                                      '${categoryEmojis[c] ?? ''} ${localizedCategoryLabels(context)[c] ?? c}',
                                      style: const TextStyle(fontSize: 13),
                                    ),
                            )),
                      ],
                      onChanged: (v) => setState(() => _category = v),
                    ),
                    const SizedBox(height: 24),

                    if (atTable && isEdit)
                      AtTableCommitButton(
                        label: context.l10n.saveChanges,
                        onPressed: _convertsServing &&
                                _unit == 'perServing' &&
                                _servingGrams == null
                            ? null
                            : _save,
                        saving: _saving,
                        confirmed: _confirmed,
                      )
                    else
                      ElevatedButton(
                        onPressed: _saving ||
                                (_convertsServing &&
                                    _unit == 'perServing' &&
                                    _servingGrams == null)
                            ? null
                            : _save,
                        child: _saving
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2))
                            : Text(isEdit
                                ? context.l10n.saveChanges
                                : context.l10n.saveFood),
                      ),
                    const SizedBox(height: 24),
                  ], // end else (food form)
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(
    String label,
    TextEditingController ctrl, {
    TextInputType keyboardType = TextInputType.text,
    ValueChanged<String>? onChanged,
    String? helperText,
  }) {
    return TextField(
      controller: ctrl,
      keyboardType: keyboardType,
      onChanged: onChanged,
      decoration: InputDecoration(labelText: label, helperText: helperText),
    );
  }

  Widget _macroField(
      String label, TextEditingController ctrl, Color color, String unit) {
    return TextField(
      controller: ctrl,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      onChanged: _convertsServing && _unit == 'per100g'
          ? (value) => _scannedPer100g[ctrl] = _parseDecimal(value)
          : null,
      decoration: InputDecoration(
        labelText: '$label ($unit)',
        labelStyle: TextStyle(color: color.withValues(alpha: 0.8)),
      ),
    );
  }
}

// ── Duplicate detection helpers ───────────────────────────────────────────────

/// Lowercase + collapse unicode variants (°→o) + strip non-alphanumeric + collapse spaces.
String _normalizeFoodName(String s) => s
    .toLowerCase()
    .replaceAll('°', 'o')
    .replaceAll(RegExp(r'[^a-z0-9 ]'), '')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// Levenshtein edit distance.
int _editDistance(String a, String b) {
  final m = a.length, n = b.length;
  final dp = List.generate(m + 1, (_) => List.filled(n + 1, 0));
  for (var i = 0; i <= m; i++) {
    dp[i][0] = i;
  }
  for (var j = 0; j <= n; j++) {
    dp[0][j] = j;
  }
  for (var i = 1; i <= m; i++) {
    for (var j = 1; j <= n; j++) {
      dp[i][j] = a[i - 1] == b[j - 1]
          ? dp[i - 1][j - 1]
          : 1 +
              [dp[i - 1][j], dp[i][j - 1], dp[i - 1][j - 1]]
                  .reduce((x, y) => x < y ? x : y);
    }
  }
  return dp[m][n];
}

/// Returns 0..1 name similarity (1 = identical). Both inputs should already
/// be [_normalizeFoodName]d.
double _nameSimilarity(String a, String b) {
  if (a == b) return 1.0;
  final maxLen = a.length > b.length ? a.length : b.length;
  if (maxLen == 0) return 1.0;
  return 1.0 - _editDistance(a, b) / maxLen;
}

/// True when every macro in [f] is within 5% of the supplied values.
bool _macrosSimilar(
    Food f, double kcal, double protein, double carbs, double fat) {
  return _macroClose(f.kcal, kcal) &&
      _macroClose(f.protein, protein) &&
      _macroClose(f.carbs, carbs) &&
      _macroClose(f.fat, fat);
}

bool _macroClose(double a, double b) {
  if (a == b) return true;
  final larger = a > b ? a : b;
  if (larger == 0) return false; // one is 0, the other isn't
  return (a - b).abs() / larger <= 0.05;
}

// ── Barcode hero button ────────────────────────────────────────────────────────

class _BarcodeScanHero extends StatelessWidget {
  const _BarcodeScanHero({required this.scanned, required this.onTap});
  final bool scanned;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 20),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              cs.proteinColor.withValues(alpha: 0.18),
              cs.proteinColor.withValues(alpha: 0.06),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: scanned
                ? cs.proteinColor.withValues(alpha: 0.6)
                : cs.proteinColor.withValues(alpha: 0.35),
            width: 1.5,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: cs.proteinColor.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                scanned
                    ? Icons.check_circle_rounded
                    : Icons.qr_code_scanner_rounded,
                color: cs.proteinColor,
                size: 30,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    scanned
                        ? context.l10n.scannedSuccessfully
                        : context.l10n.scanBarcode2,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: scanned ? cs.proteinColor : cs.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    scanned
                        ? context.l10n.reviewTheDetailsBelowThenSave
                        : context
                            .l10n.pointYourCameraAtAProductBarcodeForInstant,
                    style: TextStyle(
                      fontSize: 12,
                      color: cs.textMuted,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            if (!scanned)
              Icon(
                Icons.chevron_right_rounded,
                color: cs.proteinColor.withValues(alpha: 0.7),
                size: 22,
              ),
          ],
        ),
      ),
    );
  }
}

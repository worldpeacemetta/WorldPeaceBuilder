import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../core/utils.dart';
import '../../providers/settings_provider.dart';
import '../../theme.dart';
import '../../widgets/at_table.dart';
import '../../widgets/at_table_commit_button.dart';
import '../../widgets/mode_pill.dart';
import 'profile_appearance.dart';

class DailyGoalsScreen extends ConsumerWidget {
  const DailyGoalsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final today = todayISO();
    final mode = settings.modeEntryForDate(today);
    return ProfileAppearance(
      builder: (context, atTable) {
        final goalsSettings = atTable
            ? settings.copyWith(
                setupMode: mode['setup'],
                dualProfile: mode['profile'],
              )
            : settings;
        return ProfileSettingsPage(
          title: 'Daily Goals',
          atTable: atTable,
          children: [
            // ── Setup mode ────────────────────────────────────────────────────
            ProfileSectionLabel('Goal Mode', atTable: atTable),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (atTable)
                      _activeModeTile(context, ref, goalsSettings)
                    else
                      DropdownButtonFormField<String>(
                        value: settings.setupMode,
                        decoration:
                            const InputDecoration(labelText: 'Setup Mode'),
                        items: setupModes
                            .map((m) => DropdownMenuItem(
                                  value: m,
                                  child: Text(setupModeLabels[m] ?? m),
                                ))
                            .toList(),
                        onChanged: (v) => ref
                            .read(settingsProvider.notifier)
                            .update(settings.copyWith(setupMode: v)),
                      ),
                    if (goalsSettings.setupMode == 'dual') ...[
                      const SizedBox(height: 14),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(
                              value: 'train', label: Text('Train Day')),
                          ButtonSegment(value: 'rest', label: Text('Rest Day')),
                        ],
                        selected: {goalsSettings.dualProfile},
                        onSelectionChanged: (selection) async {
                          final notifier = ref.read(settingsProvider.notifier);
                          if (atTable) {
                            await notifier.setDateOverride(
                              todayISO(),
                              'dual',
                              selection.single,
                            );
                          } else {
                            await notifier.update(
                              settings.copyWith(dualProfile: selection.single),
                            );
                          }
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            // ── Goals editor ──────────────────────────────────────────────────
            ProfileSectionLabel(
              goalsSettings.setupMode == 'dual'
                  ? 'Targets — ${goalsSettings.dualProfile == 'train' ? 'Train Day' : 'Rest Day'}'
                  : 'Targets — ${setupModeLabels[goalsSettings.setupMode] ?? goalsSettings.setupMode}',
              atTable: atTable,
            ),
            _GoalsEditor(settings: goalsSettings, atTable: atTable),

            const SizedBox(height: 32),
          ],
        );
      },
    );
  }

  Widget _activeModeTile(
      BuildContext context, WidgetRef ref, AppSettings settings) {
    final colors = AppColorScheme.of(context);
    final mode = setupModeLabels[settings.setupMode] ?? settings.setupMode;
    return Material(
      color: colors.bg,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colors.border),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
        leading: Icon(
          modeIcon(settings.setupMode == 'dual'
              ? (settings.dualProfile == 'rest' ? 'Rest Day' : 'Train Day')
              : mode),
          color: colors.kcalColor,
        ),
        title: Text(mode, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: const Text('Active goal mode'),
        trailing: const Icon(Icons.keyboard_arrow_down_rounded),
        onTap: () => _showGoalModeSheet(context, ref, settings),
      ),
    );
  }

  Future<void> _showGoalModeSheet(
    BuildContext context,
    WidgetRef ref,
    AppSettings settings,
  ) async {
    final colors = AppColorScheme.of(context);
    var selected = settings.setupMode;
    var profile = settings.dualProfile;
    var saving = false;
    var confirmed = false;
    String? error;

    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: colors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(19, 0, 19, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AtTableSheetTitle(
                  title: 'Goal mode',
                  closeLabel: 'Close goal mode',
                  onClose: () => Navigator.pop(context),
                ),
                const SizedBox(height: 10),
                Text(
                  'Applies from today until your next scheduled change.',
                  style: TextStyle(color: colors.textMuted),
                ),
                const SizedBox(height: 15),
                AbsorbPointer(
                  absorbing: saving,
                  child: AtTableGoalModeOptions(
                    selected: selected,
                    dualProfile: profile,
                    onSelected: (mode) => setState(() => selected = mode),
                  ),
                ),
                if (selected == 'dual') ...[
                  const SizedBox(height: 12),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'train', label: Text('Train Day')),
                      ButtonSegment(value: 'rest', label: Text('Rest Day')),
                    ],
                    selected: {profile},
                    onSelectionChanged: saving
                        ? null
                        : (value) => setState(() => profile = value.single),
                  ),
                ],
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      error!,
                      style:
                          TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                  ),
                const SizedBox(height: 12),
                AtTableCommitButton(
                  label: 'Apply from today',
                  confirmationLabel: 'Goal mode applied',
                  oliveConfirmation: true,
                  saving: saving,
                  confirmed: confirmed,
                  onPressed: () async {
                    if (saving || !ref.context.mounted) return;
                    final notifier = ref.read(settingsProvider.notifier);
                    setState(() {
                      saving = true;
                      error = null;
                    });
                    final result = await notifier.setDateOverride(
                      todayISO(),
                      selected,
                      profile,
                    );
                    if (!context.mounted ||
                        ModalRoute.of(context)?.isCurrent != true) {
                      return;
                    }
                    if (result != SettingsSaveResult.saved) {
                      setState(() {
                        saving = false;
                        error = result == SettingsSaveResult.savedLocally
                            ? 'Applied on this device. Could not sync. Try again.'
                            : 'Could not save your goal mode. Try again.';
                      });
                      return;
                    }
                    setState(() => confirmed = true);
                    await Future<void>.delayed(atTableConfirmationDuration);
                    if (context.mounted &&
                        ModalRoute.of(context)?.isCurrent == true) {
                      Navigator.pop(context);
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Goals editor ───────────────────────────────────────────────────────────────

class _GoalsEditor extends ConsumerStatefulWidget {
  const _GoalsEditor({required this.settings, required this.atTable});
  final AppSettings settings;
  final bool atTable;

  @override
  ConsumerState<_GoalsEditor> createState() => _GoalsEditorState();
}

class _GoalsEditorState extends ConsumerState<_GoalsEditor> {
  // Active-profile controllers (always used)
  late final TextEditingController _kcalCtrl;
  late final TextEditingController _proteinCtrl;
  late final TextEditingController _carbsCtrl;
  late final TextEditingController _fatCtrl;

  // Second-profile controllers (dual mode only — holds the other tab's values)
  late final TextEditingController _kcalCtrl2;
  late final TextEditingController _proteinCtrl2;
  late final TextEditingController _carbsCtrl2;
  late final TextEditingController _fatCtrl2;

  @override
  void initState() {
    super.initState();
    _kcalCtrl = TextEditingController();
    _proteinCtrl = TextEditingController();
    _carbsCtrl = TextEditingController();
    _fatCtrl = TextEditingController();
    _kcalCtrl2 = TextEditingController();
    _proteinCtrl2 = TextEditingController();
    _carbsCtrl2 = TextEditingController();
    _fatCtrl2 = TextEditingController();
    _loadAll(widget.settings);
  }

  /// Populate all controllers from [s] without losing edits.
  void _loadAll(AppSettings s) {
    _fillCtrl(s.activeGoals, _kcalCtrl, _proteinCtrl, _carbsCtrl, _fatCtrl);
    if (s.setupMode == 'dual') {
      final other =
          s.dualProfile == 'train' ? s.dualRestGoals : s.dualTrainGoals;
      _fillCtrl(other, _kcalCtrl2, _proteinCtrl2, _carbsCtrl2, _fatCtrl2);
    }
  }

  void _fillCtrl(MacroGoals g, TextEditingController k, TextEditingController p,
      TextEditingController c, TextEditingController f) {
    k.text = g.kcal.round().toString();
    p.text = g.protein.round().toString();
    c.text = g.carbs.round().toString();
    f.text = g.fat.round().toString();
  }

  MacroGoals _parse(TextEditingController k, TextEditingController p,
      TextEditingController c, TextEditingController f, MacroGoals fallback) {
    return MacroGoals(
      kcal: double.tryParse(k.text) ?? fallback.kcal,
      protein: double.tryParse(p.text) ?? fallback.protein,
      carbs: double.tryParse(c.text) ?? fallback.carbs,
      fat: double.tryParse(f.text) ?? fallback.fat,
    );
  }

  @override
  void didUpdateWidget(_GoalsEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldS = oldWidget.settings;
    final newS = widget.settings;

    if (oldS.setupMode != newS.setupMode) {
      // Mode changed entirely — reload everything
      _loadAll(newS);
    } else if (oldS.dualProfile != newS.dualProfile) {
      // Tab switched — swap active ↔ secondary controllers WITHOUT overwriting
      // active controllers (user's unsaved edits are preserved in ctrl2)
      final tmp = [
        _kcalCtrl.text,
        _proteinCtrl.text,
        _carbsCtrl.text,
        _fatCtrl.text
      ];
      _kcalCtrl.text = _kcalCtrl2.text;
      _proteinCtrl.text = _proteinCtrl2.text;
      _carbsCtrl.text = _carbsCtrl2.text;
      _fatCtrl.text = _fatCtrl2.text;
      _kcalCtrl2.text = tmp[0];
      _proteinCtrl2.text = tmp[1];
      _carbsCtrl2.text = tmp[2];
      _fatCtrl2.text = tmp[3];
    }
  }

  @override
  void dispose() {
    _kcalCtrl.dispose();
    _proteinCtrl.dispose();
    _carbsCtrl.dispose();
    _fatCtrl.dispose();
    _kcalCtrl2.dispose();
    _proteinCtrl2.dispose();
    _carbsCtrl2.dispose();
    _fatCtrl2.dispose();
    super.dispose();
  }

  Future<SettingsSaveResult> _save() {
    final s = widget.settings;
    final latest = ref.read(settingsProvider);
    final active =
        _parse(_kcalCtrl, _proteinCtrl, _carbsCtrl, _fatCtrl, s.activeGoals);
    AppSettings newSettings;
    switch (s.setupMode) {
      case 'dual':
        // Always save both profiles so neither tab's edits are lost
        final other = _parse(_kcalCtrl2, _proteinCtrl2, _carbsCtrl2, _fatCtrl2,
            s.dualProfile == 'train' ? s.dualRestGoals : s.dualTrainGoals);
        newSettings = s.dualProfile == 'train'
            ? latest.copyWith(dualTrainGoals: active, dualRestGoals: other)
            : latest.copyWith(dualRestGoals: active, dualTrainGoals: other);
      case 'bulking':
        newSettings = latest.copyWith(bulkingGoals: active);
      case 'cutting':
        newSettings = latest.copyWith(cuttingGoals: active);
      default:
        newSettings = latest.copyWith(maintenanceGoals: active);
    }
    return ref.read(settingsProvider.notifier).update(newSettings);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColorScheme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            if (widget.atTable)
              LayoutBuilder(builder: (context, constraints) {
                final columns = constraints.maxWidth < 220 ? 1 : 2;
                final width =
                    (constraints.maxWidth - 10 * (columns - 1)) / columns;
                return Wrap(
                  spacing: 10,
                  runSpacing: 12,
                  children: [
                    for (final (label, unit, controller, ink) in [
                      ('Calories', 'kcal', _kcalCtrl, colors.kcalColor),
                      ('Protein', 'g', _proteinCtrl, colors.proteinColor),
                      ('Carbs', 'g', _carbsCtrl, colors.carbsColor),
                      ('Fat', 'g', _fatCtrl, colors.fatColor),
                    ])
                      SizedBox(
                        width: width,
                        child: TextField(
                          controller: controller,
                          keyboardType: TextInputType.number,
                          style:
                              AtTable.display(context, 30).copyWith(color: ink),
                          decoration: InputDecoration(
                            labelText: label,
                            suffixText: unit,
                            floatingLabelBehavior: FloatingLabelBehavior.always,
                          ),
                        ),
                      ),
                  ],
                );
              })
            else ...[
              _goalField('Calories (kcal)', _kcalCtrl, colors.kcalColor),
              const SizedBox(height: 12),
              _goalField('Protein (g)', _proteinCtrl, colors.proteinColor),
              const SizedBox(height: 12),
              _goalField('Carbs (g)', _carbsCtrl, colors.carbsColor),
              const SizedBox(height: 12),
              _goalField('Fat (g)', _fatCtrl, colors.fatColor),
            ],
            const SizedBox(height: 20),
            ProfileSaveButton(
              atTable: widget.atTable,
              label: 'Save Goals',
              confirmationLabel: 'Goals saved',
              onSave: _save,
            ),
          ],
        ),
      ),
    );
  }

  Widget _goalField(String label, TextEditingController ctrl, Color color) {
    return TextField(
      controller: ctrl,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Padding(
          padding: const EdgeInsets.all(14),
          child: Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        ),
      ),
    );
  }
}

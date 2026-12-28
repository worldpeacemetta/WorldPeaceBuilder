import '../../core/utils.dart';
import '../../l10n/localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/settings_provider.dart';
import '../../theme.dart';
import '../../widgets/at_table.dart';
import 'profile_appearance.dart';

class BodyStatsScreen extends ConsumerStatefulWidget {
  const BodyStatsScreen({super.key});

  @override
  ConsumerState<BodyStatsScreen> createState() => _BodyStatsScreenState();
}

class _BodyStatsScreenState extends ConsumerState<BodyStatsScreen> {
  late final TextEditingController _ageCtrl;
  late final TextEditingController _heightCtrl;
  late final TextEditingController _weightCtrl;
  late final TextEditingController _bfCtrl;
  late String _sex;
  late String _activity;

  static const _activities = {
    'sedentary': 'Sedentary (desk job)',
    'light': 'Light (1–3×/week)',
    'moderate': 'Moderate (3–5×/week)',
    'active': 'Active (6–7×/week)',
    'very_active': 'Very active (2×/day)',
  };

  static const _sexOptions = {
    'male': 'Male',
    'female': 'Female',
    'other': 'Other / prefer not to say',
  };

  Map<String, String> get _activityOptions => {
        for (final option in _activities.entries)
          if (option.key == 'very_active' && _activity == 'athlete')
            'athlete': localizedLabel(context, option.value)
          else
            option.key: localizedLabel(context, option.value),
      };

  @override
  void initState() {
    super.initState();
    final b = ref.read(settingsProvider).bodyStats;
    _ageCtrl = TextEditingController(text: b.age?.toString() ?? '');
    _heightCtrl =
        TextEditingController(text: b.heightCm?.toStringAsFixed(0) ?? '');
    _weightCtrl =
        TextEditingController(text: b.weightKg?.toStringAsFixed(1) ?? '');
    _bfCtrl =
        TextEditingController(text: b.bodyFatPct?.toStringAsFixed(1) ?? '');
    _sex = b.sex;
    _activity = b.activity;
  }

  bool _localizedInputs = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_localizedInputs) return;
    _localizedInputs = true;
    context.localizeInputs([_ageCtrl, _heightCtrl, _weightCtrl, _bfCtrl]);
  }

  @override
  void dispose() {
    _ageCtrl.dispose();
    _heightCtrl.dispose();
    _weightCtrl.dispose();
    _bfCtrl.dispose();
    super.dispose();
  }

  Future<SettingsSaveResult> _save() {
    final settings = ref.read(settingsProvider);
    final updated = settings.bodyStats.copyWith(
      age: int.tryParse(_ageCtrl.text),
      heightCm: parseDecimal(_heightCtrl.text),
      weightKg: parseDecimal(_weightCtrl.text),
      bodyFatPct: parseDecimal(_bfCtrl.text),
      sex: _sex,
      activity: _activity,
    );
    return ref
        .read(settingsProvider.notifier)
        .update(settings.copyWith(bodyStats: updated));
  }

  @override
  Widget build(BuildContext context) {
    return ProfileAppearance(
      builder: (context, atTable) => ProfileSettingsPage(
        title: context.l10n.bodyStats,
        atTable: atTable,
        children: [
          ProfileSectionLabel(context.l10n.measurements, atTable: atTable),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                          child: _numField(
                              context.l10n.age, _ageCtrl, context.l10n.yrs)),
                      const SizedBox(width: 12),
                      Expanded(
                          child: _numField(
                              context.l10n.height, _heightCtrl, 'cm')),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                          child: _numField(
                              context.l10n.weight, _weightCtrl, 'kg')),
                      const SizedBox(width: 12),
                      Expanded(
                          child:
                              _numField(context.l10n.bodyFat2, _bfCtrl, '%')),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          ProfileSectionLabel(
              atTable ? context.l10n.activityProfile : context.l10n.profile,
              atTable: atTable),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _choiceField(
                    context,
                    atTable: atTable,
                    title: context.l10n.sex,
                    icon: Icons.person_outline_rounded,
                    selected: _sex,
                    options: _sexOptions
                        .map((k, v) => MapEntry(k, localizedLabel(context, v))),
                    onSelected: (value) => setState(() => _sex = value),
                  ),
                  const SizedBox(height: 12),
                  _choiceField(
                    context,
                    atTable: atTable,
                    title: context.l10n.activityLevel,
                    icon: Icons.directions_run_rounded,
                    selected: _activity,
                    options: _activityOptions,
                    onSelected: (value) => setState(() => _activity = value),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          ProfileSaveButton(
            atTable: atTable,
            label: context.l10n.saveStats,
            confirmationLabel: context.l10n.statsSaved,
            onSave: _save,
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _choiceField(
    BuildContext context, {
    required bool atTable,
    required String title,
    required IconData icon,
    required String selected,
    required Map<String, String> options,
    required ValueChanged<String> onSelected,
  }) {
    if (!atTable) {
      return DropdownButtonFormField<String>(
        initialValue: options.containsKey(selected) ? selected : null,
        decoration: InputDecoration(labelText: title),
        isExpanded: true,
        items: [
          for (final option in options.entries)
            DropdownMenuItem(value: option.key, child: Text(option.value)),
        ],
        onChanged: (value) {
          if (value != null) onSelected(value);
        },
      );
    }
    final colors = AppColorScheme.of(context);
    return Material(
      color: colors.bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: Icon(icon, color: colors.kcalColor),
        title: Text(title,
            style: TextStyle(color: colors.textMuted, fontSize: 12)),
        subtitle: Text(
          options[selected] ?? context.l10n.chooseAnOption,
          style:
              TextStyle(color: colors.textPrimary, fontWeight: FontWeight.w700),
        ),
        trailing: const Icon(Icons.keyboard_arrow_down_rounded),
        onTap: () async {
          FocusScope.of(context).unfocus();
          final choice = await showModalBottomSheet<String>(
            context: context,
            useRootNavigator: true,
            useSafeArea: true,
            showDragHandle: true,
            isScrollControlled: true,
            backgroundColor: colors.card,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
            ),
            builder: (context) => SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(19, 0, 19, 14),
                child: Column(
                  children: [
                    AtTableSheetTitle(
                      title: title,
                      closeLabel: context.l10n
                          .closeValue((title.toLowerCase()).toString()),
                      onClose: () => Navigator.pop(context),
                    ),
                    const SizedBox(height: 12),
                    Material(
                      color: colors.bg,
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(17),
                        side: BorderSide(color: colors.border),
                      ),
                      child: RadioGroup<String>(
                        groupValue: selected,
                        onChanged: (value) => Navigator.pop(context, value),
                        child: Column(
                          children: [
                            for (final (index, option)
                                in options.entries.indexed) ...[
                              if (index > 0)
                                const Divider(
                                    height: 1, indent: 14, endIndent: 14),
                              RadioListTile<String>(
                                value: option.key,
                                title: Text(option.value),
                                selected: option.key == selected,
                                activeColor: colors.kcalColor,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
          if (choice != null && mounted) onSelected(choice);
        },
      ),
    );
  }

  Widget _numField(String label, TextEditingController ctrl, String suffix) =>
      TextField(
        controller: ctrl,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: label, suffixText: suffix),
      );
}

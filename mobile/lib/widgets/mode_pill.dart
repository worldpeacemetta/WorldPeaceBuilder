import '../l10n/localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/utils.dart';
import '../providers/settings_provider.dart';
import '../providers/visual_style_provider.dart';
import '../theme.dart';
import 'at_table.dart';
import 'at_table_commit_button.dart';

// ---------------------------------------------------------------------------
// Colour + icon for each mode label
// ---------------------------------------------------------------------------
Color modeColor(String label, BuildContext ctx) => switch (label) {
      'Train Day' => AppColorScheme.of(ctx).proteinColor,
      'Rest Day' => AppColorScheme.of(ctx).kcalColor,
      'Bulking' => const Color(0xFFFBBF24),
      'Cutting' => AppColorScheme.of(ctx).fatColor,
      _ => AppColors.textMuted,
    };

IconData modeIcon(String label) => switch (label) {
      'Train Day' => Icons.fitness_center,
      'Rest Day' => Icons.hotel,
      'Bulking' => Icons.local_fire_department,
      'Cutting' => Icons.eco,
      _ => Icons.balance,
    };

// ---------------------------------------------------------------------------
// The tappable pill shown in AppBar titles
// ---------------------------------------------------------------------------
class ModePill extends ConsumerWidget {
  const ModePill({super.key, required this.date});
  final String date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final label = settings.modeLabelForDate(date);
    final color = modeColor(label, context);

    return GestureDetector(
      onTap: () => _showModeSheet(context, ref, date),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.5)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(modeIcon(label), size: 11, color: color),
            const SizedBox(width: 4),
            Text(
              localizedLabel(context, label),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Bottom sheet to change / clear the mode for a specific date
// ---------------------------------------------------------------------------
void _showModeSheet(BuildContext context, WidgetRef ref, String date) {
  final container = ProviderScope.containerOf(context);
  final atTable = ref.read(visualStyleProvider) == VisualStyle.atTable;
  final cardColor = AppColorScheme.of(context).card;
  showModalBottomSheet(
    context: context,
    useRootNavigator: atTable,
    useSafeArea: atTable,
    isScrollControlled: true,
    backgroundColor: cardColor,
    shape: RoundedRectangleBorder(
      borderRadius:
          BorderRadius.vertical(top: Radius.circular(atTable ? 30 : 20)),
    ),
    builder: (ctx) => ProviderScope(
      parent: container,
      child: _ModeSheet(date: date),
    ),
  );
}

class _ModeSheet extends ConsumerStatefulWidget {
  const _ModeSheet({required this.date});
  final String date;

  @override
  ConsumerState<_ModeSheet> createState() => _ModeSheetState();
}

class _ModeSheetState extends ConsumerState<_ModeSheet> {
  late String _setup;
  late String _profile;
  bool _saving = false;
  bool _removing = false;
  bool _confirmed = false;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    final entry = ref.read(settingsProvider).modeEntryForDate(widget.date);
    _setup = entry['setup'] ?? 'maintenance';
    _profile = entry['profile'] ?? 'train';
  }

  Future<void> _save() => _commit(removing: false);

  Future<void> _clear() => _commit(removing: true);

  Future<void> _commit({required bool removing}) async {
    if (_saving) return;
    final atTable = ref.read(visualStyleProvider) == VisualStyle.atTable;
    setState(() {
      _saving = true;
      _removing = removing;
      _saveError = null;
    });
    final notifier = ref.read(settingsProvider.notifier);
    final result = removing
        ? await notifier.clearDateOverride(widget.date)
        : await notifier.setDateOverride(widget.date, _setup, _profile);
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    if (atTable) {
      if (result != SettingsSaveResult.saved) {
        setState(() {
          _saving = false;
          _saveError = result == SettingsSaveResult.savedLocally
              ? context.l10n.appliedOnThisDeviceCouldNotSyncTryAgain
              : removing
                  ? context.l10n.couldNotRemoveTheScheduledChangeTryAgain
                  : context.l10n.couldNotSaveYourGoalModeTryAgain;
        });
        return;
      }
      setState(() => _confirmed = true);
      await Future<void>.delayed(atTableConfirmationDuration);
    }
    if (mounted && ModalRoute.of(context)?.isCurrent == true) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final settings = ref.watch(settingsProvider);
    final hasOverride = settings.hasDateOverride(widget.date);
    final isToday = widget.date == todayISO();
    if (ref.watch(visualStyleProvider) == VisualStyle.atTable) {
      return _buildAtTable(context, hasOverride);
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Handle
          Center(
            child: Container(
              margin: const EdgeInsets.only(bottom: 16),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: cs.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Text(
            context.l10n
                .goalModeValue((context.dateFull(widget.date)).toString()),
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
          ),
          const SizedBox(height: 4),
          if (!isToday)
            Text(
              context.l10n.setsTheGoalModeForThisDayOnly,
              style: TextStyle(fontSize: 12, color: cs.textMuted),
            ),
          const SizedBox(height: 16),

          // Mode options
          ...['maintenance', 'dual', 'bulking', 'cutting'].map((mode) {
            final label = _labelFor(mode, mode == 'dual' ? _profile : null);
            final color = modeColor(label, context);
            return InkWell(
              onTap: () => setState(() => _setup = mode),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: _setup == mode ? color.withValues(alpha: 0.12) : cs.bg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: _setup == mode ? color : cs.border,
                    width: _setup == mode ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(modeIcon(label),
                        size: 16, color: _setup == mode ? color : cs.textMuted),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        localizedSetupModeLabels(context)[mode] ?? mode,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: _setup == mode
                              ? FontWeight.w600
                              : FontWeight.w400,
                          color: _setup == mode ? color : cs.textPrimary,
                        ),
                      ),
                    ),
                    if (_setup == mode)
                      Icon(Icons.check_circle, size: 18, color: color),
                  ],
                ),
              ),
            );
          }),

          // Train / Rest sub-toggle (dual only)
          if (_setup == 'dual') ...[
            const SizedBox(height: 4),
            SegmentedButton<String>(
              segments: [
                ButtonSegment(
                    value: 'train', label: Text(context.l10n.trainDay)),
                ButtonSegment(value: 'rest', label: Text(context.l10n.restDay)),
              ],
              selected: {_profile},
              onSelectionChanged: (v) => setState(() => _profile = v.first),
            ),
            const SizedBox(height: 12),
          ] else
            const SizedBox(height: 4),

          // Save
          ElevatedButton(
            onPressed: _save,
            child: Text(context.l10n.save),
          ),

          // Clear override (only if there is one)
          if (hasOverride) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: _clear,
              child: Text(
                context.l10n.clearOverrideUseDefault,
                style: TextStyle(color: cs.textMuted, fontSize: 13),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAtTable(BuildContext context, bool hasOverride) {
    final colors = AppColorScheme.of(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(19, 9, 19, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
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
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(top: 15, bottom: 11),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(context.l10n.goalMode2,
                                  style: AtTable.display(context, 44)),
                              const SizedBox(height: 7),
                              Text(
                                context.dateFull(widget.date),
                                style: TextStyle(
                                    color: colors.kcalColor,
                                    fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: context.l10n.closeGoalMode,
                          onPressed: () => Navigator.pop(context),
                          style:
                              IconButton.styleFrom(backgroundColor: colors.bg),
                          icon: const Icon(Icons.close, size: 19),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                        context.l10n
                            .appliesFromThisDateUntilTheNextScheduledChange,
                        style: TextStyle(color: colors.textMuted)),
                    const SizedBox(height: 15),
                    AbsorbPointer(
                      absorbing: _saving,
                      child: AtTableGoalModeOptions(
                        selected: _setup,
                        dualProfile: _profile,
                        onSelected: (mode) {
                          if (!_saving) setState(() => _setup = mode);
                        },
                      ),
                    ),
                    if (_setup == 'dual') ...[
                      const SizedBox(height: 13),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<String>(
                          segments: [
                            ButtonSegment(
                                value: 'train',
                                label: Text(context.l10n.trainDay)),
                            ButtonSegment(
                                value: 'rest',
                                label: Text(context.l10n.restDay)),
                          ],
                          selected: {_profile},
                          onSelectionChanged: _saving
                              ? null
                              : (value) =>
                                  setState(() => _profile = value.first),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (_saveError != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  _saveError!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            AtTableCommitButton(
              label: context.l10n.saveGoalMode,
              confirmationLabel: context.l10n.goalModeSaved,
              oliveConfirmation: true,
              saving: _saving && !_removing,
              confirmed: _confirmed && !_removing,
              onPressed: _saving ? null : _save,
            ),
            if (hasOverride || _removing)
              AtTableCommitButton(
                label: context.l10n.removeScheduledChange,
                progressLabel: context.l10n.removing,
                confirmationLabel: context.l10n.scheduledChangeRemoved,
                secondary: true,
                oliveConfirmation: true,
                saving: _saving && _removing,
                confirmed: _confirmed && _removing,
                onPressed: _saving ? null : _clear,
              ),
          ],
        ),
      ),
    );
  }
}

String _labelFor(String mode, String? profile) {
  if (mode == 'dual') return profile == 'rest' ? 'Rest Day' : 'Train Day';
  return switch (mode) {
    'bulking' => 'Bulking',
    'cutting' => 'Cutting',
    _ => 'Maintenance'
  };
}

class AtTableGoalModeOptions extends StatelessWidget {
  const AtTableGoalModeOptions({
    super.key,
    required this.selected,
    required this.dualProfile,
    required this.onSelected,
  });

  final String selected;
  final String dualProfile;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = AppColorScheme.of(context);
    return Material(
      color: colors.bg,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(17),
        side: BorderSide(color: colors.border),
      ),
      child: Column(
        children: [
          for (final mode in const [
            'maintenance',
            'dual',
            'bulking',
            'cutting'
          ]) ...[
            if (mode != 'maintenance')
              const Divider(height: 1, indent: 52, endIndent: 12),
            _radioRow(context, mode),
          ],
        ],
      ),
    );
  }

  Widget _radioRow(BuildContext context, String mode) {
    final colors = AppColorScheme.of(context);
    final isSelected = selected == mode;
    final label = _labelFor(mode, mode == 'dual' ? dualProfile : null);
    final ink = isSelected ? colors.kcalColor : colors.textMuted;

    return Semantics(
      selected: isSelected,
      inMutuallyExclusiveGroup: true,
      child: Ink(
        color: isSelected
            ? Color.alphaBlend(
                colors.kcalColor.withValues(alpha: 0.075), colors.bg)
            : null,
        child: InkWell(
          onTap: () => onSelected(mode),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                Container(
                  width: 31,
                  height: 31,
                  decoration: BoxDecoration(
                    color: isSelected ? colors.card : Colors.transparent,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(modeIcon(label), size: 18, color: ink),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    localizedSetupModeLabels(context)[mode] ?? mode,
                    style: TextStyle(
                      color: isSelected ? colors.kcalColor : colors.textPrimary,
                      fontWeight:
                          isSelected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
                Icon(
                  isSelected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: isSelected ? colors.kcalColor : colors.textMuted,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

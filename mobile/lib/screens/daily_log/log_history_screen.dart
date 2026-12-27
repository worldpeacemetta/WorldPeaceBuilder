import '../../l10n/food_localization.dart';
import '../../l10n/localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/app_brand.dart';
import '../../core/utils.dart';
import '../../models/entry.dart';
import '../../models/food.dart';
import '../../providers/badges_provider.dart';
import '../../providers/entries_provider.dart';
import '../../providers/log_history_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/visual_style_provider.dart';
import '../../theme.dart';
import '../../widgets/add_entry_sheet.dart';
import '../../widgets/at_table.dart';
import '../../widgets/at_table_badge.dart';
import '../../widgets/at_table_meal_mark.dart';
import '../../widgets/at_table_meal_totals.dart';
import '../../widgets/badge_widget.dart';
import '../../widgets/mode_pill.dart';

// ── Helpers ───────────────────────────────────────────────────────────────────

String _isoFromDT(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

int _computeStreak(List<String> sortedDesc) {
  if (sortedDesc.isEmpty) return 0;
  final set = sortedDesc.toSet();
  var check = DateTime.now();
  int streak = 0;
  bool startedFromYesterday = false;

  while (true) {
    final iso = _isoFromDT(check);
    if (set.contains(iso)) {
      streak++;
      check = check.subtract(const Duration(days: 1));
    } else {
      // If today has no entry yet, try from yesterday
      if (streak == 0 && !startedFromYesterday) {
        startedFromYesterday = true;
        check = check.subtract(const Duration(days: 1));
      } else {
        break;
      }
    }
  }
  return streak;
}

int _thisWeekCount(List<String> dates) {
  final set = dates.toSet();
  final now = DateTime.now();
  final monday = DateTime(now.year, now.month, now.day)
      .subtract(Duration(days: now.weekday - 1));
  int count = 0;
  for (int i = 0; i < 7; i++) {
    final d = monday.add(Duration(days: i));
    if (d.isAfter(now)) break;
    if (set.contains(_isoFromDT(d))) count++;
  }
  return count;
}

// ── Screen ────────────────────────────────────────────────────────────────────

class LogHistoryScreen extends ConsumerStatefulWidget {
  const LogHistoryScreen({super.key});

  @override
  ConsumerState<LogHistoryScreen> createState() => _LogHistoryScreenState();
}

class _LogHistoryScreenState extends ConsumerState<LogHistoryScreen> {
  late DateTime _weekStart;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _weekStart = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: now.weekday - 1));
  }

  String _weekLabel() => context.weekRange(isoDate(_weekStart));

  @override
  Widget build(BuildContext context) {
    final loggedDatesAsync = ref.watch(loggedDatesProvider);
    final loggedDates = loggedDatesAsync.valueOrNull ?? [];
    final today = todayISO();
    final todayNorm = DateTime.now();

    if (ref.watch(visualStyleProvider) == VisualStyle.atTable) {
      return Theme(
        data: AtTable.theme(Theme.of(context)),
        child: Builder(
          builder: (context) => _buildAtTable(
            context,
            loggedDatesAsync,
            loggedDates,
            today,
            todayNorm,
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        title: Text(
          context.l10n.log,
        ),
      ),
      body: Column(
        children: [
          // ── Stats panel ────────────────────────────────────────────
          _StatsPanel(dates: loggedDates),

          // ── Week strip / calendar ──────────────────────────────────
          _WeekStrip(
            weekStart: _weekStart,
            weekLabel: _weekLabel(),
            loggedDates: loggedDates,
            today: today,
            todayNorm: todayNorm,
            isoFor: _isoFromDT,
            onPrev: () => setState(() =>
                _weekStart = _weekStart.subtract(const Duration(days: 7))),
            onNext: () => setState(
                () => _weekStart = _weekStart.add(const Duration(days: 7))),
          ),

          // ── Log history list ───────────────────────────────────────
          Expanded(
            child: loggedDatesAsync.when(
              loading: () => const Center(
                child: CircularProgressIndicator(color: AppColors.protein),
              ),
              error: (_, __) => Center(
                child: Text(context.l10n.failedToLoadHistory,
                    style:
                        TextStyle(color: AppColorScheme.of(context).textMuted)),
              ),
              data: (dates) {
                if (dates.isEmpty) {
                  return Center(
                    child: Text(context.l10n.noLoggedDaysYet,
                        style: TextStyle(
                            color: AppColorScheme.of(context).textMuted)),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                  itemCount: dates.length,
                  itemBuilder: (ctx, i) => _TimelineDayCard(
                    date: dates[i],
                    isLast: i == dates.length - 1,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAtTable(
    BuildContext context,
    AsyncValue<List<String>> history,
    List<String> loggedDates,
    String today,
    DateTime now,
  ) {
    final colors = AppColorScheme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(appName, style: AtTable.display(context, 28)),
        titleSpacing: 20,
      ),
      body: CustomScrollView(
        key: const PageStorageKey('at-table-journal'),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.dateFull(today),
                      style: TextStyle(color: colors.textMuted)),
                  const SizedBox(height: 7),
                  Text(context.l10n.myJournal2,
                      style: AtTable.display(context, 54)),
                  const SizedBox(height: 17),
                  _TodayJournal(date: today),
                  const SizedBox(height: 22),
                  Text(context.l10n.thisWeek,
                      style: AtTable.display(context, 35)),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: _WeekStrip(
                      weekStart: _weekStart,
                      weekLabel: _weekLabel(),
                      loggedDates: loggedDates,
                      today: today,
                      todayNorm: now,
                      isoFor: _isoFromDT,
                      onPrev: () => setState(() {
                        _weekStart =
                            _weekStart.subtract(const Duration(days: 7));
                      }),
                      onNext: () => setState(() {
                        _weekStart = _weekStart.add(const Duration(days: 7));
                      }),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: _StatsPanel(dates: loggedDates, atTable: true),
                  ),
                  const SizedBox(height: 22),
                  Text(context.l10n.logHistory,
                      style: AtTable.display(context, 35)),
                ],
              ),
            ),
          ),
          history.when(
            loading: () => const SliverToBoxAdapter(
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (_, __) => SliverToBoxAdapter(
              child: TextButton(
                onPressed: () => ref.invalidate(loggedDatesProvider),
                child: Text(context.l10n.couldNotLoadHistoryRetry),
              ),
            ),
            data: (dates) {
              final past = dates.where((date) => date != today).toList();
              if (past.isEmpty) {
                return SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 3, 20, 24),
                    child: Text(
                      context.l10n.earlierDaysWillAppearHereOnceYouLogThem,
                      style: TextStyle(color: colors.textMuted),
                    ),
                  ),
                );
              }
              return SliverPadding(
                padding: const EdgeInsets.fromLTRB(14, 0, 20, 24),
                sliver: SliverList.builder(
                  itemCount: past.length,
                  itemBuilder: (_, index) => _TimelineDayCard(
                    date: past[index],
                    isLast: index == past.length - 1,
                    atTable: true,
                  ),
                ),
              );
            },
          ),
          SliverToBoxAdapter(
            child: SizedBox(height: MediaQuery.paddingOf(context).bottom),
          ),
        ],
      ),
    );
  }
}

class _TodayJournal extends ConsumerWidget {
  const _TodayJournal({required this.date});

  final String date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(entriesProvider(date));
    final colors = AppColorScheme.of(context);

    return Material(
      color: colors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(17),
        side: BorderSide(color: colors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                    child: Text(context.l10n.today,
                        style: AtTable.display(context, 34))),
                ModePill(date: date),
              ],
            ),
            const SizedBox(height: 5),
            entries.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: LinearProgressIndicator(),
              ),
              error: (_, __) => TextButton(
                onPressed: () =>
                    ref.read(entriesProvider(date).notifier).fetch(),
                child: Text(context.l10n.couldNotLoadMealsRetry),
              ),
              data: (list) {
                if (list.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    child: Text(context.l10n.nothingLoggedYet,
                        style: TextStyle(color: colors.textMuted)),
                  );
                }
                return Column(
                  children: [
                    for (final meal in mealOrder)
                      if (list.any((entry) => entry.meal == meal))
                        _JournalMealRow(
                          meal: meal,
                          entries: list
                              .where((entry) => entry.meal == meal)
                              .toList(),
                          onOpen: () => context.push('/log/$date'),
                        ),
                  ],
                );
              },
            ),
            const SizedBox(height: 7),
            Wrap(
              spacing: 5,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: () => showAddEntrySheet(context, ref, date),
                  icon: const Icon(Icons.add, size: 19),
                  label: Text(context.l10n.logFood),
                ),
                TextButton(
                  onPressed: () => context.push('/log/$date'),
                  child: Text(context.l10n.viewFullDay),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _JournalMealRow extends StatelessWidget {
  const _JournalMealRow({
    required this.meal,
    required this.entries,
    required this.onOpen,
  });

  final String meal;
  final List<Entry> entries;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = AppColorScheme.of(context);
    final totals = MacroValues.sum(entries.map((entry) => entry.macros));
    final names = entries.map((entry) =>
        (entry.food == null ? null : foodDisplayName(context, entry.food!)) ??
        context.l10n.foodEntry);
    return Column(
      children: [
        const Divider(),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: AtTableMealMark(meal: meal, surfaceSize: 40),
          titleAlignment: ListTileTitleAlignment.top,
          title: Row(
            children: [
              Expanded(
                child: Text(
                  localizedMealLabels(context)[meal] ?? meal,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${context.number(totals.kcal)} kcal',
                style: TextStyle(
                  color: colors.kcalColor,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                names.join(', '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: colors.textMuted),
              ),
              const SizedBox(height: 3),
              AtTableMealTotals(macros: totals),
            ],
          ),
          onTap: onOpen,
        ),
      ],
    );
  }
}

// ── Stats panel ───────────────────────────────────────────────────────────────

class _StatsPanel extends StatelessWidget {
  const _StatsPanel({required this.dates, this.atTable = false});
  final List<String> dates;
  final bool atTable;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final streak = _computeStreak(dates);
    final weekCount = _thisWeekCount(dates);
    final daysThisWeekSoFar = DateTime.now().weekday; // 1=Mon … 7=Sun

    return Container(
      color: cs.card,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Row(
        children: [
          // Days logged
          Expanded(
            child: _StatCell(
              label:
                  atTable ? context.l10n.daysLogged : context.l10n.daysLogged2,
              value: '${dates.length}',
            ),
          ),
          _Divider(),
          // Current streak
          Expanded(
            child: _StatCell(
              label: atTable
                  ? context.l10n.streak
                  : context.l10n.streak.toUpperCase(),
              value: streak == 0 ? '—' : '$streak',
              unit: streak > 0
                  ? (streak == 1 ? context.l10n.day : context.l10n.days)
                  : null,
            ),
          ),
          _Divider(),
          // This week
          Expanded(
            child: _StatCell(
              label: atTable ? context.l10n.thisWeek : context.l10n.thisWeek2,
              value: '$weekCount/$daysThisWeekSoFar',
              unit: context.l10n.days,
            ),
          ),
          _Divider(),
          // Badges placeholder (tappable later)
          Expanded(
            child: _BadgesCell(atTable: atTable),
          ),
        ],
      ),
    );
  }
}

class _StatCell extends StatelessWidget {
  const _StatCell({required this.label, required this.value, this.unit});
  final String label;
  final String value;
  final String? unit;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 9,
            fontWeight: FontWeight.w600,
            color: cs.textMuted,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 4),
        RichText(
          text: TextSpan(
            children: [
              TextSpan(
                text: value,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: cs.textPrimary,
                ),
              ),
              if (unit != null)
                TextSpan(
                  text: ' $unit',
                  style: TextStyle(
                    fontSize: 10,
                    color: cs.textMuted,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BadgesCell extends ConsumerWidget {
  const _BadgesCell({required this.atTable});
  final bool atTable;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = AppColorScheme.of(context);
    final recent = ref.watch(recentBadgesProvider);
    final count = ref.watch(earnedBadgeCountProvider);
    final label = atTable ? context.l10n.badges : 'BADGES';
    final size = atTable ? 18.0 : 22.0;

    return GestureDetector(
      onTap: () => context.push('/badges'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            count > 0 ? '$label · $count' : label,
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w600,
              color: cs.textMuted,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 6),
          recent.isEmpty
              ? Wrap(
                  alignment: WrapAlignment.center,
                  children: List.generate(
                    3,
                    (i) => Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Container(
                        width: size,
                        height: size,
                        decoration: BoxDecoration(
                          color: cs.border,
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Icon(Icons.lock_outline,
                            size: 12, color: cs.textMuted),
                      ),
                    ),
                  ),
                )
              : Wrap(
                  alignment: WrapAlignment.center,
                  children: recent
                      .map((b) => Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: atTable
                                ? AtTableBadge(def: b, size: size)
                                : BadgeWidget(def: b, size: size),
                          ))
                      .toList(),
                ),
        ],
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 36,
      color: AppColorScheme.of(context).border,
      margin: const EdgeInsets.symmetric(horizontal: 4),
    );
  }
}

// ── Week strip ────────────────────────────────────────────────────────────────

class _WeekStrip extends ConsumerWidget {
  final DateTime weekStart;
  final String weekLabel;
  final List<String> loggedDates;
  final String today;
  final DateTime todayNorm;
  final String Function(DateTime) isoFor;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  const _WeekStrip({
    required this.weekStart,
    required this.weekLabel,
    required this.loggedDates,
    required this.today,
    required this.todayNorm,
    required this.isoFor,
    required this.onPrev,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = AppColorScheme.of(context);
    final settings = ref.watch(settingsProvider);
    final dayLetters = context.l10n.localeName.startsWith('fr')
        ? const ['L', 'M', 'M', 'J', 'V', 'S', 'D']
        : const ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final loggedSet = loggedDates.toSet();

    return Container(
      color: cs.card,
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                icon: Icon(Icons.chevron_left, color: cs.textMuted),
                onPressed: onPrev,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                iconSize: 20,
              ),
              Expanded(
                child: Text(
                  weekLabel,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: cs.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              IconButton(
                icon: Icon(Icons.chevron_right, color: cs.textMuted),
                onPressed: onNext,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                iconSize: 20,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: List.generate(7, (i) {
              final day = weekStart.add(Duration(days: i));
              final iso = isoFor(day);
              final isToday = iso == today;
              final hasEntries = loggedSet.contains(iso);

              // Achievement ring
              final totals = ref.watch(macroTotalsProvider(iso));
              final goals = settings.goalsForDate(iso);
              final proteinHit =
                  goals.protein > 0 && totals.protein >= goals.protein;
              final isPerfect = proteinHit &&
                  goals.kcal > 0 &&
                  goals.carbs > 0 &&
                  goals.fat > 0 &&
                  totals.kcal >= goals.kcal * 0.95 &&
                  totals.kcal <= goals.kcal * 1.05 &&
                  totals.carbs >= goals.carbs * 0.95 &&
                  totals.carbs <= goals.carbs * 1.05 &&
                  totals.fat >= goals.fat * 0.95 &&
                  totals.fat <= goals.fat * 1.05;

              final ringColor = isPerfect
                  ? const Color(0xFFFBBF24) // gold — all macros in range
                  : proteinHit
                      ? AppColors.protein // green — protein goal hit
                      : null;

              return GestureDetector(
                onTap: () => context.push('/log/$iso'),
                child: Column(
                  children: [
                    Text(
                      dayLetters[i],
                      style: TextStyle(
                        color: isToday ? cs.textPrimary : cs.textMuted,
                        fontSize: 11,
                        fontWeight:
                            isToday ? FontWeight.w600 : FontWeight.normal,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: isToday ? cs.textPrimary : Colors.transparent,
                        shape: BoxShape.circle,
                        border: ringColor != null
                            ? Border.all(color: ringColor, width: 2)
                            : null,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '${day.day}',
                        style: TextStyle(
                          color: isToday ? cs.bg : cs.textPrimary,
                          fontSize: 13,
                          fontWeight:
                              isToday ? FontWeight.w700 : FontWeight.normal,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    SizedBox(
                      height: 14,
                      child: hasEntries
                          ? Builder(builder: (ctx) {
                              final label = settings.modeLabelForDate(iso);
                              return Icon(
                                modeIcon(label),
                                size: 13,
                                color: modeColor(label, ctx),
                              );
                            })
                          : null,
                    ),
                  ],
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

// ── Timeline wrapper ──────────────────────────────────────────────────────────

class _TimelineDayCard extends ConsumerWidget {
  const _TimelineDayCard({
    required this.date,
    required this.isLast,
    this.atTable = false,
  });
  final String date;
  final bool isLast;
  final bool atTable;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dotColor =
        modeColor(ref.watch(settingsProvider).modeLabelForDate(date), context);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Timeline column: dot + line
          SizedBox(
            width: 20,
            child: Column(
              children: [
                const SizedBox(height: 20),
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Center(
                      child: Container(
                        width: 2,
                        color: AppColorScheme.of(context).border,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          // Card
          Expanded(
            child: _DayCard(date: date, atTable: atTable),
          ),
        ],
      ),
    );
  }
}

// ── Day card ──────────────────────────────────────────────────────────────────

class _DayCard extends ConsumerWidget {
  const _DayCard({required this.date, required this.atTable});
  final String date;
  final bool atTable;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = AppColorScheme.of(context);
    final entries = ref.watch(entriesProvider(date)).valueOrNull ?? [];
    if (entries.isEmpty) return const SizedBox.shrink();

    final totals = MacroValues.sum(entries.map((e) => e.macros));
    final mealCount = entries.map((e) => e.meal).toSet().length;
    final settings = ref.watch(settingsProvider);
    final goals = settings.goalsForDate(date);
    // Goal achievements
    final proteinHit = totals.protein >= goals.protein;
    final kcalOk = goals.kcal > 0 &&
        totals.kcal >= goals.kcal * 0.95 &&
        totals.kcal <= goals.kcal * 1.05;
    final carbsOk = goals.carbs > 0 &&
        totals.carbs >= goals.carbs * 0.95 &&
        totals.carbs <= goals.carbs * 1.05;
    final fatOk = goals.fat > 0 &&
        totals.fat >= goals.fat * 0.95 &&
        totals.fat <= goals.fat * 1.05;
    final perfectDay = proteinHit && kcalOk && carbsOk && fatOk;

    if (atTable) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: cs.card,
          borderRadius: BorderRadius.circular(13),
          child: InkWell(
            onTap: () => context.push('/log/$date'),
            borderRadius: BorderRadius.circular(13),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                          child: Text(
                        context.dateDisplay(date),
                        style: AtTable.display(context, 30),
                      )),
                      if (perfectDay)
                        Text('🔥',
                            semanticsLabel: context.l10n.allMacroGoalsMet),
                      const SizedBox(width: 4),
                      ModePill(date: date),
                      Icon(Icons.chevron_right, color: cs.textMuted),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 15,
                    runSpacing: 7,
                    children: [
                      _MacroStat(
                          label: 'KCAL',
                          value: context.number(totals.kcal),
                          color: cs.kcalColor,
                          hit: kcalOk),
                      _MacroStat(
                          label: context.l10n.protein2,
                          value: '${totals.protein.round()}g',
                          color: cs.proteinColor,
                          hit: proteinHit),
                      _MacroStat(
                          label: context.l10n.carbs2,
                          value: '${totals.carbs.round()}g',
                          color: cs.carbsColor,
                          hit: carbsOk),
                      _MacroStat(
                          label: context.l10n.fat2,
                          value: '${totals.fat.round()}g',
                          color: cs.fatColor,
                          hit: fatOk),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Text(
                    context.l10n.mealCount(mealCount),
                    style: TextStyle(color: cs.textMuted, fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return GestureDetector(
      onTap: () => context.push('/log/$date'),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: cs.card,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 12, 0),
              child: Row(
                children: [
                  // Date
                  Expanded(
                    child: Text(
                      context.dateFull(date),
                      style: TextStyle(
                        color: cs.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  // Perfect day fire
                  if (perfectDay) ...[
                    const Text('🔥', style: TextStyle(fontSize: 14)),
                    const SizedBox(width: 6),
                  ],
                  ModePill(date: date),
                  const SizedBox(width: 4),
                  Icon(Icons.chevron_right, size: 16, color: cs.textMuted),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // Macro row — colored values
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  _MacroStat(
                    label: 'KCAL',
                    value: '${totals.kcal.round()}',
                    color: AppColorScheme.of(context).kcalColor,
                    hit: kcalOk,
                  ),
                  const SizedBox(width: 16),
                  _MacroStat(
                    label: context.l10n.protein2,
                    value: '${totals.protein.round()}g',
                    color: AppColors.protein,
                    hit: proteinHit,
                  ),
                  const SizedBox(width: 16),
                  _MacroStat(
                    label: context.l10n.carbs2,
                    value: '${totals.carbs.round()}g',
                    color: AppColors.carbs,
                    hit: carbsOk,
                  ),
                  const SizedBox(width: 16),
                  _MacroStat(
                    label: context.l10n.fat2,
                    value: '${totals.fat.round()}g',
                    color: AppColors.fat,
                    hit: fatOk,
                  ),
                  const Spacer(),
                  Text(
                    context.l10n.mealCount(mealCount),
                    style: TextStyle(fontSize: 11, color: cs.textMuted),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),
          ],
        ),
      ),
    );
  }
}

// ── Macro stat cell ───────────────────────────────────────────────────────────

class _MacroStat extends StatelessWidget {
  const _MacroStat({
    required this.label,
    required this.value,
    required this.color,
    required this.hit,
  });
  final String label;
  final String value;
  final Color color;
  final bool hit;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w600,
                color: cs.textMuted,
                letterSpacing: 0.5,
              ),
            ),
            if (hit) ...[
              const SizedBox(width: 3),
              Icon(Icons.check_circle_rounded, size: 9, color: color),
            ],
          ],
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    );
  }
}

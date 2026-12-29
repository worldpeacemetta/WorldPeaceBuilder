import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/scoring.dart';
import '../core/utils.dart';
import '../models/entry.dart';
import '../models/food.dart';
import 'entries_provider.dart';
import 'settings_provider.dart';

const _kMinLoggedDays = 14;
const _kHistoryDays = 90;
const _kMaxSuggestions = 3;
const kSmartInsightMealSlots = ['breakfast', 'lunch', 'dinner', 'snack'];

// ---------------------------------------------------------------------------
// Data types
// ---------------------------------------------------------------------------

class InsightItem {
  final Food food;
  final double qty;
  const InsightItem({required this.food, required this.qty});
  MacroValues get macros => food.scaledMacros(qty);
}

class MealInsight {
  final String meal;
  final String comboKey;
  final List<InsightItem> items;
  final MacroValues totalMacros;
  final int occurrences;
  final double score;
  const MealInsight({
    required this.meal,
    required this.comboKey,
    required this.items,
    required this.totalMacros,
    required this.occurrences,
    required this.score,
  });
}

class SmartInsightResult {
  final bool available;
  final int loggedDays;
  final Map<String, int> typicalMinutes;

  /// Up to 3 suggestions per meal slot, sorted best-first.
  /// Empty list means meal is already logged today or has no history.
  final Map<String, List<MealInsight>> suggestions;

  const SmartInsightResult({
    required this.available,
    required this.loggedDays,
    this.typicalMinutes = const {},
    required this.suggestions,
  });

  static const empty = SmartInsightResult(
    available: false,
    loggedDays: 0,
    suggestions: {},
  );
}

// ---------------------------------------------------------------------------
// Provider
// ---------------------------------------------------------------------------

final suggestionHistoryProvider =
    FutureProvider.autoDispose.family<List<Entry>, String>((ref, today) async {
  if (Supabase.instance.client.auth.currentUser == null) return [];
  final start = DateTime.parse('${today}T00:00:00Z')
      .subtract(const Duration(days: _kHistoryDays));
  final entries =
      await ref.watch(entriesInRangeProvider(isoDate(start)).future);
  return entries.where((e) => e.date.compareTo(today) < 0).toList();
});

final smartInsightProvider = FutureProvider.autoDispose<SmartInsightResult>(
    (ref) => ref.watch(dailyIdeasProvider(todayISO()).future));
final dailyIdeasProvider =
    FutureProvider.autoDispose.family<SmartInsightResult, String>((ref, today) {
  final settings = ref.watch(settingsProvider);
  if (!settings.mealIdeas) return SmartInsightResult.empty;
  final entries = ref.watch(entriesProvider(today)).asData?.value;
  if (entries == null) return SmartInsightResult.empty;
  return ref
      .watch(suggestionHistoryProvider(today).future)
      .then((history) => rankMeals(history, today, entries, settings));
});

SmartInsightResult rankMeals(List<Entry> history, String today,
    List<Entry> todayEntries, AppSettings settings) {
  if (!settings.mealIdeas) return SmartInsightResult.empty;
  // Count distinct logged days, excluding today
  final loggedDays =
      history.where((e) => e.date != today).map((e) => e.date).toSet().length;

  if (loggedDays < _kMinLoggedDays) {
    return SmartInsightResult(
      available: false,
      loggedDays: loggedDays,
      suggestions: const {},
    );
  }

  final eaten = todayEntries.map((e) => e.foodId).toSet();
  final loggedMealsToday = todayEntries.map((e) => e.meal).toSet();
  final goals = settings.goalsForDate(today);
  final totals = MacroValues.sum(todayEntries.map((e) => e.macros));
  final remainKcal = (goals.kcal - totals.kcal).clamp(0.0, double.infinity);
  final remainProtein =
      (goals.protein - totals.protein).clamp(0.0, double.infinity);
  final remainCarbs = (goals.carbs - totals.carbs).clamp(0.0, double.infinity);
  final remainFat = (goals.fat - totals.fat).clamp(0.0, double.infinity);

  // Build historical combo index: date → meal → entries (exclude today)
  final index = <String, Map<String, List<Entry>>>{};
  for (final e in history.where((e) => e.date != today && e.food != null)) {
    (index[e.date] ??= {})[e.meal] ??= [];
    index[e.date]![e.meal]!.add(e);
  }

  // Use one timestamp per meal per day. Ignore retrospective logs.
  final typicalMinutes = <String, int>{};
  for (final slot in kSmartInsightMealSlots) {
    final times = <int>[];
    for (final day in index.values) {
      final stamps = (day[slot] ?? const <Entry>[])
          .map((e) => e.loggedAt)
          .whereType<DateTime>()
          .where((t) => isoDate(t) == day[slot]!.first.date)
          .map((t) => t.hour * 60 + t.minute)
          .toList()
        ..sort();
      if (stamps.isNotEmpty) times.add(stamps.first);
    }
    if (times.length >= 5) {
      times.sort();
      typicalMinutes[slot] = times[times.length ~/ 2];
    }
  }

  // Find top-3 unique combos per meal slot
  final suggestions = <String, List<MealInsight>>{};

  for (final meal in kSmartInsightMealSlots) {
    // Snacks repeat throughout the day — never suppress them.
    // Breakfast / lunch / dinner are suppressed once logged.
    if (meal != 'snack' && loggedMealsToday.contains(meal)) {
      suggestions[meal] = const [];
      continue;
    }

    final counts = <String, int>{};
    String comboKey(List<Entry> entries) =>
        (entries.map((e) => e.foodId).toList()..sort()).join('|');
    for (final day in index.values) {
      final entries = day[meal];
      if (entries != null) {
        counts.update(comboKey(entries), (n) => n + 1, ifAbsent: () => 1);
      }
    }

    // Score every historical combo
    final scored = <({String key, double score, MealInsight insight})>[];
    for (final dateMap in index.values) {
      final entries = dateMap[meal];
      if (entries == null || entries.isEmpty) continue;

      if (meal == 'snack' && entries.any((e) => eaten.contains(e.foodId))) {
        continue;
      }

      final items = entries
          .where((e) => e.food != null)
          .map((e) => InsightItem(food: e.food!, qty: e.qty))
          .toList();
      if (items.isEmpty) continue;

      final combo = MacroValues.sum(items.map((i) => i.macros));
      // Dedup key: sorted food IDs (same food set = same combo, regardless of qty)
      final key = comboKey(entries);
      final slotKey = '$meal::$key';

      if (settings.blockedCombos.contains(slotKey)) continue;

      double score = gapScore(
        combo,
        remainKcal: remainKcal,
        remainProtein: remainProtein,
        remainCarbs: remainCarbs,
        remainFat: remainFat,
      );
      if (score <= 0 || combo.kcal <= 0 || combo.kcal > remainKcal) continue;
      // Familiar combinations get a modest preference, capped at 10%.
      score *= 1 + .01 * (counts[key]! - 1).clamp(0, 10);
      if (settings.reducedCombos.contains(slotKey)) score *= 0.15;

      scored.add((
        key: key,
        score: score,
        insight: MealInsight(
            meal: meal,
            comboKey: key,
            occurrences: counts[key]!,
            items: items,
            totalMacros: combo,
            score: score)
      ));
    }

    // Sort descending, keep top-3 unique food sets
    scored.sort((a, b) => b.score.compareTo(a.score));
    final seen = <String>{};
    final top3 = <MealInsight>[];
    for (final s in scored) {
      if (seen.add(s.key)) {
        top3.add(s.insight);
        if (top3.length >= _kMaxSuggestions) break;
      }
    }
    suggestions[meal] = top3;
  }

  final hasAnySuggestion = suggestions.values.any((v) => v.isNotEmpty);
  return SmartInsightResult(
    available: hasAnySuggestion,
    typicalMinutes: typicalMinutes,
    loggedDays: loggedDays,
    suggestions: suggestions,
  );
}

typedef DraftFood = ({Food food, double qty});

const _minComparableMeals = 5;

List<InsightItem> completionIdeas({
  required List<Entry> history,
  required List<Entry> entries,
  required List<DraftFood> draft,
  required AppSettings settings,
  required String today,
  required String meal,
}) {
  if (!settings.mealCompletion || draft.isEmpty) return [];

  final days = <String, List<Entry>>{};
  for (final entry in history) {
    if (entry.date.compareTo(today) < 0) {
      (days[entry.date] ??= []).add(entry);
    }
  }
  if (days.length < _kMinLoggedDays) return [];

  // Earlier snacks still count toward the day, but may be separate occasions.
  final currentEntries = meal == 'snack'
      ? const <Entry>[]
      : entries.where((entry) => entry.meal == meal);
  final current = {
    ...currentEntries.map((entry) => entry.foodId),
    ...draft.map((item) => item.food.id),
  };
  final draftMacros = MacroValues.sum(
    draft.map((item) => item.food.scaledMacros(item.qty)),
  );
  final mealMacros =
      MacroValues.sum(currentEntries.map((entry) => entry.macros)) +
          draftMacros;
  final totals =
      MacroValues.sum(entries.map((entry) => entry.macros)) + draftMacros;
  final goals = settings.goalsForDate(today);
  final remaining = goals.kcal - totals.kcal;
  if (remaining <= 0) return [];

  final comparable = <List<Entry>>[];
  for (final day in days.values) {
    final slot = day.where((entry) => entry.meal == meal).toList();
    for (final group in _mealOccasions(slot, meal)) {
      if (group.isEmpty || group.any((entry) => entry.food == null)) continue;
      final ids = group.map((entry) => entry.foodId).toSet();
      final shared = ids.intersection(current).length;
      if (shared > 0 && shared * 2 >= current.length) comparable.add(group);
    }
  }
  if (comparable.map((meal) => meal.first.date).toSet().length <
      _minComparableMeals) {
    return [];
  }
  final usualAsLogged = comparable
      .where(
        (meal) => meal.every((entry) => current.contains(entry.foodId)),
      )
      .length;
  if (usualAsLogged >= 2 && usualAsLogged * 3 >= comparable.length) return [];

  final pastMacros = comparable
      .map(
        (meal) => MacroValues.sum(meal.map((entry) => entry.macros)),
      )
      .toList();
  // Allow for normal differences in portions and nutrition estimates.
  final usualEnergy = _median(pastMacros.map((m) => m.kcal));
  final usualProtein = _median(pastMacros.map((m) => m.protein));
  final needsEnergy = mealMacros.kcal < .9 * usualEnergy;
  final needsProtein = mealMacros.protein < .9 * usualProtein;
  if (!needsEnergy && !needsProtein) return [];

  final nearTargetDays = _nearTargetDays(days, settings, today);
  final eaten = entries.map((e) => e.foodId).toSet();
  final candidates =
      <String, List<({InsightItem portion, String date, bool reduced})>>{};
  for (final group in comparable) {
    final byFood = <String, InsightItem>{};
    final ids = group.map((entry) => entry.foodId).toSet().toList()..sort();
    final key = '$meal::${ids.join('|')}';
    if (settings.blockedCombos.contains(key)) continue;
    for (final entry in group) {
      if (meal == 'snack' && eaten.contains(entry.foodId)) continue;
      if (current.contains(entry.foodId)) continue;
      final previous = byFood[entry.foodId];
      byFood[entry.foodId] =
          InsightItem(food: entry.food!, qty: (previous?.qty ?? 0) + entry.qty);
    }
    for (final candidate in byFood.values) {
      (candidates[candidate.food.id] ??= []).add((
        portion: candidate,
        date: group.first.date,
        reduced: settings.reducedCombos.contains(key),
      ));
    }
  }

  final ranked = <({InsightItem item, double score})>[];
  for (final candidate in candidates.entries) {
    final occurrences = candidate.value;
    if (occurrences.map((entry) => entry.date).toSet().length < 3 ||
        occurrences.length * 3 < comparable.length) {
      continue;
    }
    final combined =
        '$meal::${([...current, candidate.key]..sort()).join('|')}';
    if (settings.blockedCombos.contains(combined)) continue;
    final item = InsightItem(
      food: occurrences.first.portion.food,
      qty: _median(occurrences.map((entry) => entry.portion.qty)),
    );
    final macros = item.macros;
    if (macros.kcal <= 0 || macros.kcal > remaining) continue;
    if (!needsEnergy && macros.protein < 5) continue;
    final proteinGap = goals.protein - totals.protein;
    final carbGap = goals.carbs - totals.carbs;
    final fatGap = goals.fat - totals.fat;
    if (!(macros.kcal >= 50 ||
        (proteinGap >= 5 && macros.protein >= 5) ||
        (carbGap >= 8 && macros.carbs >= 8) ||
        (fatGap >= 3 && macros.fat >= 3))) {
      continue;
    }

    var score = gapScore(macros,
        remainKcal: remaining,
        remainProtein: proteinGap,
        remainCarbs: carbGap,
        remainFat: fatGap);
    if (score <= 0) continue;
    score *= occurrences.length / comparable.length;
    final dates = occurrences.map((entry) => entry.date).toSet();
    if (nearTargetDays.length >= 5) {
      final matched = dates.where(nearTargetDays.containsKey).toList();
      if (matched.length >= 2) {
        final evidence =
            matched.fold<double>(0, (sum, date) => sum + nearTargetDays[date]!);
        score *= 1 + .05 * evidence / dates.length;
      }
    }
    final reduced = occurrences.where((entry) => entry.reduced).length;
    score *= settings.reducedCombos.contains(combined)
        ? .15
        : 1 - .85 * reduced / occurrences.length;
    ranked.add((item: item, score: score));
  }
  ranked.sort((a, b) {
    final byScore = b.score.compareTo(a.score);
    return byScore != 0 ? byScore : a.item.food.id.compareTo(b.item.food.id);
  });
  return ranked.take(_kMaxSuggestions).map((rank) => rank.item).toList();
}

double _median(Iterable<double> values) {
  final sorted = values.toList()..sort();
  final mid = sorted.length ~/ 2;
  return sorted.length.isOdd
      ? sorted[mid]
      : (sorted[mid - 1] + sorted[mid]) / 2;
}

Iterable<List<Entry>> _mealOccasions(List<Entry> slot, String meal) sync* {
  if (meal != 'snack' || slot.length <= 1) {
    yield slot;
    return;
  }
  // With no explicit snack IDs, only separate snacks with same-day timestamps.
  if (slot.any((e) => e.loggedAt == null || isoDate(e.loggedAt!) != e.date)) {
    return;
  }
  slot.sort((a, b) => a.loggedAt!.compareTo(b.loggedAt!));
  var group = <Entry>[];
  for (final entry in slot) {
    if (group.isNotEmpty &&
        entry.loggedAt!.difference(group.first.loggedAt!) >
            const Duration(hours: 1)) {
      yield group;
      group = [];
    }
    group.add(entry);
  }
  yield group;
}

Map<String, double> _nearTargetDays(
    Map<String, List<Entry>> days, AppSettings settings, String today) {
  final coverage = <String, Set<String>>{
    for (final day in days.entries)
      day.key: day.value.map((entry) => entry.meal).toSet(),
  };
  final usualSlots = kSmartInsightMealSlots
      .where((slot) =>
          coverage.values.where((slots) => slots.contains(slot)).length >=
          days.length * .6)
      .toSet();
  if (usualSlots.length < 2) return {};
  final mode = settings.modeLabelForDate(today);
  final matches = <String, double>{};
  for (final day in days.entries) {
    if (!coverage[day.key]!.containsAll(usualSlots) ||
        day.value.any((entry) => entry.food == null)) {
      continue;
    }
    final totals = MacroValues.sum(day.value.map((entry) => entry.macros));
    final goals = settings.goalsForDate(day.key);
    if (_withinTarget(totals.kcal, goals.kcal) &&
        _withinTarget(totals.protein, goals.protein) &&
        _withinTarget(totals.carbs, goals.carbs) &&
        _withinTarget(totals.fat, goals.fat)) {
      matches[day.key] = settings.modeLabelForDate(day.key) == mode ? 1 : .5;
    }
  }
  return matches;
}

bool _withinTarget(double actual, double target) =>
    target <= 0 || (actual >= target * .8 && actual <= target * 1.2);

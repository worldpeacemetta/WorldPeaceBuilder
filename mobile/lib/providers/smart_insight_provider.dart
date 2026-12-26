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

List<InsightItem> completionIdeas({
  required List<Entry> history,
  required List<Entry> entries,
  required List<DraftFood> draft,
  required AppSettings settings,
  required String today,
  required String meal,
}) {
  if (!settings.mealCompletion ||
      draft.isEmpty ||
      history.map((e) => e.date).toSet().length < _kMinLoggedDays) {
    return [];
  }
  final current = {
    for (final e in entries.where((e) => e.meal == meal)) e.foodId,
    for (final item in draft) item.food.id,
  };
  final totals = MacroValues.sum([
    ...entries.map((e) => e.macros),
    ...draft.map((item) => item.food.scaledMacros(item.qty)),
  ]);
  final goals = settings.goalsForDate(today);
  final remaining = goals.kcal - totals.kcal;
  if (remaining <= 0) return [];
  final meals = <String, List<Entry>>{};
  for (final e in history) {
    if (e.meal == meal && e.food != null) (meals[e.date] ??= []).add(e);
  }
  final ranked = <({InsightItem item, double score})>[];
  for (final group in meals.values) {
    if (!group.any((e) => current.contains(e.foodId))) continue;
    final key =
        '$meal::${(group.map((e) => e.foodId).toList()..sort()).join("|")}';
    if (settings.blockedCombos.contains(key)) continue;
    for (final e in group) {
      if (current.contains(e.foodId) ||
          e.macros.kcal <= 0 ||
          e.macros.kcal > remaining) {
        continue;
      }
      final combined = '$meal::${([...current, e.foodId]..sort()).join("|")}';
      if (settings.blockedCombos.contains(combined)) continue;
      var score = gapScore(e.macros,
          remainKcal: remaining,
          remainProtein: goals.protein - totals.protein,
          remainFat: goals.fat - totals.fat,
          remainCarbs: goals.carbs - totals.carbs);
      if (settings.reducedCombos.contains(key) ||
          settings.reducedCombos.contains(combined)) {
        score *= .15;
      }
      if (score > 0) {
        ranked
            .add((item: InsightItem(food: e.food!, qty: e.qty), score: score));
      }
    }
  }
  ranked.sort((a, b) => b.score.compareTo(a.score));
  final seen = <String>{};
  return ranked
      .where((r) => seen.add(r.item.food.id))
      .take(_kMaxSuggestions)
      .map((r) => r.item)
      .toList();
}

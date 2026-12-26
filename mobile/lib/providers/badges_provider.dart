import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/badge.dart';
import '../providers/foods_provider.dart';
import '../providers/settings_provider.dart';

// ---------------------------------------------------------------------------
// BadgesState
// ---------------------------------------------------------------------------
class BadgesState {
  /// String IDs of all badges earned so far (write-once, never removed).
  final Set<String> earned;
  final bool loading;
  /// Queue of newly-earned badge stringIds waiting to be shown as popups.
  final List<String> newlyEarnedQueue;

  const BadgesState({
    this.earned = const {},
    this.loading = true,
    this.newlyEarnedQueue = const [],
  });

  BadgesState copyWith({
    Set<String>? earned,
    bool? loading,
    List<String>? newlyEarnedQueue,
  }) =>
      BadgesState(
        earned: earned ?? this.earned,
        loading: loading ?? this.loading,
        newlyEarnedQueue: newlyEarnedQueue ?? this.newlyEarnedQueue,
      );

  BadgesState reconcile(
    Set<String>? saved,
    Set<String>? computed, {
    required bool announce,
  }) {
    if (saved == null) return copyWith(loading: false);
    final known = {...earned, ...saved};
    final unlocks = announce ? computed?.difference(known) : null;
    return copyWith(
      earned: {...known, ...?computed},
      loading: false,
      newlyEarnedQueue: [
        ...newlyEarnedQueue,
        if (unlocks != null)
          for (final badge in kBadges)
            if (unlocks.contains(badge.stringId)) badge.stringId,
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// BadgesNotifier
// ---------------------------------------------------------------------------
class BadgesNotifier extends StateNotifier<BadgesState> {
  BadgesNotifier(this._ref) : super(const BadgesState()) {
    load();
  }

  final Ref _ref;
  final _supabase = Supabase.instance.client;

  String? _owner;
  Future<void> _pending = Future.value();

  Future<void> load() => _schedule(announce: false);

  Future<void> recompute() => _schedule(announce: true);

  // Serialize startup, sign-in reloads and rapid entry edits so a late load
  // cannot overwrite a newer queue or cache.
  Future<void> _schedule({required bool announce}) {
    final id = _supabase.auth.currentUser?.id;
    final next = _pending.then((_) => _refresh(id, announce));
    _pending = next.catchError((Object _) {});
    return next;
  }

  bool _current(String? id) => mounted && _supabase.auth.currentUser?.id == id;

  Future<void> _refresh(String? id, bool announce) async {
    if (!_current(id)) return;
    if (id == null) {
      _owner = null;
      state = const BadgesState(loading: false);
      return;
    }

    final key = 'earned_badges_$id';
    SharedPreferences? prefs;
    if (_owner != id) {
      _owner = id;
      state = const BadgesState();
    }
    try {
      prefs = await SharedPreferences.getInstance();
      if (!_current(id)) return;
      final cached = prefs.getStringList(key);
      if (cached != null) {
        state = state.copyWith(earned: {...state.earned, ...cached});
      }
    } catch (_) {
      // Local storage is optional. Still verify history against Supabase.
    }

    // Recheck on each edit to include unlocks from other devices. A failed
    // read is unknown history, never evidence that every badge is new.
    final Set<String> saved;
    try {
      final rows = await _supabase
          .from('user_badges')
          .select('badge_id')
          .eq('user_id', id);
      saved = (rows as List).map((r) => r['badge_id'] as String).toSet();
    } catch (_) {
      if (_current(id)) {
        state = state.reconcile(null, null, announce: false);
      }
      return;
    }
    if (!_current(id)) return;
    final computed = await _computeFromData();
    if (!_current(id)) return;

    state = state.reconcile(saved, computed, announce: announce);
    final earned = state.earned;

    try {
      await prefs?.setStringList(key, earned.toList());
    } catch (_) {
      // Continue with remote persistence if the local cache is unavailable.
    }
    final missing = earned.difference(saved);
    if (missing.isEmpty || !_current(id)) return;
    try {
      await _supabase.from('user_badges').upsert(
        [for (final badge in missing) {'user_id': id, 'badge_id': badge}],
        onConflict: 'user_id,badge_id',
        ignoreDuplicates: true,
      );
    } catch (_) {
      // Retry missing rows on the next refresh without replaying the popup.
    }
  }

  Future<Set<String>?> _computeFromData() async {
    final user = _supabase.auth.currentUser;
    if (user == null) return null;

    // Fetch all entries with food macro data.
    List<RawBadgeEntry> entries = [];
    try {
      final rows = await _supabase
          .from('entries')
          .select('date, qty, foods(kcal, protein, carbs, fat, unit, category)')
          .eq('user_id', user.id);
      entries = (rows as List)
          .map((r) => RawBadgeEntry.fromRow(r as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return null;
    }
    if (!_current(user.id)) return null;

    // Get foods list from provider.
    final foods = _ref.read(foodListProvider);
    final userFoodsCount = foods.length;
    final hasHomeRecipe = foods.any((f) => f.category == 'homeRecipe');

    // Goals resolver + default food IDs for badge exclusion.
    final settings = _ref.read(settingsProvider);
    final defaultFoodIds = settings.defaultFoodIds.toSet();
    ({double kcal, double protein, double carbs, double fat}) goalsForDate(String date) {
      final g = settings.goalsForDate(date);
      return (kcal: g.kcal, protein: g.protein, carbs: g.carbs, fat: g.fat);
    }

    return computeEarnedBadgeStringIds(
      entries: entries,
      userFoodsCount: userFoodsCount,
      hasHomeRecipe: hasHomeRecipe,
      defaultFoodIds: defaultFoodIds,
      goalsForDate: goalsForDate,
    );
  }

  /// Removes the first badge from the popup queue (call after dialog is dismissed).
  void popQueue() {
    if (state.newlyEarnedQueue.isEmpty) return;
    state = state.copyWith(
      newlyEarnedQueue: state.newlyEarnedQueue.sublist(1),
    );
  }

  /// Returns the 3 most recently earned badges (by kBadges list order, latest id first).
  List<BadgeDef> get recentBadges {
    final earnedDefs = kBadges
        .where((b) => state.earned.contains(b.stringId))
        .toList()
      ..sort((a, b) => b.id.compareTo(a.id));
    return earnedDefs.take(3).toList();
  }
}

// ---------------------------------------------------------------------------
// Provider
// ---------------------------------------------------------------------------
final badgesProvider =
    StateNotifierProvider<BadgesNotifier, BadgesState>((ref) {
  return BadgesNotifier(ref);
});

/// Convenience: how many badges have been earned.
final earnedBadgeCountProvider = Provider<int>((ref) {
  return ref.watch(badgesProvider).earned.length;
});

/// First badge in the unlock popup queue (null when queue is empty).
final badgeUnlockQueueProvider = Provider<BadgeDef?>((ref) {
  final queue = ref.watch(badgesProvider).newlyEarnedQueue;
  if (queue.isEmpty) return null;
  try {
    return kBadges.firstWhere((b) => b.stringId == queue.first);
  } catch (_) {
    return null;
  }
});

/// Convenience: 3 most recently earned BadgeDefs.
final recentBadgesProvider = Provider<List<BadgeDef>>((ref) {
  final earned = ref.watch(badgesProvider).earned;
  return (kBadges.where((b) => earned.contains(b.stringId)).toList()
        ..sort((a, b) => b.id.compareTo(a.id)))
      .take(3)
      .toList();
});

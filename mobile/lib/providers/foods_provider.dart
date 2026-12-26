import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/food.dart';
import 'entries_provider.dart';

final _supabase = Supabase.instance.client;

// ---------------------------------------------------------------------------
// Foods list notifier — loads all user foods, supports CRUD.
// ---------------------------------------------------------------------------
class FoodsNotifier extends StateNotifier<AsyncValue<List<Food>>> {
  FoodsNotifier(this._ref) : super(const AsyncValue.loading()) {
    fetch();
  }

  final Ref _ref;

  Future<void> fetch() async {
    state = const AsyncValue.loading();
    try {
      final data = await _supabase
          .from('foods')
          .select()
          .order('created_at', ascending: false);
      state = AsyncValue.data(
        (data as List).map((j) => Food.fromJson(j as Map<String, dynamic>)).toList(),
      );
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<Food?> addFood(Map<String, dynamic> insertData) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return null;
    try {
      final row = await _supabase
          .from('foods')
          .insert({...insertData, 'user_id': userId})
          .select()
          .single();
      final food = Food.fromJson(row as Map<String, dynamic>);
      // Newest first — prepend to list
      state = state.whenData((list) => [food, ...list]);
      return food;
    } catch (_) {
      return null;
    }
  }

  Future<bool> updateFood(String id, Map<String, dynamic> updates) async {
    try {
      final row = await _supabase
          .from('foods')
          .update(updates)
          .eq('id', id)
          .select()
          .single();
      final updated = Food.fromJson(row as Map<String, dynamic>);
      state = state.whenData(
        (list) => list.map((f) => f.id == id ? updated : f).toList(),
      );
      // Force entries to refetch so the updated name/macros appear in the log.
      _ref.invalidate(entriesProvider);
      _ref.invalidate(entriesInRangeProvider);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> deleteFood(String id) async {
    try {
      final deleted = await _supabase
          .from('foods')
          .delete()
          .eq('id', id)
          .select('id')
          .maybeSingle();
      if (deleted == null) return false;
      state = state.whenData((list) => list.where((f) => f.id != id).toList());
      return true;
    } catch (_) {
      return false;
    }
  }
}

final foodsProvider =
    StateNotifierProvider<FoodsNotifier, AsyncValue<List<Food>>>(
  (ref) => FoodsNotifier(ref),
);

/// Convenience: foods as a flat list (empty while loading).
final foodListProvider = Provider<List<Food>>((ref) {
  return ref.watch(foodsProvider).valueOrNull ?? [];
});

/// Lookup food by id.
final foodByIdProvider = Provider.family<Food?, String>((ref, id) {
  return ref.watch(foodListProvider).where((f) => f.id == id).firstOrNull;
});

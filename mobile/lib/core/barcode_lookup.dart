import 'package:supabase_flutter/supabase_flutter.dart';

import 'open_food_facts.dart';

Future<Map<String, dynamic>?> lookupScannedFood(
  String barcode, {
  Future<Map<String, dynamic>?> Function(String)? fallback,
  String language = 'en',
}) async {
  final food = await fetchFoodByBarcode(barcode, language: language);
  final hasMacros = ['protein', 'carbs', 'fat'].any((key) {
    final value = food?[key];
    return value is num && value.isFinite && value >= 0;
  });
  // USDA Branded Foods fallback supports GTIN-12, GTIN-13 and GTIN-14.
  if (hasMacros || !RegExp(r'^\d{12,14}$').hasMatch(barcode)) return food;

  try {
    return await (fallback ?? _fetchUsdaFood)(barcode) ?? food;
  } catch (_) {
    if (food == null) rethrow;
    // Keep the identified product available for manual nutrition entry.
    return food;
  }
}

Future<Map<String, dynamic>?> _fetchUsdaFood(String barcode) async {
  final client = Supabase.instance.client;
  if (client.auth.currentSession == null) return null;
  final response = await client.functions.invoke('usda-barcode',
      body: {'barcode': barcode}).timeout(const Duration(seconds: 5));
  final result = response.data as Map<String, dynamic>;
  return result['food'] as Map<String, dynamic>?;
}

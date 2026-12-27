import 'package:supabase_flutter/supabase_flutter.dart';

import 'open_food_facts.dart';

Future<Map<String, dynamic>?> lookupScannedFood(
  String barcode, {
  Future<Map<String, dynamic>?> Function(String)? fallback,
}) async {
  final food = await fetchFoodByBarcode(barcode);
  if (food != null) return food;

  // USDA Branded Foods fallback supports GTIN-12, GTIN-13 and GTIN-14.
  if (!RegExp(r'^\d{12,14}$').hasMatch(barcode)) return null;
  return (fallback ?? _fetchUsdaFood)(barcode);
}

Future<Map<String, dynamic>?> _fetchUsdaFood(String barcode) async {
  final client = Supabase.instance.client;
  if (client.auth.currentSession == null) return null;
  final response = await client.functions.invoke('usda-barcode',
      body: {'barcode': barcode}).timeout(const Duration(seconds: 5));
  final result = response.data as Map<String, dynamic>;
  return result['food'] as Map<String, dynamic>?;
}

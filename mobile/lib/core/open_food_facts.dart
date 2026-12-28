import 'dart:convert';
import 'package:http/http.dart' as http;

/// Fetches nutrition data from Open Food Facts by barcode.
/// Returns null when the product has no usable record. Lookup failures throw.
Future<Map<String, dynamic>?> fetchFoodByBarcode(String barcode,
    {String language = 'en'}) async {
  final uri = Uri(
    scheme: 'https',
    host: 'world.openfoodfacts.org',
    pathSegments: ['api', 'v0', 'product', '$barcode.json'],
  );
  final response = await http.get(uri, headers: {
    'User-Agent': 'MacroTracker-Mobile/1.0'
  }).timeout(const Duration(seconds: 10));

  if (response.statusCode == 404) return null;
  if (response.statusCode != 200) {
    throw http.ClientException(
        'Lookup returned HTTP ${response.statusCode}', uri);
  }
  final data = jsonDecode(response.body) as Map<String, dynamic>;
  if (data['status'] == 0) return null;
  if (data['status'] != 1 || data['product'] is! Map<String, dynamic>) {
    throw const FormatException('Unexpected Open Food Facts response');
  }

  final product = data['product'] as Map<String, dynamic>;
  final nutriments = product['nutriments'] as Map<String, dynamic>? ?? {};

  double? per100g(String key) {
    final normalized = nutriments['${key}_100g'];
    final raw =
        product['nutrition_data_per'] == '100g' ? nutriments[key] : null;
    final value = normalized ?? raw;
    if (value is num) return value.toDouble();
    return value is String ? double.tryParse(value) : null;
  }

  final localized =
      language == 'fr' ? (product['product_name_fr'] as String?)?.trim() : null;
  final name = localized != null && localized.isNotEmpty
      ? localized
      : (product['product_name'] as String?)?.trim() ?? '';
  final brand = (product['brands'] as String?)?.trim() ?? '';
  if (name.isEmpty) return null;

  return {
    'name': name,
    'brand': brand.isEmpty ? null : brand,
    'unit': 'per100g',
    'kcal': per100g('energy-kcal'),
    'protein': per100g('proteins'),
    'carbs': per100g('carbohydrates'),
    'fat': per100g('fat'),
    'category': null,
  };
}

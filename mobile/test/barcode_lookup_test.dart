import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:macrotracker_mobile/core/barcode_lookup.dart';

void main() {
  test('Open Food Facts macros skip USDA, and errors stay distinct from misses',
      () async {
    var fallbackCalls = 0;
    Future<Map<String, dynamic>?> fallback(String code) async {
      fallbackCalls++;
      expect(code, '044000032029');
      return {'name': 'USDA match'};
    }

    Future<Map<String, dynamic>?> lookup(String body, int status) =>
        http.runWithClient(
          () => lookupScannedFood('044000032029', fallback: fallback),
          () => MockClient((_) async => http.Response(body, status)),
        );

    final hit = await lookup(
        '{"status":1,"product":{"product_name":"OFF","nutriments":{"proteins_100g":0}}}',
        200);
    expect(hit?['name'], 'OFF');
    await expectLater(lookup('', 503), throwsA(isA<http.ClientException>()));
    await expectLater(lookup('{}', 200), throwsFormatException);
    expect(fallbackCalls, 0);

    expect((await lookup('{"status":0}', 200))?['name'], 'USDA match');
    expect(fallbackCalls, 1);
  });

  test('a named product with calories but no macros tries USDA first',
      () async {
    const code = '021000658831';
    Future<Map<String, dynamic>?> lookup(
      Future<Map<String, dynamic>?> Function(String) fallback,
    ) =>
        http.runWithClient(
          () => lookupScannedFood(code, fallback: fallback),
          () => MockClient((_) async => http.Response(
                '{"status":1,"product":{"product_name":"Kraft Macaroni & Cheese","nutriments":{"energy-kcal_100g":350}}}',
                200,
              )),
        );

    final hit = await lookup((barcode) async {
      expect(barcode, code);
      return {'name': 'USDA match', 'protein': 12};
    });
    expect(hit?['protein'], 12);
    expect(
        (await lookup((_) async => null))?['name'], 'Kraft Macaroni & Cheese');
    expect(
      (await lookup(
          (_) async => throw http.ClientException('Unavailable')))?['name'],
      'Kraft Macaroni & Cheese',
    );
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:macrotracker_mobile/core/barcode_lookup.dart';

void main() {
  test('only an Open Food Facts miss calls the USDA fallback', () async {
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

    final hit =
        await lookup('{"status":1,"product":{"product_name":"OFF"}}', 200);
    expect(hit?['name'], 'OFF');
    await expectLater(lookup('', 503), throwsA(isA<http.ClientException>()));
    await expectLater(lookup('{}', 200), throwsFormatException);
    expect(fallbackCalls, 0);

    expect((await lookup('{"status":0}', 200))?['name'], 'USDA match');
    expect(fallbackCalls, 1);
  });
}

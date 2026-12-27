import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:macrotracker_mobile/theme.dart';
import 'package:macrotracker_mobile/widgets/barcode_scanner_sheet.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  testWidgets('a miss keeps the camera running and allows another lookup',
      (tester) async {
    await Supabase.initialize(
      url: 'https://example.test',
      anonKey: 'test-key',
      authOptions: const FlutterAuthClientOptions(
        autoRefreshToken: false,
        localStorage: EmptyLocalStorage(),
      ),
    );
    addTearDown(() => Supabase.instance.dispose());
    const channelPrefix = 'dev.steenbakker.mobile_scanner/scanner';
    final messenger = tester.binding.defaultBinaryMessenger;
    var starts = 0;
    var stops = 0;
    messenger.setMockMethodCallHandler(
      const MethodChannel('$channelPrefix/method'),
      (call) async {
        switch (call.method) {
          case 'request':
            return true;
          case 'start':
            starts++;
            return {
              'textureId': 1,
              'size': {'width': 640.0, 'height': 480.0},
            };
          case 'stop':
            stops++;
        }
        return null;
      },
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('$channelPrefix/event'),
      (_) async => null,
    );

    Map<String, dynamic>? result;
    var lookups = 0;
    final client = MockClient((request) async {
      lookups++;
      if (lookups == 1) return http.Response('{"status":0}', 200);
      if (lookups == 2) return http.Response('', 503);
      return http.Response(
        '{"status":1,"product":{"product_name":"Oats"}}',
        200,
      );
    });
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await showBarcodeScannerSheet(context);
            },
            child: const Text('Open scanner'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('Open scanner'));
    await tester.pumpAndSettle();

    void detect(String code) {
      final scanner = tester.widget<MobileScanner>(find.byType(MobileScanner));
      scanner.onDetect!(BarcodeCapture(barcodes: [Barcode(rawValue: code)]));
    }

    Finder frameWithColor(Color color) => find.byWidgetPredicate(
          (widget) =>
              widget is AnimatedContainer &&
              (widget.decoration as BoxDecoration?)?.border ==
                  Border.all(color: color, width: 3),
        );

    await http.runWithClient(() async {
      detect('012345678905');
      await tester.pumpAndSettle();
      expect(find.textContaining('Product not found'), findsOneWidget);
      expect(frameWithColor(AppColors.danger), findsOneWidget);
      expect(find.byType(Texture), findsOneWidget);
      expect(stops, 0);

      detect('012345678905');
      await tester.pump();
      expect(lookups, 1);

      detect('036000291452');
      await tester.pumpAndSettle();
      expect(find.text('Lookup failed. Try again.'), findsOneWidget);
      expect(starts, 1);
      expect(stops, 0);

      await tester.tap(find.text('Retry barcode lookup'));
      await tester.pump();
      expect(find.text('Product found.'), findsOneWidget);
      expect(frameWithColor(AppColors.success), findsOneWidget);
      expect(result, isNull);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      expect(result?['name'], 'Oats');
      expect(find.byType(MobileScanner), findsNothing);
    }, () => client);
  });
}

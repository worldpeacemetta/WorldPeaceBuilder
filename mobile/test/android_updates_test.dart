import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macrotracker_mobile/updates/android_updates.dart';
import 'package:macrotracker_mobile/updates/update_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const data = {
    'code': 6,
    'version': '1.0.4',
    'en': 'New feature',
    'fr': 'Nouveauté'
  };
  final latest = Release.parse(data);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('published feed is well formed and links stay on the private repository',
      () {
    final release = Release.parse(
        jsonDecode(File('android-release.json').readAsStringSync()));
    expect(release.apk.host, 'github.com');
    final overridden = Release.parse({...data, 'url': 'https://example.org'});
    expect(overridden.apk.toString(),
        'https://github.com/worldpeacemetta/AppDistribution/releases/download/atable-android-6/ATable-1.0.4-code6.apk');
    expect(() => Release.parse({...data, 'version': '../elsewhere'}),
        throwsFormatException);
    expect(() => Release.parse({...data, 'code': 0}), throwsFormatException);
  });

  test('uses the installed build and never offers equal or older releases',
      () async {
    const channel = MethodChannel('atable/updates');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
        channel, (_) async => {'version': '1.0.4', 'code': 6});
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    for (final code in [5, 6]) {
      final service = AndroidUpdates(
          fetch: () async => Release.parse({...data, 'code': code}));
      expect(await service.check(manual: true), isNull);
    }
  });

  test(
      'automatic checks are daily across restarts and manual checks bypass snooze',
      () async {
    var calls = 0;
    AndroidUpdates service() => AndroidUpdates(
          installed: () async => (version: '1.0.3', code: 5),
          fetch: () async {
            calls++;
            return latest;
          },
        );
    expect(await service().check(), latest);
    expect(await service().check(), isNull);
    expect(calls, 1);
    await service().remindLater();
    expect(await service().check(), isNull);
    expect(await service().check(manual: true), latest);
    expect(calls, 2);
  });

  test(
      'network failure respects daily throttle and allows immediate manual retry',
      () async {
    var offline = true;
    final service = AndroidUpdates(
      installed: () async => (version: '1.0.3', code: 5),
      fetch: () async {
        if (offline) throw const SocketException('offline');
        return latest;
      },
    );
    await expectLater(service.check(), throwsA(isA<SocketException>()));
    offline = false;
    expect(await service.check(), isNull);
    expect(await service.check(manual: true), latest);
  });

  for (final fr in [true, false]) {
    testWidgets('localized release notes and actions (French = $fr)',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(body: UpdateDialog(release: latest, french: fr))));
      expect(find.text(fr ? latest.fr : latest.en), findsOneWidget);
      expect(find.text(fr ? 'Mettre à jour' : 'Update now'), findsOneWidget);
      expect(find.text(fr ? 'Me le rappeler plus tard' : 'Remind me later'),
          findsOneWidget);
    });
  }
}

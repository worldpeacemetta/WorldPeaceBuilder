import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

typedef Installed = ({String version, int code});

class Release {
  final String version;
  final int code;
  final String en;
  final String fr;

  Release.parse(Map<String, dynamic> data)
      : version = data['version'] as String,
        code = data['code'] as int,
        en = (data['en'] as String).trim(),
        fr = (data['fr'] as String).trim() {
    if (!RegExp(r'^\d+\.\d+\.\d+$').hasMatch(version) ||
        code < 1 ||
        [en, fr].any((s) => s.isEmpty || s.length > 2000)) {
      throw const FormatException('Invalid Android release');
    }
  }

  // Never accept a download host or path from the public feed.
  Uri get apk => Uri.https('github.com',
      '/worldpeacemetta/AppDistribution/releases/download/atable-android-$code/ATable-$version-code$code.apk');
}

class AndroidUpdates {
  AndroidUpdates({this.fetch = _fetch, this.installed = _installed});

  final Future<Release> Function() fetch;
  final Future<Installed> Function() installed;
  static const _last = 'atable.updates.lastCheck';
  static const _later = 'atable.updates.remindAfter';
  static const _day = Duration(days: 1);

  static Future<Installed> _installed() async {
    final info = await const MethodChannel('atable/updates')
        .invokeMapMethod<String, dynamic>('installed');
    return (version: info!['version'] as String, code: info['code'] as int);
  }

  Future<Release> installedReleaseNotes() async {
    final local = await installed();
    final release = await _fetchRelease('release-notes/${local.code}.json');
    if (release.code != local.code || release.version != local.version) {
      throw const FormatException('Release notes do not match installed build');
    }
    return release;
  }

  static Future<Release> _fetch() => _fetchRelease('android-release.json');

  static Future<Release> _fetchRelease(String path) async {
    final uri = Uri.https('raw.githubusercontent.com',
        '/worldpeacemetta/WorldPeaceBuilder/main/mobile/$path');
    final response = await http.get(uri).timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) throw const FormatException('Unavailable');
    return Release.parse(
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>);
  }

  Future<void> remindLater() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_later, DateTime.now().add(_day).millisecondsSinceEpoch);
  }

  Future<Release?> check({bool manual = false}) async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now().millisecondsSinceEpoch;
    final elapsed = now - (prefs.getInt(_last) ?? 0);
    if (!manual &&
        ((elapsed >= 0 && elapsed < _day.inMilliseconds) ||
            now < (prefs.getInt(_later) ?? 0))) {
      return null;
    }
    await prefs.setInt(_last, now);
    final local = await installed();
    final latest = await fetch();
    return latest.code > local.code ? latest : null;
  }
}

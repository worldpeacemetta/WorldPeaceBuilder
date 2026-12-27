import '../l10n/localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'at_table.dart';

bool get supportsBiometricLock =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

const _channel = MethodChannel('atable/biometrics');
String _preference(String userId) => 'atable.biometricUnlock.$userId';

Future<bool> _enabled(String userId) async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getBool(_preference(userId)) ?? false;
}

Future<bool> _nativeCheck(AppLocalizations l10n, String method) async {
  try {
    return await _channel.invokeMethod<bool>(
            method, {'title': l10n.unlockTable, 'cancel': l10n.cancel}) ??
        false;
  } on PlatformException {
    return false;
  } on MissingPluginException {
    return false;
  }
}

class BiometricSetting extends StatefulWidget {
  const BiometricSetting({super.key, required this.userId});
  final String userId;

  @override
  State<BiometricSetting> createState() => _BiometricSettingState();
}

class _BiometricSettingState extends State<BiometricSetting> {
  late final _initial = _enabled(widget.userId);
  bool? _value;
  bool _busy = false;

  Future<void> _change(bool enabled) async {
    final l10n = context.l10n;
    setState(() => _busy = true);
    try {
      if (enabled && !await _nativeCheck(l10n, 'available')) {
        _message(l10n.setUpASupportedFingerprintOrFaceUnlockIn);
        return;
      }
      if (!await _nativeCheck(l10n, 'authenticate') || !mounted) return;
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setBool(_preference(widget.userId), enabled)) {
        _message(l10n.couldNotSaveYourSecuritySetting);
        return;
      }
      if (mounted) setState(() => _value = enabled);
    } catch (_) {
      _message(l10n.couldNotSaveYourSecuritySetting);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _message(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
        future: _initial,
        builder: (context, snapshot) => SwitchListTile(
          secondary: const Icon(Icons.fingerprint),
          title: Text(context.l10n.unlockWithBiometrics),
          subtitle: Text(snapshot.hasError
              ? context.l10n.securitySettingUnavailable
              : context.l10n.requireBiometricsWhenTableStartsOnThisDevice),
          value: _value ?? snapshot.data ?? false,
          onChanged: snapshot.hasData && !_busy ? _change : null,
        ),
      );
}

class BiometricLock extends StatefulWidget {
  const BiometricLock({
    super.key,
    required this.userId,
    required this.signOut,
    required this.onUnlocked,
    required this.child,
  });

  final String userId;
  final Future<void> Function() signOut;
  final VoidCallback onUnlocked;
  final Widget child;

  @override
  State<BiometricLock> createState() => _BiometricLockState();
}

class _BiometricLockState extends State<BiometricLock> {
  bool _checking = true;
  bool _unlocked = false;
  bool _busy = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _checkPreference();
  }

  Future<void> _checkPreference() async {
    try {
      final enabled = await _enabled(widget.userId);
      if (!mounted) return;
      setState(() {
        _unlocked = !enabled;
        _checking = false;
      });
      if (!enabled) widget.onUnlocked();
      if (enabled) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !_busy && !_unlocked) _unlock();
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _checking = false;
          _message = context.l10n.couldNotReadTheSecuritySettingSignInAgain;
        });
      }
    }
  }

  Future<void> _unlock() async {
    setState(() => _busy = true);
    final success = await _nativeCheck(context.l10n, 'authenticate');
    if (!mounted) return;
    setState(() {
      _busy = false;
      _unlocked = success;
      _message = success ? null : context.l10n.tryAgainOrSignOutAndSignInWith;
    });
    if (success) widget.onUnlocked();
  }

  Future<void> _signOut() async {
    setState(() => _busy = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = _preference(widget.userId);
      await widget.signOut();
      // Require fresh opt-in after password recovery.
      await prefs.remove(key);
    } catch (_) {
      if (mounted) {
        setState(() => _message = context.l10n.couldNotSignOutPleaseTryAgain);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_unlocked) return widget.child;
    return Theme(
      data: AtTable.theme(Theme.of(context)),
      child: Builder(
        builder: (context) => Scaffold(
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const Icon(Icons.fingerprint, size: 44),
                    const SizedBox(height: 12),
                    Text(context.l10n.unlockTable,
                        style: AtTable.display(context, 42)),
                    if (_checking)
                      const Center(child: CircularProgressIndicator())
                    else ...[
                      if (_message != null)
                        Text(_message!, textAlign: TextAlign.center),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: _busy ? null : _unlock,
                        child: Text(context.l10n.unlockWithBiometrics),
                      ),
                      TextButton(
                        onPressed: _busy ? null : _signOut,
                        child: Text(context.l10n.signOutAndSignInAgain),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

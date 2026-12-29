import '../widgets/language_picker.dart';
import 'password_recovery.dart';
import '../l10n/auth_localization.dart';
import '../l10n/localization.dart';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_brand.dart';
import '../providers/auth_provider.dart';
import '../providers/badges_provider.dart';
import '../providers/entries_provider.dart';
import '../providers/foods_provider.dart';
import '../providers/log_history_provider.dart';
import '../providers/settings_provider.dart';
import '../theme.dart';
import '../updates/android_updates.dart';
import '../widgets/at_table.dart';

enum _AuthMode { signIn, signUp }

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  _AuthMode _mode = _AuthMode.signIn;
  bool _loading = false;
  String? _error;

  final _usernameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _obscurePw = true;
  late final _buildInfo = _loadBuildInfo();

  Future<Installed?> _loadBuildInfo() async {
    try {
      if (kIsWeb) {
        final response = await http
            .get(Uri.base.resolve('version.json'))
            .timeout(const Duration(seconds: 5));
        if (response.statusCode != 200) return null;
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final version = data['version'];
        final code = int.tryParse('${data['build_number']}');
        if (version is String && version.isNotEmpty && code != null) {
          return (version: version, code: code);
        }
      } else if (defaultTargetPlatform == TargetPlatform.android) {
        return await AndroidUpdates().installed();
      }
    } on Exception {
      // The form is usable when build metadata is unavailable.
    }
    return null;
  }

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (_mode == _AuthMode.signIn) {
        await signInWithUsername(_usernameCtrl.text, _passwordCtrl.text);
        // Flush any stale data from a previous session before loading fresh.
        ref.invalidate(foodsProvider);
        ref.invalidate(entriesProvider);
        ref.invalidate(loggedDatesProvider);
        ref.invalidate(badgesProvider);
        // Pull settings and badges from Supabase immediately after sign-in.
        await ref.read(settingsProvider.notifier).syncFromSupabase();
        ref.read(badgesProvider.notifier).load();
      } else {
        // Username is collected during the onboarding questionnaire; use the
        // email prefix as a temporary placeholder.
        final tempUsername = _emailCtrl.text.trim().split('@').first;
        final response = await signUp(
          language: ref.read(settingsProvider).language,
          username: tempUsername,
          email: _emailCtrl.text,
          password: _passwordCtrl.text,
        );
        if (mounted && response.session == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.l10n.confirmSignupEmail)),
          );
          setState(() {
            _mode = _AuthMode.signIn;
            _usernameCtrl.text = _emailCtrl.text.trim();
            _passwordCtrl.clear();
          });
        }
      }
    } on AuthException catch (e) {
      if (mounted) {
        setState(() => _error = localizedAuthError(context.l10n, e,
            signingUp: _mode == _AuthMode.signUp));
      }
    } catch (e) {
      if (mounted)
        setState(() => _error = _mode == _AuthMode.signUp
            ? context.l10n.authSignupFailed
            : context.l10n.authenticationFailed);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: AtTable.theme(Theme.of(context)),
      child: Builder(builder: _buildAtTable),
    );
  }

  Widget _buildAtTable(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColorScheme.of(context);
    final isSignIn = _mode == _AuthMode.signIn;
    final action = isSignIn ? context.l10n.signIn : context.l10n.createAccount;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const LanguagePicker(),
                  if (MediaQuery.sizeOf(context).height >= 700)
                    Center(
                      child: ShaderMask(
                        blendMode: BlendMode.dstIn,
                        shaderCallback: (bounds) => const RadialGradient(
                          colors: [Colors.white, Colors.transparent],
                          stops: [.77, 1],
                        ).createShader(bounds),
                        child: Image.asset(
                          'assets/at_table/onboarding-logo.png',
                          width: 58,
                          height: 58,
                          excludeFromSemantics: true,
                        ),
                      ),
                    ),
                  Semantics(
                    header: true,
                    child: Text(
                      appName,
                      textAlign: TextAlign.center,
                      style: AtTable.display(context, 56),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    context.l10n.foodMacroJournal,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 18),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Image.asset(
                      'assets/at_table/meal_inspiration/avocado-egg-toast.jpg',
                      height:
                          MediaQuery.sizeOf(context).height < 700 ? 72 : 136,
                      fit: BoxFit.cover,
                      alignment: const Alignment(0, .1),
                      excludeFromSemantics: true,
                    ),
                  ),
                  const SizedBox(height: 16),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.card,
                      border: Border.all(color: colors.border),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: AutofillGroup(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextField(
                              key: ValueKey(_mode),
                              controller: isSignIn ? _usernameCtrl : _emailCtrl,
                              decoration: InputDecoration(
                                labelText: isSignIn
                                    ? context.l10n.usernameOrEmail
                                    : context.l10n.email,
                                prefixIcon: Icon(
                                  isSignIn
                                      ? Icons.person_outline
                                      : Icons.email_outlined,
                                ),
                              ),
                              autofillHints: isSignIn
                                  ? const [AutofillHints.username]
                                  : const [AutofillHints.email],
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              autocorrect: false,
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _passwordCtrl,
                              decoration: InputDecoration(
                                labelText: context.l10n.password,
                                prefixIcon: const Icon(Icons.lock_outline),
                                suffixIcon: IconButton(
                                  tooltip: _obscurePw
                                      ? context.l10n.showPassword
                                      : context.l10n.hidePassword,
                                  icon: Icon(_obscurePw
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined),
                                  onPressed: () =>
                                      setState(() => _obscurePw = !_obscurePw),
                                ),
                              ),
                              autofillHints: isSignIn
                                  ? const [AutofillHints.password]
                                  : const [AutofillHints.newPassword],
                              obscureText: _obscurePw,
                              autocorrect: false,
                              enableSuggestions: false,
                              textInputAction: TextInputAction.done,
                              onSubmitted: (_) => _submit(),
                            ),
                            if (isSignIn)
                              TextButton(
                                onPressed: _loading
                                    ? null
                                    : () {
                                        final input = _usernameCtrl.text.trim();
                                        Navigator.of(context)
                                            .push(MaterialPageRoute<void>(
                                          builder: (_) => PasswordRecovery(
                                              email: input.contains('@')
                                                  ? input
                                                  : ''),
                                        ));
                                      },
                                child: Text(context.l10n.forgotPassword),
                              ),
                            if (_error case final error?) ...[
                              const SizedBox(height: 12),
                              Semantics(
                                liveRegion: true,
                                child: Text(
                                  error,
                                  style:
                                      TextStyle(color: theme.colorScheme.error),
                                ),
                              ),
                            ],
                            const SizedBox(height: 16),
                            FilledButton(
                              onPressed: _loading ? null : _submit,
                              style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(48),
                              ),
                              child: _loading
                                  ? SizedBox.square(
                                      dimension: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        semanticsLabel: action,
                                      ),
                                    )
                                  : Text(action),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _loading
                        ? null
                        : () => setState(() {
                              _mode = isSignIn
                                  ? _AuthMode.signUp
                                  : _AuthMode.signIn;
                              _error = null;
                            }),
                    child: Text(
                      isSignIn
                          ? context.l10n.donTHaveAnAccountSignUp
                          : context.l10n.alreadyHaveAnAccountSignIn,
                      textAlign: TextAlign.center,
                    ),
                  ),
                  FutureBuilder<Installed?>(
                    future: _buildInfo,
                    builder: (context, snapshot) {
                      final build = snapshot.data;
                      if (build == null) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          context.l10n.versionValueBuildValue(
                              (build.version).toString(),
                              (build.code).toString()),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.textMuted,
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

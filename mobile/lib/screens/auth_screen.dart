import 'package:flutter/material.dart';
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
  final _emailCtrl    = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _obscurePw = true;

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() { _loading = true; _error = null; });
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
        await signUp(
          username: tempUsername,
          email: _emailCtrl.text,
          password: _passwordCtrl.text,
        );
      }
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final isSignIn = _mode == _AuthMode.signIn;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Logo / header
                Icon(Icons.local_fire_department_rounded,
                    size: 56, color: AppColorScheme.of(context).kcalColor),
                const SizedBox(height: 12),
                Text(
                  appName,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: cs.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  isSignIn ? 'Sign in to continue' : 'Create your account',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: cs.textMuted, fontSize: 14),
                ),
                const SizedBox(height: 36),

                // Username field — shown only for sign-in (used for lookup)
                if (isSignIn) ...[
                  TextField(
                    controller: _usernameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Username or email',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                    textInputAction: TextInputAction.next,
                    autocorrect: false,
                  ),
                  const SizedBox(height: 14),
                ],

                // Email (sign-up only)
                if (!isSignIn) ...[
                  TextField(
                    controller: _emailCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      prefixIcon: Icon(Icons.email_outlined),
                    ),
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autocorrect: false,
                  ),
                  const SizedBox(height: 14),
                ],

                // Password field
                TextField(
                  controller: _passwordCtrl,
                  decoration: InputDecoration(
                    labelText: 'Password',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(_obscurePw
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined),
                      onPressed: () => setState(() => _obscurePw = !_obscurePw),
                    ),
                  ),
                  obscureText: _obscurePw,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _submit(),
                ),

                if (_error != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.danger.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.danger.withValues(alpha: 0.4)),
                    ),
                    child: Text(
                      _error!,
                      style: const TextStyle(color: AppColors.danger, fontSize: 13),
                    ),
                  ),
                ],

                const SizedBox(height: 24),

                ElevatedButton(
                  onPressed: _loading ? null : _submit,
                  child: _loading
                      ? const SizedBox(
                          height: 20, width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(isSignIn ? 'Sign In' : 'Create Account'),
                ),

                const SizedBox(height: 20),

                TextButton(
                  onPressed: () => setState(() {
                    _mode = isSignIn ? _AuthMode.signUp : _AuthMode.signIn;
                    _error = null;
                  }),
                  child: Text(
                    isSignIn
                        ? "Don't have an account? Sign up"
                        : 'Already have an account? Sign in',
                    style: TextStyle(color: cs.textMuted, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'badges_provider.dart';
import 'entries_provider.dart';
import 'foods_provider.dart';
import 'log_history_provider.dart';
import 'settings_provider.dart';

final _supabase = Supabase.instance.client;

// ---------------------------------------------------------------------------
// Auth state — ChangeNotifier so GoRouter can refreshListenable on it.
// ---------------------------------------------------------------------------
class AuthStateNotifier extends ChangeNotifier {
  AuthStateNotifier() {
    final subscription = _supabase.auth.onAuthStateChange.listen((state) {
      if (state.event == AuthChangeEvent.passwordRecovery) recovering = true;
      if (state.event == AuthChangeEvent.signedOut) recovering = false;
      notifyListeners();
    }, onError: (Object error) => notifyListeners());
    _cancel = subscription.cancel;
  }

  late final Future<void> Function() _cancel;
  bool recovering = false;

  @override
  void dispose() {
    _cancel();
    super.dispose();
  }

  void finishRecovery() {
    recovering = false;
    notifyListeners();
  }
}

final authStateProvider = ChangeNotifierProvider<AuthStateNotifier>(
  (_) => AuthStateNotifier(),
);

final currentUserProvider = Provider<User?>((ref) {
  ref.watch(authStateProvider); // rebuild when auth changes
  return _supabase.auth.currentUser;
});

// ---------------------------------------------------------------------------
// Sign-in helpers
// ---------------------------------------------------------------------------

/// Sign in with username or email + password.
Future<AuthResponse> signInWithUsername(String username, String password) async {
  final input = username.trim();

  // If it looks like an email, sign in directly without the RPC lookup.
  if (input.contains('@')) {
    return _supabase.auth.signInWithPassword(email: input, password: password);
  }

  // Otherwise resolve username → email via the Supabase RPC.
  final dynamic result = await _supabase.rpc(
    'get_email_by_username',
    params: {'p_username': input.toLowerCase()},
  );

  final email = result as String?;
  if (email == null || email.isEmpty) {
    throw const AuthException('Username not found. Try signing in with your email instead.');
  }
  return _supabase.auth.signInWithPassword(email: email, password: password);
}

/// Sign up with username, email, and password.
Future<AuthResponse> signUp({
  required String username,
  required String language,
  required String email,
  required String password,
}) async {
  return _supabase.auth.signUp(
    email: email.trim(),
    emailRedirectTo: 'com.worldpeacemetta.macrotracker://confirm',
    password: password,
    data: {
      'language': language,
      'username': username.trim().toLowerCase(),
      // display_username is set at the end of the onboarding questionnaire,
      // so _onboardingDone() correctly returns false until onboarding completes.
    },
  );
}

Future<void> signOut() => _supabase.auth.signOut();


Future<void> signOutAndClearData(WidgetRef ref) async {
  await ref.read(settingsProvider.notifier).clearLocalCache();
  await signOut();
  if (!ref.context.mounted) return;
  ref.invalidate(foodsProvider);
  ref.invalidate(entriesProvider);
  ref.invalidate(loggedDatesProvider);
  ref.invalidate(badgesProvider);
}

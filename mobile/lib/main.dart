import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/app_brand.dart';
import 'l10n/localization.dart';
import 'router.dart';
import 'theme.dart';
import 'updates/update_ui.dart';
import 'providers/auth_provider.dart';
import 'providers/badges_provider.dart';
import 'widgets/biometric_lock.dart';
import 'widgets/home_screen_widgets.dart';
import 'providers/settings_provider.dart';
import 'providers/visual_style_provider.dart';
import 'widgets/badge_unlock_dialog.dart';

// Supabase credentials — anon key is safe to embed in client code.
const _supabaseUrl = 'https://cyngucsrcouldnsrtvml.supabase.co';
const _supabaseAnonKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9'
    '.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImN5bmd1Y3NyY291bGRuc3J0dm1sIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NjM1NjA3NTAsImV4cCI6MjA3OTEzNjc1MH0'
    '.xOTe7_R48fWxh68Q13DLK2hABmQwEaFNARtieiwXR4U';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: _supabaseUrl, anonKey: _supabaseAnonKey);
  if (Supabase.instance.client.auth.currentUser == null) {
    unawaited(callHomeWidget<void>('clear'));
  }
  runApp(const ProviderScope(child: MacroTrackerApp()));
}

class MacroTrackerApp extends ConsumerStatefulWidget {
  const MacroTrackerApp({super.key});

  @override
  ConsumerState<MacroTrackerApp> createState() => _MacroTrackerAppState();
}

class _MacroTrackerAppState extends ConsumerState<MacroTrackerApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleUpdateCheck();
  }

  void _scheduleUpdateCheck() {
    if (!supportsAppUpdates) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final router = ref.read(routerProvider);
      final ctx = router.routerDelegate.navigatorKey.currentContext;
      if (ctx != null && ctx.mounted) {
        checkForUpdates(
          ctx,
          isFrench: () =>
              mounted && ref.read(settingsProvider).language == 'fr',
        );
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Re-sync from Supabase whenever the app returns to the foreground so
  /// changes made on the web app (goal schedule, body stats, goals) are
  /// picked up without a full restart.
  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycleState) {
    if (lifecycleState == AppLifecycleState.resumed) {
      ref.read(settingsProvider.notifier).syncFromSupabase();
      _scheduleUpdateCheck();
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(themeModeProvider);
    final language = ref.watch(settingsProvider.select((s) => s.language));
    final userId =
        supportsBiometricLock ? ref.watch(currentUserProvider)?.id : null;

    if (supportsHomeWidgets) {
      ref.listen(currentUserProvider.select((user) => user?.id), (oldId, newId) {
        if (oldId != null && oldId != newId) {
          unawaited(callHomeWidget<void>('clear'));
        }
      });
    }

    // Show badge unlock popup whenever a new badge enters the queue.
    ref.listen<dynamic>(badgeUnlockQueueProvider, (prev, next) {
      if (next == null) return;
      // Only trigger on a new item (prev was null or different badge).
      if (prev == next) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = router.routerDelegate.navigatorKey.currentContext;
        if (ctx != null && ctx.mounted) {
          showBadgeUnlockDialog(
            ctx,
            next,
            atTable: ref.read(visualStyleProvider) == VisualStyle.atTable,
          );
        }
      });
    });

    return MaterialApp.router(
      title: appName,
      locale: Locale(language == 'fr' ? 'fr' : 'en'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      routerConfig: router,
      builder: (context, child) {
        if (userId == null) return child!;
        return BiometricLock(
          key: ValueKey(userId),
          userId: userId,
          signOut: () => signOutAndClearData(ref),
          onUnlocked: _scheduleUpdateCheck,
          child: child!,
        );
      },
    );
  }
}

import '../../l10n/localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../providers/settings_provider.dart';
import '../../theme.dart';
import '../../updates/update_ui.dart';
import '../../widgets/biometric_lock.dart';
import '../../widgets/profile_drawer.dart';
import 'profile_appearance.dart';

class GeneralScreen extends ConsumerStatefulWidget {
  const GeneralScreen({super.key, this.accountOnly = false, this.onSignOut});

  final bool accountOnly;
  final Future<void> Function(BuildContext)? onSignOut;

  @override
  ConsumerState<GeneralScreen> createState() => _GeneralScreenState();
}

class _GeneralScreenState extends ConsumerState<GeneralScreen> {
  final _supabase = Supabase.instance.client;

  late final TextEditingController _usernameCtrl;
  late final TextEditingController _emailCtrl;

  bool _savingUsername = false;
  bool _savingEmail = false;
  String? _usernameError;
  String? _emailError;
  String? _usernameSuccess;
  String? _emailSuccess;

  @override
  void initState() {
    super.initState();
    final user = _supabase.auth.currentUser;
    _usernameCtrl = TextEditingController(
      text: user?.userMetadata?['display_username'] as String? ?? '',
    );
    _emailCtrl = TextEditingController(text: user?.email ?? '');
  }

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveUsername() async {
    final l10n = context.l10n;
    final displayValue = _usernameCtrl.text.trim();
    if (displayValue.isEmpty) return;
    final lowerValue = displayValue.toLowerCase();

    setState(() {
      _savingUsername = true;
      _usernameError = null;
      _usernameSuccess = null;
    });
    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) throw Exception(l10n.notSignedIn);

      // Update profiles table — this is what get_email_by_username RPC queries,
      // so it must be updated for login and web-app display to stay in sync.
      await _supabase.from('profiles').update({
        'username': lowerValue,
        'display_username': displayValue
      }).eq('id', userId);

      // Also update auth user metadata for in-app display consistency.
      await _supabase.auth.updateUser(
        UserAttributes(data: {
          'display_username': displayValue,
          'username': lowerValue,
        }),
      );

      if (mounted) setState(() => _usernameSuccess = l10n.usernameUpdated);
    } on PostgrestException catch (e) {
      final msg =
          (e.message.contains('duplicate') || e.message.contains('unique'))
              ? l10n.thatUsernameIsAlreadyTaken
              : l10n.genericSaveError;
      if (mounted) setState(() => _usernameError = msg);
    } on AuthException {
      if (mounted) setState(() => _usernameError = l10n.genericSaveError);
    } catch (e) {
      if (mounted) setState(() => _usernameError = l10n.genericSaveError);
    } finally {
      if (mounted) setState(() => _savingUsername = false);
    }
  }

  Future<void> _saveEmail() async {
    final value = _emailCtrl.text.trim();
    if (value.isEmpty || !value.contains('@')) return;
    setState(() {
      _savingEmail = true;
      _emailError = null;
      _emailSuccess = null;
    });
    try {
      await _supabase.auth.updateUser(UserAttributes(email: value));
      if (mounted) {
        setState(() => _emailSuccess =
            context.l10n.confirmationSentToValue((value).toString()));
      }
    } on AuthException {
      if (mounted) setState(() => _emailError = context.l10n.genericSaveError);
    } catch (e) {
      if (mounted) setState(() => _emailError = context.l10n.genericSaveError);
    } finally {
      if (mounted) setState(() => _savingEmail = false);
    }
  }

  Future<void> _showChangePasswordDialog(BuildContext context) async {
    final newPwCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    bool obscure = true;
    String? error;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(context.l10n.changePassword),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: newPwCtrl,
                obscureText: obscure,
                decoration: InputDecoration(
                  labelText: context.l10n.newPassword,
                  suffixIcon: IconButton(
                    icon: Icon(obscure
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined),
                    onPressed: () => setDialogState(() => obscure = !obscure),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: confirmCtrl,
                obscureText: obscure,
                decoration:
                    InputDecoration(labelText: context.l10n.confirmPassword),
              ),
              if (error != null) ...[
                const SizedBox(height: 10),
                Text(
                  error!,
                  style: const TextStyle(color: AppColors.danger, fontSize: 13),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(context.l10n.cancel),
            ),
            TextButton(
              onPressed: () async {
                if (newPwCtrl.text.length < 6) {
                  setDialogState(() =>
                      error = context.l10n.passwordMustBeAtLeast6Characters);
                  return;
                }
                if (newPwCtrl.text != confirmCtrl.text) {
                  setDialogState(
                      () => error = context.l10n.passwordsDoNotMatch);
                  return;
                }
                try {
                  await _supabase.auth
                      .updateUser(UserAttributes(password: newPwCtrl.text));
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(context.l10n.passwordUpdated)),
                    );
                  }
                } on AuthException {
                  setDialogState(() => error = context.l10n.genericSaveError);
                } catch (e) {
                  setDialogState(() => error = context.l10n.genericSaveError);
                }
              },
              child: Text(context.l10n.save),
            ),
          ],
        ),
      ),
    );

    newPwCtrl.dispose();
    confirmCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    return ProfileAppearance(
      builder: (context, atTable) => _buildSettings(context, settings, atTable),
    );
  }

  Widget _buildSettings(
      BuildContext context, AppSettings settings, bool atTable) {
    final cs = AppColorScheme.of(context);
    final account = _SettingsCard(children: [
      // Username
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.l10n.username,
              style: TextStyle(fontSize: 12, color: cs.textMuted),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _usernameCtrl,
                    autocorrect: false,
                    decoration: InputDecoration(
                      hintText: context.l10n.yourUsername,
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  height: 40,
                  child: ElevatedButton(
                    onPressed: _savingUsername ? null : _saveUsername,
                    style: ElevatedButton.styleFrom(
                      minimumSize: Size.zero,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                    ),
                    child: _savingUsername
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(context.l10n.save),
                  ),
                ),
              ],
            ),
            if (_usernameError != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(_usernameError!,
                    style:
                        const TextStyle(color: AppColors.danger, fontSize: 12)),
              ),
            if (_usernameSuccess != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(_usernameSuccess!,
                    style: const TextStyle(
                        color: AppColors.success, fontSize: 12)),
              ),
          ],
        ),
      ),
      const Divider(height: 20, indent: 16),
      // Email
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.l10n.email,
              style: TextStyle(fontSize: 12, color: cs.textMuted),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    decoration: InputDecoration(
                      hintText: context.l10n.youExampleCom,
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  height: 40,
                  child: ElevatedButton(
                    onPressed: _savingEmail ? null : _saveEmail,
                    style: ElevatedButton.styleFrom(
                      minimumSize: Size.zero,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                    ),
                    child: _savingEmail
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(context.l10n.save),
                  ),
                ),
              ],
            ),
            if (_emailError != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(_emailError!,
                    style:
                        const TextStyle(color: AppColors.danger, fontSize: 12)),
              ),
            if (_emailSuccess != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(_emailSuccess!,
                    style: const TextStyle(
                        color: AppColors.success, fontSize: 12)),
              ),
          ],
        ),
      ),
      const Divider(height: 20, indent: 16),
      // Change password
      _TappableRow(
        icon: Icons.lock_outline,
        label: context.l10n.changePassword,
        onTap: () => _showChangePasswordDialog(context),
        isLast: true,
      ),
    ]);

    if (widget.accountOnly) {
      final userId = _supabase.auth.currentUser?.id;
      return ProfileSettingsPage(
        title: context.l10n.manageAccount,
        atTable: atTable,
        children: [
          ProfileSectionLabel(context.l10n.accountDetails, atTable: atTable),
          account,
          if (supportsBiometricLock && userId != null) ...[
            const SizedBox(height: 24),
            ProfileSectionLabel(context.l10n.security, atTable: atTable),
            _SettingsCard(children: [BiometricSetting(userId: userId)]),
          ],
          if (widget.onSignOut != null)
            TextButton.icon(
              onPressed: () => widget.onSignOut!(context),
              icon: const Icon(Icons.logout),
              label: Text(context.l10n.signOut),
            ),
        ],
      );
    }
    final french = settings.language == 'fr';
    return ProfileSettingsPage(
      title: context.l10n.general,
      atTable: atTable,
      children: [
        ProfileSectionLabel(context.l10n.account, atTable: atTable),
        account,
        const SizedBox(height: 24),
        ProfileSectionLabel(context.l10n.preferences, atTable: atTable),
        _SettingsCard(
          children: [
            ListTile(
              title: Text(context.l10n.appearance),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => showProfilePreference(
                context,
                atTable: atTable,
                appearance: true,
              ),
            ),
            ListTile(
              title: Text(context.l10n.language),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => showProfilePreference(
                context,
                atTable: atTable,
                appearance: false,
              ),
            ),
          ],
        ),
        if (supportsAppUpdates) ...[
          const SizedBox(height: 24),
          ProfileSectionLabel('À Table', atTable: atTable),
          _SettingsCard(
            children: [
              UpdateTile(french: french),
              ListTile(
                title: Text(french ? 'Nouveautés' : 'What’s New'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => showInstalledReleaseNotes(
                  context,
                  atTable: atTable,
                  french: french,
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 32),
      ],
    );
  }
}

void showProfilePreference(
  BuildContext context, {
  required bool atTable,
  required bool appearance,
}) {
  showProfileDrawer(
    context,
    title: appearance ? context.l10n.appearance : context.l10n.language,
    atTable: atTable,
    builder: (_) => Consumer(
      builder: (context, ref, _) {
        final settings = ref.watch(settingsProvider);
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: appearance
              ? _appearanceOptions(context, ref, settings)
              : _languageOptions(context, ref, settings, atTable),
        );
      },
    ),
  );
}

Widget _appearanceOptions(
        BuildContext context, WidgetRef ref, AppSettings settings) =>
    _SettingsCard(
      children: [
        _ThemeRow(
          value: 'system',
          icon: Icons.brightness_auto_outlined,
          label: context.l10n.systemDefault,
          current: settings.theme,
          onTap: () => ref
              .read(settingsProvider.notifier)
              .update(settings.copyWith(theme: 'system')),
        ),
        const Divider(height: 1, indent: 56),
        _ThemeRow(
          value: 'dark',
          icon: Icons.dark_mode_outlined,
          label: context.l10n.dark,
          current: settings.theme,
          onTap: () => ref
              .read(settingsProvider.notifier)
              .update(settings.copyWith(theme: 'dark')),
        ),
        const Divider(height: 1, indent: 56),
        _ThemeRow(
          value: 'light',
          icon: Icons.light_mode_outlined,
          label: context.l10n.light,
          current: settings.theme,
          onTap: () => ref
              .read(settingsProvider.notifier)
              .update(settings.copyWith(theme: 'light')),
          isLast: true,
        ),
      ],
    );

Future<void> _saveLanguage(BuildContext context, WidgetRef ref, String language) async {
  final saved = await ref.read(settingsProvider.notifier).setLanguage(language, syncAccount: true);
  if (!saved && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.genericSaveError)));
  }
}

Widget _languageOptions(BuildContext context, WidgetRef ref,
        AppSettings settings, bool atTable) =>
    _SettingsCard(
      children: [
        _LanguageRow(
          flag: '🇬🇧',
          atTable: atTable,
          label: context.l10n.english,
          code: 'en',
          current: settings.language,
          onTap: () => _saveLanguage(context, ref, 'en'),
        ),
        const Divider(height: 1, indent: 56),
        _LanguageRow(
          flag: '🇫🇷',
          atTable: atTable,
          label: 'Français',
          code: 'fr',
          current: settings.language,
          onTap: () => _saveLanguage(context, ref, 'fr'),
          isLast: true,
        ),
      ],
    );

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: cs.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.border),
      ),
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(children: children),
    );
  }
}

class _TappableRow extends StatelessWidget {
  const _TappableRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isLast = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: isLast
          ? const BorderRadius.vertical(bottom: Radius.circular(16))
          : BorderRadius.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(icon, color: AppColorScheme.of(context).textMuted, size: 20),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: AppColorScheme.of(context).textPrimary,
                ),
              ),
            ),
            Icon(Icons.chevron_right_rounded,
                color: AppColorScheme.of(context).textMuted, size: 20),
          ],
        ),
      ),
    );
  }
}

class _ThemeRow extends StatelessWidget {
  const _ThemeRow({
    required this.value,
    required this.icon,
    required this.label,
    required this.current,
    required this.onTap,
    this.isLast = false,
  });

  final String value;
  final IconData icon;
  final String label;
  final String current;
  final VoidCallback onTap;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final selected = current == value;
    return InkWell(
      onTap: onTap,
      borderRadius: isLast
          ? const BorderRadius.vertical(bottom: Radius.circular(16))
          : BorderRadius.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          children: [
            Icon(
              icon,
              color: selected ? cs.proteinColor : cs.textMuted,
              size: 20,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: selected ? cs.proteinColor : cs.textPrimary,
                ),
              ),
            ),
            if (selected)
              Icon(Icons.check_rounded, color: cs.proteinColor, size: 20),
          ],
        ),
      ),
    );
  }
}

class _LanguageRow extends StatelessWidget {
  const _LanguageRow({
    required this.flag,
    required this.atTable,
    required this.label,
    required this.code,
    required this.current,
    required this.onTap,
    this.isLast = false,
  });

  final String flag;
  final bool atTable;
  final String label;
  final String code;
  final String current;
  final VoidCallback onTap;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final cs = AppColorScheme.of(context);
    final selected = current == code;
    return InkWell(
      onTap: onTap,
      borderRadius: isLast
          ? const BorderRadius.vertical(bottom: Radius.circular(16))
          : BorderRadius.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          children: [
            if (atTable)
              Container(
                alignment: Alignment.center,
                width: 31,
                height: 27,
                decoration: BoxDecoration(
                  color: cs.bg,
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text(
                  code.toUpperCase(),
                  style: TextStyle(
                      color: cs.kcalColor,
                      fontSize: 10,
                      fontWeight: FontWeight.w700),
                ),
              )
            else
              Text(flag, style: const TextStyle(fontSize: 22)),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: selected ? cs.proteinColor : cs.textPrimary,
                ),
              ),
            ),
            if (selected)
              Icon(Icons.check_rounded, color: cs.proteinColor, size: 20),
          ],
        ),
      ),
    );
  }
}

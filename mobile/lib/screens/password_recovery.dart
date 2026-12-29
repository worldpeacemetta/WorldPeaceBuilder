import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../l10n/localization.dart';
import '../providers/auth_provider.dart';
import '../widgets/at_table.dart';

class PasswordRecovery extends ConsumerStatefulWidget {
  const PasswordRecovery({super.key, this.email = '', this.reset = false});
  final String email;
  final bool reset;

  @override
  ConsumerState<PasswordRecovery> createState() => _PasswordRecoveryState();
}

class _PasswordRecoveryState extends ConsumerState<PasswordRecovery> {
  final form = GlobalKey<FormState>();
  late String value = widget.email;
  bool busy = false;
  bool sent = false;
  bool failed = false;

  Future<void> submit() async {
    if (busy || !form.currentState!.validate()) return;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final auth = Supabase.instance.client.auth;
      if (widget.reset) {
        await auth.updateUser(UserAttributes(password: value));
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(context.l10n.passwordUpdated)));
          ref.read(authStateProvider).finishRecovery();
        }
      } else {
        await auth.resetPasswordForEmail(value.trim(),
            redirectTo: 'com.worldpeacemetta.macrotracker://recovery');
        if (mounted) setState(() => sent = true);
      }
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Theme(
        data: AtTable.theme(Theme.of(context)),
        child: Builder(builder: _buildForm),
      );

  Widget _buildForm(BuildContext context) {
    final strings = context.l10n;
    final reset = widget.reset;
    return Scaffold(
      appBar: AppBar(),
      body: Form(
        key: form,
        child: ListView(padding: const EdgeInsets.all(24), children: [
          Text(reset ? strings.newPassword : strings.forgotPassword,
              style: AtTable.display(context, 38)),
          const SizedBox(height: 24),
          if (sent)
            Text(strings.recoverySent)
          else ...[
            TextFormField(
              initialValue: widget.email,
              enabled: !busy,
              obscureText: reset,
              autocorrect: false,
              enableSuggestions: false,
              keyboardType: reset
                  ? TextInputType.visiblePassword
                  : TextInputType.emailAddress,
              autofillHints: [
                reset ? AutofillHints.newPassword : AutofillHints.email
              ],
              decoration: InputDecoration(
                  labelText:
                      reset ? context.l10n.password : context.l10n.email),
              onChanged: (v) => value = v,
              validator: (v) {
                if (reset) {
                  return (v ?? '').length >= 6
                      ? null
                      : (strings.passwordMustBeAtLeast6Characters);
                }
                return RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(v!.trim())
                    ? null
                    : strings.invalidRecoveryEmail;
              },
              onFieldSubmitted: reset ? null : (_) => submit(),
            ),
            if (reset)
              TextFormField(
                enabled: !busy,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(labelText: strings.confirmPassword),
                validator: (v) =>
                    v == value ? null : strings.passwordsDoNotMatch,
                onFieldSubmitted: (_) => submit(),
              ),
            if (failed) Text(strings.recoveryFailed),
            const SizedBox(height: 16),
            FilledButton(
                style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48)),
                onPressed: busy ? null : submit,
                child: Text(reset ? strings.save : strings.sendRecoveryLink)),
          ],
          if (reset)
            TextButton(
                onPressed: busy ? null : () => signOutAndClearData(ref),
                child: Text(strings.signOut)),
        ]),
      ),
    );
  }
}

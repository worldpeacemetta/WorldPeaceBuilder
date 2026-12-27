import '../../l10n/localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_brand.dart';
import '../../providers/settings_provider.dart';
import '../../providers/visual_style_provider.dart';
import '../../theme.dart';
import '../../widgets/at_table.dart';
import '../../widgets/at_table_commit_button.dart';

class ProfileAppearance extends ConsumerWidget {
  const ProfileAppearance({super.key, required this.builder});

  final Widget Function(BuildContext context, bool atTable) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final atTable = ref.watch(visualStyleProvider) == VisualStyle.atTable;
    if (!atTable) return builder(context, false);

    return Theme(
      data: AtTable.theme(Theme.of(context)),
      child: Builder(builder: (context) => builder(context, true)),
    );
  }
}

class ProfileSettingsPage extends StatelessWidget {
  const ProfileSettingsPage({
    super.key,
    required this.title,
    required this.atTable,
    required this.children,
  });

  final String title;
  final bool atTable;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: atTable
            ? Text(appName, style: AtTable.display(context, 28))
            : Text(title),
        centerTitle: !atTable,
      ),
      body: ListView(
        keyboardDismissBehavior: atTable
            ? ScrollViewKeyboardDismissBehavior.onDrag
            : ScrollViewKeyboardDismissBehavior.manual,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
        children: [
          if (atTable) ...[
            Text(title, style: AtTable.display(context, 49)),
            const SizedBox(height: 22),
          ],
          ...children,
        ],
      ),
    );
  }
}

class ProfileSectionLabel extends StatelessWidget {
  const ProfileSectionLabel(this.title, {super.key, required this.atTable});

  final String title;
  final bool atTable;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(left: atTable ? 0 : 4, bottom: 8),
      child: Text(
        atTable ? title : title.toUpperCase(),
        style: atTable
            ? AtTable.display(context, 32)
            : TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColorScheme.of(context).textMuted,
                letterSpacing: 0.8,
              ),
      ),
    );
  }
}

class ProfileSaveButton extends StatefulWidget {
  const ProfileSaveButton({
    super.key,
    required this.atTable,
    required this.label,
    required this.confirmationLabel,
    required this.onSave,
  });

  final bool atTable;
  final String label;
  final String confirmationLabel;
  final Future<SettingsSaveResult> Function() onSave;

  @override
  State<ProfileSaveButton> createState() => _ProfileSaveButtonState();
}

class _ProfileSaveButtonState extends State<ProfileSaveButton> {
  bool _saving = false;
  bool _confirmed = false;

  Future<void> _save() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    final result = await widget.onSave();
    if (!mounted) return;
    if (result == SettingsSaveResult.saved && widget.atTable) {
      setState(() => _confirmed = true);
      await Future<void>.delayed(atTableConfirmationDuration);
      if (!mounted) return;
    } else {
      final message = switch (result) {
        SettingsSaveResult.saved => widget.confirmationLabel,
        SettingsSaveResult.savedLocally =>
          context.l10n.savedOnThisDeviceCouldNotSyncTryAgain,
        SettingsSaveResult.failed =>
          context.l10n.couldNotSaveYourChangesTryAgain,
      };
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
    setState(() {
      _saving = false;
      _confirmed = false;
    });
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: widget.atTable
            ? AtTableCommitButton(
                label: widget.label,
                confirmationLabel: widget.confirmationLabel,
                onPressed: _save,
                saving: _saving,
                confirmed: _confirmed,
              )
            : ElevatedButton(
                onPressed: _saving ? null : _save,
                child: Text(widget.label),
              ),
      );
}

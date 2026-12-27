import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../widgets/profile_drawer.dart';
import 'android_updates.dart';

bool get supportsAppUpdates =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

final _updates = AndroidUpdates();
bool _busy = false;

Future<void> checkForUpdates(BuildContext context,
    {required bool Function() isFrench, bool manual = false}) async {
  if (_busy) return;
  _busy = true;
  void message(String text) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  try {
    final release = await _updates.check(manual: manual);
    if (!context.mounted) return;
    final french = isFrench();
    if (release == null) {
      if (manual) {
        message(french ? 'À Table est à jour.' : 'À Table is up to date.');
      }
      return;
    }
    if (!manual &&
        (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed ||
            Navigator.of(context, rootNavigator: true).canPop())) {
      return;
    }
    final open = await showDialog<bool>(
      context: context,
      builder: (_) => UpdateDialog(release: release, french: french),
    );
    if (open != true) {
      await _updates.remindLater();
      return;
    }
    try {
      if (await launchUrl(release.apk, mode: LaunchMode.externalApplication)) {
        return;
      }
    } catch (_) {
      // The device may have no handler for HTTPS.
    }
    message(french ? 'Impossible d’ouvrir GitHub.' : 'Could not open GitHub.');
  } catch (_) {
    if (!context.mounted) return;
    if (manual) {
      message(isFrench()
          ? 'Vérification impossible. Réessayez plus tard.'
          : 'Could not check for updates. Please try again later.');
    }
  } finally {
    _busy = false;
  }
}

class UpdateDialog extends StatelessWidget {
  const UpdateDialog({super.key, required this.release, required this.french});
  final Release release;
  final bool french;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 9, sigmaY: 9),
      child: AlertDialog(
        backgroundColor: theme.colorScheme.surface.withValues(alpha: .93),
        scrollable: true,
        icon: const Icon(Icons.system_update_rounded, size: 36),
        title: Text(french ? 'Mise à jour disponible' : 'Update available'),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
                'À Table ${release.version} · ${french ? 'Compilation' : 'Build'} ${release.code}',
                style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            Text(french ? release.fr : release.en),
            const SizedBox(height: 16),
            Text(
                french
                    ? 'Connectez-vous à GitHub dans votre navigateur pour télécharger la mise à jour privée.'
                    : 'Sign in to GitHub in your browser to download the private update.',
                style: theme.textTheme.bodySmall),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(
                  french ? 'Me le rappeler plus tard' : 'Remind me later')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(french ? 'Mettre à jour' : 'Update now')),
        ],
      ),
    );
  }
}

class UpdateTile extends StatefulWidget {
  const UpdateTile({super.key, required this.french});
  final bool french;
  @override
  State<UpdateTile> createState() => _UpdateTileState();
}

class _UpdateTileState extends State<UpdateTile> {
  bool checking = false;

  @override
  Widget build(BuildContext context) => ListTile(
        leading: const Icon(Icons.system_update_rounded),
        title: Text(widget.french
            ? 'Rechercher des mises à jour'
            : 'Check for updates'),
        trailing: checking
            ? const SizedBox.square(
                dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.chevron_right),
        onTap: checking
            ? null
            : () async {
                setState(() => checking = true);
                await checkForUpdates(context,
                    isFrench: () => widget.french, manual: true);
                if (mounted) setState(() => checking = false);
              },
      );
}

void showInstalledReleaseNotes(
  BuildContext context, {
  required bool french,
  required bool atTable,
}) {
  showProfileDrawer(
    context,
    title: french ? 'Nouveautés' : 'What’s New',
    closeLabel: french ? 'Fermer' : 'Close',
    atTable: atTable,
    builder: (_) => SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 12),
      child: _InstalledReleaseNotesTile(french: french),
    ),
  );
}

class _InstalledReleaseNotesTile extends StatefulWidget {
  const _InstalledReleaseNotesTile({required this.french});

  final bool french;

  @override
  State<_InstalledReleaseNotesTile> createState() =>
      _InstalledReleaseNotesTileState();
}

class _InstalledReleaseNotesTileState
    extends State<_InstalledReleaseNotesTile> {
  late Future<Release> _notes = AndroidUpdates().installedReleaseNotes();

  @override
  Widget build(BuildContext context) => FutureBuilder<Release>(
        future: _notes,
        builder: (context, snapshot) {
          final release = snapshot.data;
          final french = widget.french;
          return ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 20),
            subtitle: Text(
              release != null
                  ? '${release.version} · ${french ? "Version" : "Build"} ${release.code}\n'
                      '${french ? release.fr : release.en}'
                  : snapshot.hasError
                      ? (french
                          ? 'Notes indisponibles. Touchez pour réessayer.'
                          : 'Release notes unavailable. Tap to retry.')
                      : (french
                          ? 'Chargement des notes de version…'
                          : 'Loading release notes…'),
            ),
            onTap: snapshot.hasError
                ? () => setState(() {
                      _notes = AndroidUpdates().installedReleaseNotes();
                    })
                : null,
          );
        },
      );
}

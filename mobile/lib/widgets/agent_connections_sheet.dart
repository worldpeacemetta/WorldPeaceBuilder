import '../l10n/localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'profile_drawer.dart';

const _scopes = {
  'journal': 'Meal journal and portions',
  'library': 'Foods and recipes',
  'goals': 'Nutrition goals and schedule',
  'body': 'Body measurements and weight history',
};

void showAgentConnectionsSheet(BuildContext context, {required bool atTable}) {
  showProfileDrawer(
    context,
    title: context.l10n.aiConnections2,
    atTable: atTable,
    builder: (_) => const _AgentConnectionsSheet(),
  );
}

class _AgentConnectionsSheet extends StatefulWidget {
  const _AgentConnectionsSheet();

  @override
  State<_AgentConnectionsSheet> createState() => _AgentConnectionsSheetState();
}

class _AgentConnectionsSheetState extends State<_AgentConnectionsSheet> {
  SupabaseClient get _client => Supabase.instance.client;
  late Future<List<Map<String, dynamic>>> _connections = _load();
  bool _busy = false;

  Future<List<Map<String, dynamic>>> _load() async {
    final result = await _client.rpc('macrotracker_agent_connections');
    return (result as List).cast<Map<String, dynamic>>();
  }

  void _reload() => setState(() => _connections = _load());

  Future<void> _add() async {
    final request = await showDialog<
        ({
          String label,
          List<String> scopes,
          bool untilRevoked
        })>(context: context, builder: (_) => const _AgentConsentDialog());
    if (!mounted || request == null) return;
    setState(() => _busy = true);
    try {
      final result = await _client.rpc(
        'macrotracker_agent_create',
        params: {
          'p_label': request.label,
          'p_scopes': request.scopes,
          'p_valid_days': request.untilRevoked ? 0 : 30,
        },
      ) as Map<String, dynamic>;
      if (!mounted) return;
      final token = result['token'] as String;
      await showDialog<void>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(context.l10n.connectionToken),
          content: Text(
            context.l10n.agentTokenInstructions(request.untilRevoked
                ? context.l10n.itStaysActiveUntilYouRevokeIt
                : context.l10n.itExpiresAfter30DaysYouCanRevokeIt),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: Text(context.l10n.done),
            ),
            FilledButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: token));
                if (dialog.mounted) Navigator.pop(dialog);
              },
              child: Text(context.l10n.copyToken),
            ),
          ],
        ),
      );
    } catch (_) {
      if (mounted) _showMessage(context.l10n.couldNotCreateThisConnection);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _connections = _load();
        });
      }
    }
  }

  Future<void> _edit(String id, String label, List<String> current) async {
    final request = await showDialog<
        ({String label, List<String> scopes, bool untilRevoked})>(
      context: context,
      builder: (_) => _AgentConsentDialog(
        existingLabel: label,
        existingScopes: current,
      ),
    );
    if (!mounted || request == null) return;
    setState(() => _busy = true);
    try {
      final changed = await _client.rpc<bool>(
        'macrotracker_agent_update_scopes',
        params: {
          'p_id': id,
          'p_scopes': request.scopes,
          'p_expected_scopes': current,
        },
      );
      if (!mounted) return;
      if (changed) {
        _showMessage(context.l10n.permissionsUpdatedTheSameTokenStillWorks);
      } else {
        _showMessage(
          context.l10n.thisConnectionHasChangedOrExpiredReviewItAgain,
        );
      }
    } catch (_) {
      if (mounted) _showMessage(context.l10n.couldNotUpdateThisConnection);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _connections = _load();
        });
      }
    }
  }

  Future<void> _changeExpiry(
    String id,
    String label,
    String previousExpiry,
  ) async {
    final wasUnlimited = previousExpiry == 'infinity';
    final choice = await showDialog<bool>(
      context: context,
      builder: (_) =>
          _ConnectionExpiryDialog(label: label, untilRevoked: wasUnlimited),
    );
    if (!mounted || choice == null || choice == wasUnlimited) return;
    setState(() => _busy = true);
    try {
      final changed = await _client.rpc<bool>(
        'macrotracker_agent_update_expiry',
        params: {
          'p_id': id,
          'p_until_revoked': choice,
          'p_expected_expiry': previousExpiry,
        },
      );
      if (!mounted) return;
      _showMessage(
        changed
            ? context.l10n.expirationUpdatedTheSameTokenStillWorks
            : context.l10n.thisConnectionHasChangedOrExpiredReviewItAgain,
      );
    } catch (_) {
      if (mounted) _showMessage(context.l10n.couldNotUpdateTheExpiration);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _connections = _load();
        });
      }
    }
  }

  Future<void> _revoke(String id, String label) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(context.l10n.revokeValue((label).toString())),
        content: Text(
          context.l10n.thisConnectionWillLoseAccessToFutureReads,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(context.l10n.revokeAccess),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() => _busy = true);
    try {
      await _client.rpc('macrotracker_agent_revoke', params: {'p_id': id});
    } catch (_) {
      if (mounted) _showMessage(context.l10n.couldNotRevokeThisConnection);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _connections = _load();
        });
      }
    }
  }

  void _showMessage(String message) => ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        children: [
          Text(
            context.l10n.giveANamedAiAgentReadOnlyAccessTo,
          ),
          const SizedBox(height: 12),
          FutureBuilder(
            future: _connections,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return TextButton(
                  onPressed: _reload,
                  child: Text(context.l10n.aiAccessIsUnavailableRetry),
                );
              }
              final connections = snapshot.data!;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (connections.isEmpty) Text(context.l10n.noConnectionsYet),
                  for (final connection in connections)
                    _connectionCard(connection),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _busy ? null : _add,
                    icon: const Icon(Icons.add),
                    label: Text(context.l10n.newConnection),
                  ),
                ],
              );
            },
          ),
        ],
      );

  Widget _connectionCard(Map<String, dynamic> connection) {
    final label = connection['label'] as String;
    final rawExpiry = connection['expires_at'] as String;
    final untilRevoked = rawExpiry == 'infinity';
    final expiry = untilRevoked ? null : DateTime.parse(rawExpiry).toLocal();
    final revoked = connection['revoked_at'] != null;
    final expired = expiry != null && !expiry.isAfter(DateTime.now());
    final status = revoked
        ? context.l10n.revoked
        : expired
            ? context.l10n.expired
            : expiry == null
                ? context.l10n.untilRevoked
                : context.l10n.expiresValue(
                    (DateFormat.yMMMd(context.l10n.localeName).format(expiry))
                        .toString());
    final currentScopes = (connection['scopes'] as List).cast<String>();
    final labels = currentScopes
        .map((scope) => (_scopes[scope] == null
            ? null
            : localizedLabel(context, _scopes[scope]!)))
        .whereType<String>()
        .join(', ');
    return Card(
      child: ListTile(
        title: Text(label),
        subtitle: Text('$labels\n$status'),
        trailing: revoked || expired
            ? null
            : PopupMenuButton<_ConnectionAction>(
                tooltip: context.l10n.manageValue((label).toString()),
                enabled: !_busy,
                onSelected: (action) {
                  final id = connection['id'] as String;
                  switch (action) {
                    case _ConnectionAction.edit:
                      _edit(id, label, currentScopes);
                    case _ConnectionAction.expiry:
                      _changeExpiry(id, label, rawExpiry);
                    case _ConnectionAction.revoke:
                      _revoke(id, label);
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: _ConnectionAction.edit,
                    child: Text(context.l10n.editPermissions),
                  ),
                  PopupMenuItem(
                    value: _ConnectionAction.expiry,
                    child: Text(context.l10n.changeExpiration),
                  ),
                  PopupMenuItem(
                    value: _ConnectionAction.revoke,
                    child: Text(context.l10n.revokeAccess),
                  ),
                ],
              ),
      ),
    );
  }
}

enum _ConnectionAction { edit, expiry, revoke }

class _AgentConsentDialog extends StatefulWidget {
  const _AgentConsentDialog({
    this.existingLabel,
    this.existingScopes = const [],
  });

  final String? existingLabel;
  final List<String> existingScopes;
  @override
  State<_AgentConsentDialog> createState() => _AgentConsentDialogState();
}

class _AgentConsentDialogState extends State<_AgentConsentDialog> {
  late final _name = TextEditingController(text: widget.existingLabel);
  late final _selected = widget.existingScopes.toSet();
  bool _untilRevoked = false;

  bool get _editing => widget.existingLabel != null;
  bool get _hasChanges =>
      !_editing ||
      _selected.length != widget.existingScopes.length ||
      !_selected.containsAll(widget.existingScopes);
  bool get _addsAccess =>
      _editing &&
      _selected.any((scope) => !widget.existingScopes.contains(scope));

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(
          _editing
              ? context.l10n
                  .editAccessForValue((widget.existingLabel).toString())
              : context.l10n.allowReadAccess,
        ),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              context.l10n.agentPrivacyNotice,
            ),
            const SizedBox(height: 10),
            if (!_editing)
              TextField(
                controller: _name,
                maxLength: 80,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(labelText: context.l10n.agentName),
              ),
            for (final scope in _scopes.entries)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(localizedLabel(context, scope.value)),
                value: _selected.contains(scope.key),
                onChanged: (value) => setState(() {
                  if (value == true) {
                    _selected.add(scope.key);
                  } else {
                    _selected.remove(scope.key);
                  }
                }),
              ),
            if (!_editing)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(context.l10n.untilRevoked),
                subtitle: Text(context.l10n.offTokenExpiresAfter30Days),
                value: _untilRevoked,
                onChanged: (value) => setState(() => _untilRevoked = value),
              ),
            if (_addsAccess)
              Text(
                context.l10n.savingLetsThisAgentReadTheNewlySelectedData,
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            onPressed:
                _name.text.trim().isEmpty || _selected.isEmpty || !_hasChanges
                    ? null
                    : () => Navigator.pop(context, (
                          label: _name.text.trim(),
                          scopes: _selected.toList(),
                          untilRevoked: _untilRevoked,
                        )),
            child: Text(_editing
                ? context.l10n.savePermissions
                : context.l10n.createReadOnlyToken),
          ),
        ],
      );
}

class _ConnectionExpiryDialog extends StatefulWidget {
  const _ConnectionExpiryDialog({
    required this.label,
    required this.untilRevoked,
  });

  final String label;
  final bool untilRevoked;

  @override
  State<_ConnectionExpiryDialog> createState() =>
      _ConnectionExpiryDialogState();
}

class _ConnectionExpiryDialogState extends State<_ConnectionExpiryDialog> {
  late bool _untilRevoked = widget.untilRevoked;

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(context.l10n.expirationForValue((widget.label).toString())),
        content: SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(context.l10n.untilRevoked),
          subtitle: Text(
            _untilRevoked
                ? context.l10n.theCurrentTokenWillStayActiveUntilYouRevoke
                : context.l10n.savingSetsTheTokenToExpire30DaysFrom,
          ),
          value: _untilRevoked,
          onChanged: (value) => setState(() => _untilRevoked = value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            onPressed: _untilRevoked == widget.untilRevoked
                ? null
                : () => Navigator.pop(context, _untilRevoked),
            child: Text(context.l10n.saveExpiration),
          ),
        ],
      );
}

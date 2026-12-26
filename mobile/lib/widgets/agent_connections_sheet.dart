import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'at_table.dart';

const _scopes = {
  'journal': 'Meal journal and portions',
  'library': 'Foods and recipes',
  'goals': 'Nutrition goals and schedule',
  'body': 'Body measurements and weight history',
};

void showAgentConnectionsSheet(BuildContext context, {required bool atTable}) {
  showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _AgentConnectionsSheet(atTable: atTable),
  );
}

class _AgentConnectionsSheet extends StatefulWidget {
  const _AgentConnectionsSheet({required this.atTable});
  final bool atTable;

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
    final request =
        await showDialog<
          ({String label, List<String> scopes, bool untilRevoked})
        >(context: context, builder: (_) => const _AgentConsentDialog());
    if (!mounted || request == null) return;
    setState(() => _busy = true);
    try {
      final result =
          await _client.rpc(
                'macrotracker_agent_create',
                params: {
                  'p_label': request.label,
                  'p_scopes': request.scopes,
                  'p_valid_days': request.untilRevoked ? 0 : 30,
                },
              )
              as Map<String, dynamic>;
      if (!mounted) return;
      final token = result['token'] as String;
      await showDialog<void>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('Connection token'),
          content: Text(
            'Copy this one-time token to the agent’s secure credential prompt. '
            '${request.untilRevoked ? 'It stays active until you revoke it.' : 'It expires after 30 days. You can revoke it at any time.'}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Done'),
            ),
            FilledButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: token));
                if (dialog.mounted) Navigator.pop(dialog);
              },
              child: const Text('Copy token'),
            ),
          ],
        ),
      );
    } catch (_) {
      if (mounted) _showMessage('Could not create this connection');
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
    final request =
        await showDialog<
          ({String label, List<String> scopes, bool untilRevoked})
        >(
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
        _showMessage('Permissions updated. The same token still works.');
      } else {
        _showMessage(
          'This connection has changed or expired. Review it again.',
        );
      }
    } catch (_) {
      if (mounted) _showMessage('Could not update this connection');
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
            ? 'Expiration updated. The same token still works.'
            : 'This connection has changed or expired. Review it again.',
      );
    } catch (_) {
      if (mounted) _showMessage('Could not update the expiration');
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
        title: Text('Revoke $label?'),
        content: const Text(
          'This connection will lose access to future reads.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Revoke access'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() => _busy = true);
    try {
      await _client.rpc('macrotracker_agent_revoke', params: {'p_id': id});
    } catch (_) {
      if (mounted) _showMessage('Could not revoke this connection');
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
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: FractionallySizedBox(
      heightFactor: 0.78,
      widthFactor: 1,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'AI connections',
                  style: widget.atTable
                      ? AtTable.display(context, 37)
                      : Theme.of(context).textTheme.headlineSmall,
                ),
              ),
              IconButton(
                tooltip: 'Close AI connections',
                onPressed: _busy ? null : () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const Text(
            'Give a named AI agent read-only access to the data you select.',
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
                  child: const Text('AI access is unavailable. Retry'),
                );
              }
              final connections = snapshot.data!;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (connections.isEmpty) const Text('No connections yet.'),
                  for (final connection in connections)
                    _connectionCard(connection),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _busy ? null : _add,
                    icon: const Icon(Icons.add),
                    label: const Text('New connection'),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    ),
  );

  Widget _connectionCard(Map<String, dynamic> connection) {
    final label = connection['label'] as String;
    final rawExpiry = connection['expires_at'] as String;
    final untilRevoked = rawExpiry == 'infinity';
    final expiry = untilRevoked ? null : DateTime.parse(rawExpiry).toLocal();
    final revoked = connection['revoked_at'] != null;
    final expired = expiry != null && !expiry.isAfter(DateTime.now());
    final status = revoked
        ? 'Revoked'
        : expired
        ? 'Expired'
        : expiry == null
        ? 'Until revoked'
        : 'Expires ${DateFormat.yMMMd().format(expiry)}';
    final currentScopes = (connection['scopes'] as List).cast<String>();
    final labels = currentScopes
        .map((scope) => _scopes[scope])
        .whereType<String>()
        .join(', ');
    return Card(
      child: ListTile(
        title: Text(label),
        subtitle: Text('$labels\n$status'),
        trailing: revoked || expired
            ? null
            : PopupMenuButton<_ConnectionAction>(
                tooltip: 'Manage $label',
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
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: _ConnectionAction.edit,
                    child: Text('Edit permissions'),
                  ),
                  PopupMenuItem(
                    value: _ConnectionAction.expiry,
                    child: Text('Change expiration'),
                  ),
                  PopupMenuItem(
                    value: _ConnectionAction.revoke,
                    child: Text('Revoke access'),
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
          ? 'Edit access for ${widget.existingLabel}'
          : 'Allow read access',
    ),
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'The agent can receive the selected data, including history. '
          'Its own privacy settings apply to data it has already read.',
        ),
        const SizedBox(height: 10),
        if (!_editing)
          TextField(
            controller: _name,
            maxLength: 80,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'Agent name'),
          ),
        for (final scope in _scopes.entries)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(scope.value),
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
            title: const Text('Until revoked'),
            subtitle: const Text('Off: token expires after 30 days'),
            value: _untilRevoked,
            onChanged: (value) => setState(() => _untilRevoked = value),
          ),
        if (_addsAccess)
          const Text(
            'Saving lets this agent read the newly selected data immediately.',
          ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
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
        child: Text(_editing ? 'Save permissions' : 'Create read-only token'),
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
    title: Text('Expiration for ${widget.label}'),
    content: SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: const Text('Until revoked'),
      subtitle: Text(
        _untilRevoked
            ? 'The current token will stay active until you revoke it.'
            : 'Saving sets the token to expire 30 days from today.',
      ),
      value: _untilRevoked,
      onChanged: (value) => setState(() => _untilRevoked = value),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _untilRevoked == widget.untilRevoked
            ? null
            : () => Navigator.pop(context, _untilRevoked),
        child: const Text('Save expiration'),
      ),
    ],
  );
}

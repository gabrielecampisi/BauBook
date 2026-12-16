import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../bau_design.dart';
import '../family/family_account.dart';
import '../family/family_device.dart';
import '../family/family_records.dart';
import '../l10n.dart';
import 'settings_layout.dart';
import 'family_sharing_screen.dart';
import 'family_archive_preview_screen.dart';

/// Private staging UI. Only reachable through a verified debug account.
/// No synchronization, entitlements, store purchases or animal access.
class FamilyGroupScreen extends StatefulWidget {
  const FamilyGroupScreen({super.key, required this.account});
  final FamilyAccountController account;
  @override
  State<FamilyGroupScreen> createState() => _FamilyGroupScreenState();
}

class _FamilyGroupScreenState extends State<FamilyGroupScreen> {
  final _joinCode = TextEditingController();
  List<FamilyJson> _families = [], _devices = [];
  bool _busy = false, _loaded = false, _canCreate = false, _entitled = false;
  bool _hasMore = false;
  String _after = '';
  String? _deviceId, _error, _inviteToken, _inviteFamily;
  FamilyAccountController get _account => widget.account;
  static final _id = RegExp(r'^[a-f0-9]{32}$');
  static final _token = RegExp(r'^[A-Za-z0-9_-]{43}$');
  List<FamilyJson> _maps(Object? value) =>
      (value as List).map(familyMap).toList();
  String _short(String id) => id.substring(0, 8);
  String _role(Object? role) => switch (role) {
    'owner' => l10n.familyGroupOwner,
    'member' => l10n.familyGroupMember,
    'guest' => l10n.familyGroupGuest,
    _ => throw const FormatException('Unknown group role'),
  };
  @override
  void initState() {
    super.initState();
    unawaited(_run(_refresh));
  }

  @override
  void dispose() {
    _joinCode.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() task) async {
    if (_busy || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await task();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = familyAccountDiagnostic(error);
        if (_account.accountId == null) {
          _families = [];
          _devices = [];
          _inviteToken = null;
          _inviteFamily = null;
          _loaded = false;
          _canCreate = false;
          _entitled = false;
        }
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _refresh() async {
    if (mounted) {
      setState(() {
        _loaded = false;
        _families = [];
        _devices = [];
        _canCreate = false;
        _entitled = false;
      });
    }
    final data = await _account.groupCall('list');
    final families = _maps(data['families']);
    for (final family in families) {
      if (!_id.hasMatch(family['familyId'] as String)) {
        throw const FormatException('Invalid group ID');
      }
      _role(family['role']);
      final members = _maps(family['members']);
      if (members.length > 6) {
        throw const FormatException('Invalid membership count');
      }
      for (final member in members) {
        if (!_id.hasMatch(member['accountId'] as String)) {
          throw const FormatException('Invalid member ID');
        }
        _role(member['role']);
      }
    }
    if (!mounted) return;
    setState(() {
      _families = families;
      _loaded = true;
      _canCreate = data['canCreate'] == true;
      _entitled = data['testEntitled'] == true;
      if (!families.any(
        (f) => f['familyId'] == _inviteFamily && f['role'] == 'owner',
      )) {
        _inviteToken = null;
        _inviteFamily = null;
      }
      _devices = [];
      _after = '';
      _hasMore = false;
    });
    if (families.isEmpty) return;
    final actor = _account.accountId;
    if (actor == null) return;
    final deviceId = await FamilyDeviceIdentity.load(actor);
    if (!mounted) return;
    await _account.groupCall('device-register', {'deviceId': deviceId});
    if (!mounted) return;
    _deviceId = deviceId;
    await _loadDevices();
  }

  Future<void> _loadDevices() async {
    final data = await _account.groupCall('devices', {'after': _after});
    final devices = _maps(data['devices']);
    for (final d in devices) {
      if (!_id.hasMatch(d['deviceId'] as String)) {
        throw const FormatException('Invalid device ID');
      }
    }
    if (!mounted) return;
    setState(() {
      _devices.addAll(devices);
      _after = data['after'] as String;
      _hasMore = data['hasMore'] == true;
    });
  }

  Future<void> _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.familyGroupCopied)));
    }
  }

  Future<bool> _confirm(String title, String body) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.msgAnnulla),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.msgConferma),
            ),
          ],
        ),
      ) ??
      false;
  Future<void> _invite(String familyId, String role) async {
    final data = await _account.groupCall('invite', {
      'familyId': familyId,
      'role': role,
    });
    final token = data['token'];
    if (token is! String || !_token.hasMatch(token)) {
      throw const FormatException('Invalid invitation');
    }
    if (mounted) {
      setState(() {
        _inviteToken = token;
        _inviteFamily = familyId;
      });
      await _refresh();
    }
  }

  Future<void> _join() async {
    final token = _joinCode.text.trim();
    if (!_token.hasMatch(token)) {
      setState(() => _error = l10n.familyGroupInvalidInvite);
      return;
    }
    await _run(() async {
      await _account.groupCall('join', {'token': token});
      if (!mounted) return;
      _joinCode.clear();
      await _refresh();
    });
  }

  Widget _familyPanel(FamilyJson f) {
    final familyId = f['familyId'] as String, owner = f['role'] == 'owner';
    final members = _maps(f['members']);
    return BauPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${l10n.familyGroupTitle} · ${_short(familyId)}',
            style: BauDesign.title,
          ),
          Text(_role(f['role']), style: BauDesign.body),
          const SizedBox(height: 8),
          BauPrimaryButton(
            label: l10n.familyShareTestTitle,
            onTap: _busy || _deviceId == null
                ? null
                : () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => FamilySharingScreen(
                        account: _account,
                        familyId: familyId,
                        owner: owner,
                      ),
                    ),
                  ),
          ),
          if (owner) ...[
            const SizedBox(height: 8),
            BauPrimaryButton(
              label: l10n.familyArchiveTitle,
              onTap: _busy || _account.accountId == null
                  ? null
                  : () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const FamilyArchivePreviewScreen(),
                      ),
                    ),
            ),
            const SizedBox(height: 8),
            Text('${members.length} / 6', style: BauDesign.title),
            for (final member in members)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  member['accountId'] == _account.accountId
                      ? l10n.familyGroupYou
                      : _short(member['accountId'] as String),
                ),
                subtitle: Text(_role(member['role'])),
                trailing: member['role'] == 'owner'
                    ? null
                    : IconButton(
                        tooltip: l10n.familyGroupRemove,
                        icon: const Icon(Icons.person_remove_outlined),
                        onPressed: _busy
                            ? null
                            : () async {
                                if (await _confirm(
                                      l10n.familyGroupRemove,
                                      l10n.familyGroupRemoveConfirm,
                                    ) &&
                                    mounted) {
                                  await _run(() async {
                                    await _account.groupCall('remove', {
                                      'familyId': familyId,
                                      'target': member['accountId'],
                                    });
                                    await _refresh();
                                  });
                                }
                              },
                      ),
              ),
            if (members.length < 6 && _inviteToken == null) ...[
              const SizedBox(height: 8),
              BauPrimaryButton(
                label: l10n.familyGroupInviteMember,
                onTap: _busy
                    ? null
                    : () => _run(() => _invite(familyId, 'member')),
              ),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => _run(() => _invite(familyId, 'guest')),
                child: Text(l10n.familyGroupInviteGuest),
              ),
            ],
            if (_inviteFamily == familyId && _inviteToken != null) ...[
              const Divider(),
              Text(l10n.familyGroupInviteNotice, style: BauDesign.body),
              TextButton(
                onPressed: _busy ? null : () => _copy(_inviteToken!),
                child: Text(l10n.familyGroupCopyInvite),
              ),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => _run(() async {
                        await _account.groupCall('revoke-invite', {
                          'familyId': familyId,
                          'token': _inviteToken,
                        });
                        if (mounted) {
                          setState(() {
                            _inviteToken = null;
                            _inviteFamily = null;
                          });
                          await _refresh();
                        }
                      }),
                child: Text(l10n.familyGroupRevokeInvite),
              ),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => setState(() {
                        _inviteToken = null;
                        _inviteFamily = null;
                      }),
                child: Text(l10n.familyGroupCloseInvite),
              ),
            ],
            if (_maps(f['pendingInvites']).isNotEmpty) ...[
              const Divider(),
              Text(l10n.familyGroupPendingInvites, style: BauDesign.title),
              for (final invite in _maps(f['pendingInvites']))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(_role(invite['role'])),
                  subtitle: Text(
                    '${_short(invite['inviteId'] as String)} · ${DateTime.fromMillisecondsSinceEpoch(invite['expiresAt'] as int).toLocal().toString().substring(0, 16)}',
                  ),
                  trailing: IconButton(
                    tooltip: l10n.familyGroupRevokeInvite,
                    icon: const Icon(Icons.cancel_outlined),
                    onPressed: _busy
                        ? null
                        : () => _run(() async {
                            await _account.groupCall('revoke-invite-id', {
                              'familyId': familyId,
                              'inviteId': invite['inviteId'],
                            });
                            if (mounted) {
                              setState(() {
                                _inviteToken = null;
                                _inviteFamily = null;
                              });
                              await _refresh();
                            }
                          }),
                  ),
                ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _devicePanel() => BauPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.familyGroupDevices, style: BauDesign.title),
        for (final d in _devices)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              d['deviceId'] == _deviceId
                  ? l10n.familyGroupThisDevice
                  : _short(d['deviceId'] as String),
            ),
            subtitle: Text(
              d['revoked'] == true
                  ? l10n.familyGroupDeviceRevoked
                  : d['active'] == true
                  ? l10n.familyGroupDeviceActive
                  : l10n.familyGroupDeviceInactive,
            ),
            trailing: d['deviceId'] == _deviceId || d['revoked'] == true
                ? null
                : IconButton(
                    icon: const Icon(Icons.phonelink_erase),
                    tooltip: l10n.familyGroupDeviceRemove,
                    onPressed: _busy
                        ? null
                        : () async {
                            if (await _confirm(
                                  l10n.familyGroupDeviceRemove,
                                  l10n.familyGroupDeviceRemoveConfirm,
                                ) &&
                                mounted) {
                              await _run(() async {
                                await _account.groupCall('device-unlink', {
                                  'deviceId': d['deviceId'],
                                });
                                await _refresh();
                              });
                            }
                          },
                  ),
          ),
        if (_hasMore)
          TextButton(
            onPressed: _busy ? null : () => _run(_loadDevices),
            child: Text(l10n.familyGroupMoreDevices),
          ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) => SettingsPageLayout(
    title: l10n.familyGroupTitle,
    children: (width, scale) => [
      BauPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.familyGroupTest, style: BauDesign.body),
            if (_account.accountId != null) ...[
              SelectableText(_account.accountId!, style: BauDesign.body),
              TextButton(
                onPressed: _busy ? null : () => _copy(_account.accountId!),
                child: Text(l10n.familyGroupCopyId),
              ),
            ],
            if (_loaded && !_entitled && _families.isEmpty)
              Text(l10n.familyGroupNoEntitlement, style: BauDesign.body),
            if (_canCreate)
              BauPrimaryButton(
                label: l10n.familyGroupCreate,
                onTap: _busy
                    ? null
                    : () => _run(() async {
                        await _account.groupCall('create');
                        await _refresh();
                      }),
              ),
            TextButton(
              onPressed: _busy || _account.accountId == null
                  ? null
                  : () => _run(_refresh),
              child: Text(l10n.familyGroupRefresh),
            ),
            if (_busy) const Center(child: CircularProgressIndicator()),
            if (_error != null) Text(_error!, style: BauDesign.body),
          ],
        ),
      ),
      if (_account.accountId != null && _loaded) ...[
        const SizedBox(height: 12),
        BauPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _joinCode,
                enabled: !_busy,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(
                  labelText: l10n.familyGroupInviteCode,
                ),
              ),
              const SizedBox(height: 8),
              BauPrimaryButton(
                label: l10n.familyGroupJoin,
                onTap: _busy ? null : _join,
              ),
            ],
          ),
        ),
        for (final f in _families) ...[
          const SizedBox(height: 12),
          _familyPanel(f),
        ],
        if (_deviceId != null && _families.isNotEmpty) ...[
          const SizedBox(height: 12),
          _devicePanel(),
        ],
      ],
    ],
  );
}

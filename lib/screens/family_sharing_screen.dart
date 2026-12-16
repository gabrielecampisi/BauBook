import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../bau_design.dart';
import '../family/family_account.dart';
import '../family/family_api.dart';
import '../family/family_device.dart';
import '../family/family_records.dart';
import '../l10n.dart';
import '../record_id.dart';
import 'settings_layout.dart';

/// F4.4 staging: only server-generated fixed demonstration profiles.
/// No AppStore read/write, clinical data, files or persistent local bindings.
class FamilySharingScreen extends StatefulWidget {
  const FamilySharingScreen({
    super.key,
    required this.account,
    required this.familyId,
    required this.owner,
  });
  final FamilyAccountController account;
  final String familyId;
  final bool owner;
  @override
  State<FamilySharingScreen> createState() => _FamilySharingScreenState();
}

class _DemoProfile {
  const _DemoProfile(this.cursor, this.revision, this.coat, this.delta);
  final int cursor, revision, delta;
  final String coat;
}

class _FamilySharingScreenState extends State<FamilySharingScreen>
    with WidgetsBindingObserver {
  static const _pets = {'dog': 'Muffin TEST', 'cat': 'Micio TEST'};
  static const _coats = ['gold', 'white', 'black'];
  final _profiles = <String, _DemoProfile>{};
  List<FamilyJson> _animals = [], _members = [];
  List<FamilyJson> _audit = [];
  int? _auditBefore;
  bool _auditLoaded = false, _auditMore = false;
  bool _busy = false, _loaded = false;
  String? _error;
  Timer? _timer;
  FamilyAccountController get _account => widget.account;
  FamilyJson get _family => {'familyId': widget.familyId};
  List<FamilyJson> _maps(Object? v) => (v as List).map(familyMap).toList();
  String _cacheKey(FamilyJson a) => '${a['scopeId']}:${a['accessId']}';
  FamilyJson _binding(FamilyJson a) => {
    ..._family,
    'pet': a['pet'],
    'scopeId': a['scopeId'],
    'accessId': a['accessId'],
  };
  bool get _foreground =>
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(
      _run(() async {
        final actor = _account.accountId;
        if (actor == null) {
          throw const FamilyApiException('UNAUTHENTICATED', 401);
        }
        final device = await FamilyDeviceIdentity.load(actor);
        if (!mounted) return;
        await _account.groupCall('device-register', {'deviceId': device});
        if (mounted) await _refresh();
      }),
    );
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted && _foreground) unawaited(_run(_refresh));
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      unawaited(_run(_refresh));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _profiles.clear();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() task) async {
    if (!mounted || _busy || _account.accountId == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await task();
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e is FamilyApiException && e.code.endsWith('_CONFLICT')
              ? l10n.familyShareTestConflict
              : familyAccountDiagnostic(e);
          // Do not display previously authorized records when verification fails.
          _loaded = false;
          _animals = [];
          _members = [];
          _audit = [];
          _auditLoaded = false;
          _auditMore = false;
          _auditBefore = null;
          // Keep the last applied cursor on ordinary network errors/conflicts;
          // a fresh manifest must reauthorize it before it can be displayed.
          if (e is! FamilyApiException ||
              [
                'UNAUTHENTICATED',
                'FORBIDDEN',
                'RESET_REQUIRED',
              ].contains(e.code)) {
            _profiles.clear();
          }
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _refresh() async {
    final result = await _account.groupCall('share-list', _family);
    final animals = _maps(result['animals']),
        members = _maps(result['members']);
    if (!mounted) return;
    final keys = animals.map(_cacheKey).toSet();
    _profiles.removeWhere((k, v) => !keys.contains(k));
    for (final a in animals) {
      if (!_pets.containsKey(a['pet']) ||
          a['head'] is! int ||
          a['scopeId'] is! int ||
          a['accessId'] is! int ||
          !['read', 'write'].contains(a['permission'])) {
        throw const FormatException('Invalid demo scope');
      }
      if (a['published'] != true) continue;
      final k = _cacheKey(a);
      var old = _profiles[k];
      var delta = 0;
      if (old != null && old.cursor == (a['head'] as int)) {
        _profiles[k] = _DemoProfile(old.cursor, old.revision, old.coat, 0);
        continue;
      }
      // Initial snapshot only when no cache for this scope/access epoch exists;
      // then request deltas strictly after the last successfully applied cursor.
      for (var page = 0; page < 12; page++) {
        if (!mounted) return;
        final data = await _account.groupCall('share-read', {
          ..._binding(a),
          'after': old?.cursor,
        });
        final cursor = data['cursor'] as int, changes = data['changes'] as int;
        final coat = data['coat'] as String? ?? old?.coat;
        final revision = data['recordRevision'] as int? ?? old?.revision;
        if (coat == null ||
            revision == null ||
            !_coats.contains(coat) ||
            cursor < revision ||
            cursor < (old?.cursor ?? 0) ||
            changes < 0) {
          throw const FormatException('Invalid demo delta');
        }
        delta += changes;
        old = _DemoProfile(cursor, revision, coat, delta);
        _profiles[k] = old;
        if (data['hasMore'] != true) break;
      }
    }
    if (mounted) {
      setState(() {
        _animals = animals;
        _members = members;
        _loaded = true;
      });
    }
  }

  String _permission(String value) => switch (value) {
    'read' => l10n.familyShareTestRead,
    'write' => l10n.familyShareTestWrite,
    _ => l10n.familyShareTestNone,
  };

  Future<void> _loadAudit({bool more = false}) => _run(() async {
    final result = await _account.groupCall('share-audit', {
      ..._family,
      'before': more ? _auditBefore : null,
    });
    final entries = _maps(result['entries']);
    if (mounted) {
      setState(() {
        _audit = [...(more ? _audit : <FamilyJson>[]), ...entries];
        _auditBefore = result['before'] as int;
        _auditMore = result['hasMore'] == true;
        _auditLoaded = true;
      });
    }
  });
  String _coat(String value) => switch (value) {
    'gold' => l10n.familyShareTestGold,
    'white' => l10n.familyShareTestWhite,
    _ => l10n.familyShareTestBlack,
  };
  String _short(String id) => id.length > 8 ? id.substring(0, 8) : id;
  Future<void> _action(String action, FamilyJson data) => _run(() async {
    await _account.groupCall(action, {..._family, ...data});
    if (mounted) await _refresh();
  });
  Future<void> _stop(String pet) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.familyShareTestStop),
        content: Text(l10n.familyShareTestStopConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.msgAnnulla),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.msgConferma),
          ),
        ],
      ),
    );
    if (confirm == true && mounted) await _action('share-remove', {'pet': pet});
  }

  Future<void> _applyDefaults(String pet) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.familyShareApplyDefaults),
        content: Text(l10n.familyShareApplyDefaultsConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.msgAnnulla),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.msgConferma),
          ),
        ],
      ),
    );
    if (confirm == true && mounted) {
      await _action('share-defaults', {'pet': pet});
    }
  }

  Widget _card(FamilyJson a) {
    final pet = a['pet'] as String,
        profile = _profiles[_cacheKey(a)],
        grants = _maps(a['grants']);
    return BauPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(_pets[pet]!, style: BauDesign.title),
          Text(_permission(a['permission'] as String), style: BauDesign.body),
          if (profile != null) ...[
            const SizedBox(height: 8),
            Text(l10n.familyShareTestCoat, style: BauDesign.body),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final coat in _coats)
                  ChoiceChip(
                    label: Text(_coat(coat)),
                    selected: profile.coat == coat,
                    onSelected:
                        _busy ||
                            a['permission'] != 'write' ||
                            profile.coat == coat
                        ? null
                        : (_) => _action('share-edit', {
                            ..._binding(a),
                            'cursor': profile.cursor,
                            'baseRevision': profile.revision,
                            'mutationId': newRecordId(),
                            'coat': coat,
                          }),
                  ),
              ],
            ),
            Text(
              '${l10n.familyShareTestRevision}: ${profile.cursor}',
              style: BauDesign.body,
            ),
            Text(
              '${l10n.familyShareTestDelta}: ${profile.delta}',
              style: BauDesign.body,
            ),
          ],
          if (widget.owner) ...[
            const Divider(),
            if (a['published'] != true)
              BauPrimaryButton(
                label: l10n.familyShareTestAdd,
                onTap: _busy
                    ? null
                    : () => _action('share-create', {'pet': pet}),
              ),
            if (a['published'] == true)
              for (final m in _members.where((m) => m['role'] != 'owner'))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(_short(m['accountId'] as String)),
                  subtitle: Text(
                    m['role'] == 'guest'
                        ? l10n.familyGroupGuest
                        : l10n.familyGroupMember,
                  ),
                  trailing: PopupMenuButton<String>(
                    enabled: !_busy,
                    onSelected: (permission) => _action('share-grant', {
                      'pet': pet,
                      'target': m['accountId'],
                      'permission': permission,
                    }),
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: 'none',
                        child: Text(l10n.familyShareTestNone),
                      ),
                      PopupMenuItem(
                        value: 'read',
                        child: Text(l10n.familyShareTestRead),
                      ),
                      if (m['role'] != 'guest')
                        PopupMenuItem(
                          value: 'write',
                          child: Text(l10n.familyShareTestWrite),
                        ),
                    ],
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        _permission(
                          grants
                                      .where(
                                        (g) => g['target'] == m['accountId'],
                                      )
                                      .firstOrNull?['permission']
                                  as String? ??
                              'none',
                        ),
                      ),
                    ),
                  ),
                ),
            if (a['published'] == true &&
                _members.any((m) => m['role'] != 'owner'))
              TextButton(
                onPressed: _busy ? null : () => _applyDefaults(pet),
                child: Text(l10n.familyShareApplyDefaults),
              ),
            TextButton(
              onPressed: _busy ? null : () => _stop(pet),
              child: Text(l10n.familyShareTestStop),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => SettingsPageLayout(
    title: l10n.familyShareTestTitle,
    children: (width, scale) => [
      BauPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.familyShareTestNotice, style: BauDesign.body),
            if (widget.owner) ...[
              const SizedBox(height: 8),
              Text(l10n.familyShareDefaultNotice, style: BauDesign.body),
            ],
            const SizedBox(height: 8),
            Text(l10n.familyShareTestLive, style: BauDesign.body),
            TextButton(
              onPressed: _busy ? null : () => _run(_refresh),
              child: Text(l10n.familyGroupRefresh),
            ),
            if (_busy) const Center(child: CircularProgressIndicator()),
            if (_error != null) Text(_error!, style: BauDesign.body),
          ],
        ),
      ),
      if (_loaded) ...[
        if (widget.owner)
          for (final pet in _pets.keys.where(
            (p) => !_animals.any((a) => a['pet'] == p),
          )) ...[
            const SizedBox(height: 12),
            BauPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(_pets[pet]!, style: BauDesign.title),
                  BauPrimaryButton(
                    label: l10n.familyShareTestAdd,
                    onTap: _busy
                        ? null
                        : () => _action('share-create', {'pet': pet}),
                  ),
                ],
              ),
            ),
          ],
        if (!widget.owner && _animals.isEmpty) ...[
          const SizedBox(height: 12),
          BauPanel(
            child: Text(l10n.familyShareTestEmpty, style: BauDesign.body),
          ),
        ],
        for (final a in _animals) ...[const SizedBox(height: 12), _card(a)],
        if (widget.owner) ...[
          const SizedBox(height: 12),
          BauPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.familyShareTestAudit, style: BauDesign.title),
                TextButton(
                  onPressed: _busy ? null : () => _loadAudit(),
                  child: Text(l10n.familyGroupRefresh),
                ),
                if (_auditLoaded) ...[
                  for (final entry in _audit)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        '${_pets[entry['pet']]} · ${entry['action'] == 'create' ? l10n.familyShareTestCreated : l10n.familyShareTestChanged}',
                      ),
                      subtitle: Text(
                        '${entry['actorId'] == _account.accountId ? l10n.familyGroupYou : _short(entry['actorId'] as String)} · ${DateTime.fromMillisecondsSinceEpoch(entry['committedAt'] as int).toLocal().toString().substring(0, 16)}',
                      ),
                    ),
                  if (_auditMore)
                    TextButton(
                      onPressed: _busy ? null : () => _loadAudit(more: true),
                      child: Text(l10n.familyShareTestOlder),
                    ),
                ],
              ],
            ),
          ),
        ],
      ],
    ],
  );
}

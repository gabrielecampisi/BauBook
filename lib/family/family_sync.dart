import 'dart:async';

import '../record_id.dart';
import 'family_api.dart';
import 'family_journal.dart';
import 'family_records.dart';
import 'family_publication.dart';

/// No production endpoint, token, subscription claim or automatic enrollment.
const bool familyClientEnabled = bool.fromEnvironment(
  'BAUBOOK_FAMILY_EXPERIMENTAL',
  defaultValue: false,
);

abstract interface class FamilyArchive {
  Future<FamilyJson?> readAnimal(String id);

  /// Compare full persisted and live values, publish one animal atomically (or
  /// refuse). Must not silently replace an unrelated or concurrently edited pet.
  Future<bool> compareAndApply(
    String id,
    FamilyJson? before,
    FamilyJson? after,
  );
}

class FamilyBinding {
  const FamilyBinding({
    required this.familyId,
    required this.accountId,
    required this.animalId,
    required this.scopeId,
    required this.accessId,
    required this.localId,
    required this.received,
  });
  final String familyId, accountId, animalId, localId;
  final int scopeId, accessId;
  final bool received;
  FamilyJson get wire => {
    'familyId': familyId,
    'scopeId': scopeId,
    'accessId': accessId,
  };
  FamilyJson get identity => {
    ...wire,
    'accountId': accountId,
    'animalId': animalId,
    'localId': localId,
    'received': received,
  };
}

enum FamilySyncStatus {
  idle,
  syncing,
  upToDate,
  queued,
  offline,
  review,
  resetRequired,
  revoked,
  disabled,
}

/// Explicitly bound published scope. Every network cycle is serialized. The
/// archive remains authoritative for local edits; the journal is authoritative
/// for outbox, remote cache, acknowledgement and write-ahead recovery.
class FamilySyncController {
  FamilySyncController({
    required this.binding,
    required this.api,
    required this.journal,
    required this.archive,
    this.installationId,
    this.interval = const Duration(seconds: 60),
    this.debounce = const Duration(seconds: 2),
    this.now = DateTime.now,
  });
  final FamilyBinding binding;
  final FamilyApi api;
  final FamilyJournal journal;
  final FamilyArchive archive;
  final String? installationId;
  bool _manualOperation = false;
  DateTime? _lastDeviceHeartbeat;
  final Duration interval, debounce;
  final DateTime Function() now;
  DateTime? _notBefore, _attachmentNotBefore;
  FamilyJson? _state;
  Future<void>? _running;
  Timer? _timer;
  bool _foreground = false, _closed = false, _paused = false, _rerun = false;
  int _failures = 0;
  FamilySyncStatus status = FamilySyncStatus.idle;
  String? issue;
  DateTime? lastSync;
  bool get hasPending =>
      _state?['outbox'] != null ||
      _state?['pending'] != null ||
      _state?['publication'] != null;
  FamilyJson? get pendingMutation => _state?['outbox'] == null
      ? null
      : familyCopy(familyMap(familyMap(_state!['outbox'])['request']));

  /// Optional native attachment pass, called after a successful data cycle.
  /// Its errors must never turn a successful clinical synchronization into a
  /// failure. UI composition must explicitly attach this callback.
  Future<void> Function()? attachmentSync;
  Future<void> Function()? attachmentClose;
  String? attachmentIssue;
  Future<void> _syncAttachments() async {
    if (_closed || _paused || attachmentSync == null) return;
    if (_attachmentNotBefore?.isAfter(now()) == true) return;
    try {
      await attachmentSync!();
      attachmentIssue = null;
      _attachmentNotBefore = null;
    } on FamilyApiException catch (e) {
      attachmentIssue = e.code;
      if (e.retryLimited) {
        _attachmentNotBefore = now().add(
          e.retryAfter ?? const Duration(minutes: 5),
        );
        if (e.code == 'FREE_TIER_LIMIT') _notBefore = _attachmentNotBefore;
      }
    } catch (_) {
      attachmentIssue = 'family_attachment_retry_or_review';
    }
  }

  /// Only a synchronized, currently authorized binding may supply descriptors.
  FamilyJson? attachmentView() {
    if (_closed ||
        _paused ||
        status != FamilySyncStatus.upToDate ||
        _state?['initialized'] != true ||
        _state?['pending'] != null) {
      return null;
    }
    return familyCopy({
      'cursor': _state!['cursor'],
      'versions': _state!['versions'],
      'deviceId': _state!['deviceId'],
      'permission': _state!['permission'],
    });
  }

  Future<void> _save(FamilyJson next) async {
    await journal.replace(next);
    _state = next;
  }

  Future<void> _load() async {
    if (_state != null) return;
    final saved = await journal.read();
    if (saved != null) {
      if (saved['schema'] != 1 ||
          !familyEqual(saved['binding'], binding.identity)) {
        throw StateError('family_binding_mismatch');
      }
      if (installationId != null && saved['deviceId'] != installationId) {
        throw StateError('family_device_id_mismatch');
      }
      _state = saved;
      return;
    }
    if (installationId != null &&
        !RegExp(r'^[a-f0-9]{32}$').hasMatch(installationId!)) {
      throw StateError('family_invalid_device_id');
    }
    await _save({
      'schema': 1,
      'binding': binding.identity,
      'deviceId': installationId ?? newRecordId(),
      'initialized': false,
      'cursor': 0,
      'versions': <String, dynamic>{},
      'baseline': <String, dynamic>{},
      'outbox': null,
      'pending': null,
    });
  }

  void setForeground(bool value) {
    if (_closed) return;
    _foreground = value;
    _timer?.cancel();
    if (value && !_paused) unawaited(syncNow());
  }

  void localSaved() {
    if (_closed || _paused || !_foreground) return;
    if (_running != null) {
      _rerun = true;
      return;
    }
    _timer?.cancel();
    _timer = Timer(debounce, () => unawaited(syncNow()));
  }

  void pause() {
    _paused = true;
    _timer?.cancel();
    status = FamilySyncStatus.disabled;
  }

  Future<void> close() async {
    _closed = true;
    _foreground = false;
    _timer?.cancel();
    await _running;
    attachmentSync = null;
    try {
      await attachmentClose?.call();
    } finally {
      attachmentClose = null;
      await journal.close();
    }
  }

  Future<void> syncNow() {
    if (_closed || _paused || _manualOperation) return Future.value();
    if (_running != null) return _running!;
    _timer?.cancel();
    final wait = _notBefore?.difference(now());
    if (wait != null && wait > Duration.zero) {
      if (_foreground) _timer = Timer(wait, () => unawaited(syncNow()));
      return Future.value();
    }
    _notBefore = null;
    final task = _cycle();
    _running = task;
    return task.whenComplete(() {
      _running = null;
      if (_foreground && !_closed && !_paused) {
        var delay = _rerun
            ? debounce
            : Duration(
                milliseconds:
                    interval.inMilliseconds * (1 << _failures.clamp(0, 5)),
              );
        final budgetWait = _notBefore?.difference(now());
        if (budgetWait != null && budgetWait > delay) delay = budgetWait;
        _rerun = false;
        _timer = Timer(delay, () => unawaited(syncNow()));
      }
    });
  }

  void _checkActive() {
    if (_closed || _paused) throw StateError('family_paused');
  }

  Future<FamilyJson?> _scope() async {
    if (installationId != null) {
      final now = DateTime.now();
      final last = _lastDeviceHeartbeat;
      if (last == null || now.difference(last) >= const Duration(minutes: 15)) {
        _checkActive();
        final result = await api.call(
          last == null ? 'devices/register' : 'devices/heartbeat',
          {'deviceId': installationId},
        );
        if (result['deviceId'] != installationId) {
          throw const FormatException('Invalid Family device registration');
        }
        _lastDeviceHeartbeat = now;
      }
    }
    String after = '';
    int? policy;
    for (var page = 0; page < 100; page++) {
      _checkActive();
      final r = await api.call('manifest', {
        'familyId': binding.familyId,
        if (after.isNotEmpty) 'afterAnimal': after,
        'policyRevision': ?policy,
      });
      final revision = r['policyRevision'] as int;
      if (policy != null && policy != revision) {
        throw const FamilyApiException('RESET_REQUIRED', 409);
      }
      policy = revision;
      for (final raw in r['animals'] as List) {
        final a = familyMap(raw);
        if (a['animal'] == binding.animalId) {
          if (a['scopeId'] != binding.scopeId ||
              a['accessId'] != binding.accessId) {
            throw const FamilyApiException('RESET_REQUIRED', 409);
          }
          return a;
        }
      }
      if (r['hasMore'] != true) return null;
      final next = r['afterAnimal'] as String;
      if (next == after) {
        throw const FormatException('Invalid Family manifest cursor');
      }
      after = next;
    }
    throw const FormatException('Excessive Family manifest pages');
  }

  Future<FamilyJson> _snapshot() async {
    final records = <String, dynamic>{};
    int? watermark;
    Object? after;
    for (var page = 0; page < 10000; page++) {
      _checkActive();
      final r = await api.call('snapshot', {
        ...binding.wire,
        'watermark': ?watermark,
        'after': ?after,
      });
      final w = r['watermark'] as int;
      if (w < 0 ||
          watermark != null && w != watermark ||
          r['scopeId'] != binding.scopeId ||
          r['accessId'] != binding.accessId) {
        throw const FormatException('Invalid Family snapshot');
      }
      watermark = w;
      for (final r0 in r['records'] as List) {
        final v = familyMap(r0);
        await familyValidateVersion(v);
        final k = '${v['kind']}:${v['recordKey']}';
        if (v['deleted'] == true ||
            v['revision'] > w ||
            records.containsKey(k)) {
          throw const FormatException('Invalid snapshot record');
        }
        records[k] = v;
      }
      if (r['hasMore'] != true) {
        return {'versions': records, 'cursor': watermark};
      }
      if (familyEqual(after, r['after']) || r['after'] == null) {
        throw const FormatException('Invalid Family snapshot cursor');
      }
      after = r['after'];
    }
    throw const FormatException('Excessive Family snapshot pages');
  }

  Future<FamilyJson> _pull() async {
    final cache = familyCopy(familyMap(_state!['versions']));
    var cursor = _state!['cursor'] as int;
    for (var page = 0; page < 10000; page++) {
      _checkActive();
      final r = await api.call('pull', {...binding.wire, 'after': cursor});
      for (final raw in r['groups'] as List) {
        final group = familyMap(raw);
        if (group['revision'] != cursor + 1) {
          throw const FormatException('Invalid Family delta revision');
        }
        cursor++;
        final seen = <String>{};
        for (final raw in group['records'] as List) {
          final v = familyMap(raw);
          await familyValidateVersion(v);
          final k = '${v['kind']}:${v['recordKey']}';
          if (v['revision'] != cursor || !seen.add(k)) {
            throw const FormatException('Invalid Family delta group');
          }
          cache[k] = v;
        }
        if (seen.isEmpty) {
          throw const FormatException('Empty Family delta group');
        }
      }
      if (r['cursor'] != cursor) {
        throw const FormatException('Invalid Family delta cursor');
      }
      if (r['hasMore'] != true) return {'versions': cache, 'cursor': cursor};
      if ((r['groups'] as List).isEmpty) {
        throw const FormatException('Stalled Family delta');
      }
    }
    throw const FormatException('Excessive Family delta pages');
  }

  /// Write ahead before making visible any remote data/cursor. Recovery can
  /// distinguish a completed local write from one not made, or refuse a third
  /// state (a later user edit). Only then clear the outbox/advance cursor.
  Future<void> _stage(
    FamilyJson? before,
    FamilyJson? after,
    FamilyJson next,
  ) async {
    _checkActive();
    await _save({
      ..._state!,
      'pending': {'before': before, 'after': after, 'next': next},
    });
    await _recover();
  }

  Future<void> _recover() async {
    final raw = _state!['pending'];
    if (raw == null) return;
    _checkActive();
    final pending = familyMap(raw);
    final before = pending['before'] == null
            ? null
            : familyMap(pending['before']),
        after = pending['after'] == null ? null : familyMap(pending['after']);
    final current = await archive.readAnimal(binding.localId);
    if (!familyEqual(current, after)) {
      if (!familyEqual(current, before) ||
          !await archive.compareAndApply(binding.localId, before, after)) {
        throw StateError('family_concurrent_local_review');
      }
    } else if (!await archive.compareAndApply(
      binding.localId,
      current,
      current,
    )) {
      throw StateError('family_concurrent_local_review');
    }
    await _save(familyMap(pending['next']));
  }

  Future<void> _initialize() async {
    final local = await archive.readAnimal(binding.localId);
    final s = await _snapshot();
    final materialized = familyMaterialize(
      binding.localId,
      local,
      familyMap(s['versions']),
    );
    if (binding.received) {
      if (local != null) throw StateError('family_local_id_collision');
    } else {
      if (local == null ||
          !familyEqual(
            await familyProject(local),
            await familyProject(materialized),
          )) {
        throw StateError('family_initial_merge_review');
      }
    }
    final baseline = await familyProject(materialized);
    final next = {
      ..._state!,
      'initialized': true,
      'cursor': s['cursor'],
      'versions': s['versions'],
      'baseline': baseline,
      'pending': null,
      'outbox': null,
    };
    await _stage(local, materialized, next);
  }

  /// An explicit user action is required to start a new draft. Recovery of
  /// that exact approved projection is automatic; other existing drafts are
  /// never overwritten. Call before attaching foreground timers.
  Future<void> startInitialPublication() async {
    if (_manualOperation) throw StateError('family_operation_busy');
    _manualOperation = true;
    try {
      await _prepareInitialPublication();
    } finally {
      _manualOperation = false;
    }
    await syncNow();
  }

  Future<void> _prepareInitialPublication() async {
    if (_closed ||
        _running != null ||
        binding.received ||
        binding.accessId != 0 ||
        _foreground ||
        _paused) {
      throw StateError('family_publication_not_available');
    }
    await _load();
    if (_state!['initialized'] == true ||
        hasPending ||
        _state!['revoked'] == true) {
      throw StateError('family_publication_not_available');
    }
    final scope = await _scope();
    if (scope == null ||
        scope['published'] != false ||
        scope['permission'] != 'write') {
      throw StateError('family_publication_not_available');
    }
    final remote = await _snapshot();
    if (remote['cursor'] != 0 || (remote['versions'] as Map).isNotEmpty) {
      throw StateError('family_existing_draft_review');
    }
    final local = await archive.readAnimal(binding.localId);
    if (local == null) throw StateError('family_local_missing_review');
    final plan = await prepareFamilyPublication(local);
    _checkActive();
    await _save({
      ..._state!,
      'publication': {
        'target': plan.target,
        'batches': plan.batches,
        'index': 0,
        'head': 0,
        'request': null,
      },
    });
  }

  Future<void> _resumePublication(FamilyJson scope) async {
    if (binding.received ||
        binding.accessId != 0 ||
        scope['permission'] != 'write') {
      throw StateError('family_publication_not_available');
    }
    var plan = familyMap(_state!['publication']);
    final local = await archive.readAnimal(binding.localId);
    if (local == null ||
        !familyEqual(await familyProject(local), plan['target'])) {
      throw StateError('family_publication_local_changed');
    }
    final batches = plan['batches'] as List;
    if (scope['published'] != true) {
      while ((plan['index'] as int) < batches.length) {
        _checkActive();
        final index = plan['index'] as int;
        final request = plan['request'] == null
            ? {
                ...binding.wire,
                'cursor': plan['head'],
                'deviceId': _state!['deviceId'],
                'mutationId': newRecordId(),
                'changes': batches[index],
              }
            : familyMap(plan['request']);
        if (plan['request'] == null) {
          plan = {...plan, 'request': request};
          await _save({..._state!, 'publication': plan});
        }
        final ack = await api.call('push', request);
        if (ack['revision'] != (plan['head'] as int) + 1) {
          throw StateError('family_publication_concurrent_draft');
        }
        plan = {
          ...plan,
          'index': index + 1,
          'head': ack['revision'],
          'request': null,
        };
        await _save({..._state!, 'publication': plan});
      }
    }
    // Compare the exact server records, not just their number. The publish
    // CAS prevents any later concurrent write from exposing a partial draft.
    final snap = await _snapshot();
    final versions = familyMap(snap['versions']);
    final projection = <String, dynamic>{
      for (final e in versions.entries)
        e.key: {
          'kind': familyMap(e.value)['kind'],
          ...familyMap(familyMap(e.value)['value']),
        },
    };
    if (plan['index'] != batches.length ||
        snap['cursor'] != plan['head'] ||
        !familyEqual(projection, plan['target'])) {
      throw StateError('family_publication_concurrent_draft');
    }
    final current = await archive.readAnimal(binding.localId);
    if (current == null ||
        !familyEqual(await familyProject(current), plan['target'])) {
      throw StateError('family_publication_local_changed');
    }
    _checkActive();
    if (scope['published'] != true) {
      final ack = await api.call('publish', {
        ...binding.wire,
        'expectedHead': plan['head'],
        'expectedCount': versions.length,
      });
      if (ack['published'] != true || ack['revision'] != plan['head']) {
        throw const FormatException('Invalid Family publication');
      }
    }
    // A lost publication response is recovered via manifest + exact snapshot.
    await _stage(current, current, {
      ..._state!,
      'initialized': true,
      'cursor': snap['cursor'],
      'versions': versions,
      'baseline': plan['target'],
      'permission': 'write',
      'publication': null,
      'pending': null,
      'outbox': null,
    });
  }

  Future<void> _revoked() async {
    final s = _state!;
    final local = await archive.readAnimal(binding.localId);
    // Never delete original pets. A received clean copy may be removed, but
    // pending edits, interrupted applies or local-only attachment/contact data
    // require explicit review and quarantine; do not expose as current Family.
    if (binding.received &&
        s['initialized'] == true &&
        local != null &&
        s['outbox'] == null &&
        s['pending'] == null &&
        familyEqual(await familyProject(local), s['baseline'])) {
      final clean = familyMaterialize(
        binding.localId,
        null,
        familyMap(s['versions']),
      );
      if (familyEqual(clean, local)) {
        await _stage(local, null, {
          ...s,
          'initialized': false,
          'versions': <String, dynamic>{},
          'baseline': <String, dynamic>{},
          'cursor': 0,
          'outbox': null,
          'pending': null,
          'revoked': true,
        });
      } else {
        throw StateError('family_revoked_local_review');
      }
    } else if (!binding.received &&
        s['outbox'] == null &&
        s['pending'] == null &&
        s['publication'] == null) {
      await _save({
        ...s,
        'initialized': false,
        'versions': <String, dynamic>{},
        'baseline': <String, dynamic>{},
        'cursor': 0,
        'revoked': true,
      });
    } else if (local != null ||
        s['outbox'] != null ||
        s['pending'] != null ||
        s['publication'] != null) {
      throw StateError('family_revoked_local_review');
    }
    status = FamilySyncStatus.revoked;
    issue = 'FORBIDDEN';
    _paused = true;
  }

  Future<void> _queueLocalIfDirty() async {
    final local = await archive.readAnimal(binding.localId);
    if (local == null) throw StateError('family_local_missing_review');
    final projected = await familyProject(local);
    final baseline = familyMap(_state!['baseline']);
    if (_state!['outbox'] == null && !familyEqual(projected, baseline)) {
      if (_state!['permission'] != 'write') {
        throw StateError('family_read_only_review');
      }
      final changes = familyChanges(
        baseline,
        projected,
        familyMap(_state!['versions']),
      );
      if (changes.isNotEmpty) {
        final request = {
          ...binding.wire,
          'cursor': _state!['cursor'],
          'deviceId': _state!['deviceId'],
          'mutationId': newRecordId(),
          'changes': changes,
        };
        await _save({
          ..._state!,
          'outbox': {'request': request, 'target': projected, 'acked': false},
        });
      } else {
        throw StateError('family_local_review');
      }
    }
  }

  Future<void> _cycle() async {
    status = FamilySyncStatus.syncing;
    issue = null;
    try {
      await _load();
      _checkActive();
      if (_state!['initialized'] == true &&
          _state!['revoked'] != true &&
          _state!['permission'] == 'write' &&
          _state!['pending'] == null &&
          _state!['outbox'] == null) {
        await _queueLocalIfDirty();
      }
      final scope = await _scope();
      if (scope == null) {
        await _revoked();
        return;
      }
      if (_state!['revoked'] == true) {
        throw const FamilyApiException('RESET_REQUIRED', 409);
      }
      await _recover();
      if (_state!['publication'] != null) {
        await _resumePublication(scope);
      } else if (scope['published'] != true) {
        throw StateError('family_draft_requires_publish');
      }
      if (_state!['initialized'] != true) await _initialize();
      if (_state!['permission'] != scope['permission']) {
        await _save({..._state!, 'permission': scope['permission']});
      }
      await _queueLocalIfDirty();
      final outbox = _state!['outbox'] == null
          ? null
          : familyMap(_state!['outbox']);
      if (outbox != null && outbox['acked'] != true) {
        if (scope['permission'] != 'write') {
          throw StateError('family_read_only_review');
        }
        _checkActive();
        late final FamilyJson ack;
        try {
          ack = await api.call('push', familyMap(outbox['request']));
        } on FamilyApiException catch (e) {
          if ([
                'REVISION_CONFLICT',
                'RECORD_CONFLICT',
                'DEPENDENCY_CONFLICT',
                'REFERENCE_CONFLICT',
              ].contains(e.code) &&
              e.status == 409) {
            await _save({..._state!, 'confirmedConflict': true});
          }
          rethrow;
        }
        if (ack['revision'] is! int) {
          throw const FormatException('Invalid Family acknowledgement');
        }
        await _save({
          ..._state!,
          'outbox': {...outbox, 'acked': true, 'ackRevision': ack['revision']},
        });
      }
      final queued = _state!['outbox'] == null
          ? null
          : familyMap(_state!['outbox']);
      final expected = queued?['target'] ?? _state!['baseline'];
      final pulled = await _pull();
      if (queued != null &&
          (pulled['cursor'] as int) < (queued['ackRevision'] as int)) {
        throw const FormatException('Family acknowledgement not in delta');
      }
      final before = await archive.readAnimal(binding.localId);
      if (before == null ||
          !familyEqual(await familyProject(before), expected)) {
        throw StateError('family_concurrent_local_review');
      }
      if (queued == null && pulled['cursor'] == _state!['cursor']) {
        status = FamilySyncStatus.upToDate;
        lastSync = DateTime.now();
        _failures = 0;
        await _syncAttachments();
        return;
      }
      final after = familyMaterialize(
        binding.localId,
        before,
        familyMap(pulled['versions']),
      );
      final next = {
        ..._state!,
        'versions': pulled['versions'],
        'cursor': pulled['cursor'],
        'baseline': await familyProject(after),
        'outbox': null,
        'pending': null,
        'confirmedConflict': false,
      };
      await _stage(before, after, next);
      status = FamilySyncStatus.upToDate;
      lastSync = DateTime.now();
      _failures = 0;
      await _syncAttachments();
    } on FamilyApiException catch (e) {
      issue = e.code;
      if (e.retryLimited) {
        _notBefore = now().add(e.retryAfter ?? const Duration(minutes: 5));
      }

      status = e.code == 'RESET_REQUIRED'
          ? FamilySyncStatus.resetRequired
          : (e.status == 401 || e.status == 403)
          ? FamilySyncStatus.revoked
          : e.status == 409
          ? FamilySyncStatus.review
          : FamilySyncStatus.offline;
      _failures = (_failures + 1).clamp(0, 5);
      if ([
        FamilySyncStatus.resetRequired,
        FamilySyncStatus.revoked,
        FamilySyncStatus.review,
      ].contains(status)) {
        _paused = true;
      }
    } on FormatException {
      issue = 'family_invalid_data';
      status = FamilySyncStatus.review;
      _paused = true;
    } on StateError catch (e) {
      issue = e.message.toString().startsWith('family_')
          ? e.message.toString()
          : 'family_local_review';
      status = FamilySyncStatus.review;
      _paused = true;
    } catch (_) {
      issue = 'family_io_retry';
      status = FamilySyncStatus.offline;
      _failures = (_failures + 1).clamp(0, 5);
    }
  }

  /// Explicitly discard the rejected local delta, only if the local record
  /// has not changed further. A lost response is never treated as rejection.
  Future<void> acceptServerConflict() async {
    if (_manualOperation) throw StateError('family_operation_busy');
    _manualOperation = true;
    try {
      await _acceptServerConflict();
    } finally {
      _manualOperation = false;
    }
    if (_foreground && !_paused && !_closed) {
      _timer?.cancel();
      _timer = Timer(interval, () => unawaited(syncNow()));
    }
  }

  Future<void> _acceptServerConflict() async {
    if (_closed || _running != null || status != FamilySyncStatus.review) {
      throw StateError('family_conflict_not_available');
    }
    await _load();
    if (_state!['confirmedConflict'] != true || _state!['pending'] != null) {
      throw StateError('family_conflict_not_confirmed');
    }
    final outbox = familyMap(_state!['outbox']);
    final before = await archive.readAnimal(binding.localId);
    if (before == null ||
        !familyEqual(await familyProject(before), outbox['target'])) {
      throw StateError('family_concurrent_local_review');
    }
    _paused = false;
    try {
      final scope = await _scope();
      if (scope == null ||
          scope['published'] != true ||
          scope['permission'] != 'write') {
        throw StateError('family_conflict_not_available');
      }
      final snap = await _snapshot();
      final after = familyMaterialize(
        binding.localId,
        before,
        familyMap(snap['versions']),
      );
      await _stage(before, after, {
        ..._state!,
        'versions': snap['versions'],
        'cursor': snap['cursor'],
        'baseline': await familyProject(after),
        'outbox': null,
        'pending': null,
        'confirmedConflict': false,
      });
      status = FamilySyncStatus.upToDate;
      issue = null;
    } catch (_) {
      _paused = true;
      rethrow;
    }
  }

  /// Explicitly accept the server's narrow three-way proposal for cosmetic
  /// profile fields. Never automatically merge clinical fields or group edits.
  Future<void> acceptSafeCosmeticMerge() async {
    if (_closed ||
        _running != null ||
        _manualOperation ||
        status != FamilySyncStatus.review) {
      throw StateError('family_conflict_not_available');
    }
    _manualOperation = true;
    try {
      await _load();
      if (_state!['confirmedConflict'] != true || _state!['pending'] != null) {
        throw StateError('family_conflict_not_confirmed');
      }
      final outbox = familyMap(_state!['outbox']);
      final request = familyMap(outbox['request']);
      final changes = request['changes'] as List;
      if (changes.length != 1 ||
          familyMap(changes.single)['kind'] != 'profile') {
        throw StateError('family_manual_review_required');
      }
      final before = await archive.readAnimal(binding.localId);
      if (before == null ||
          !familyEqual(await familyProject(before), outbox['target'])) {
        throw StateError('family_concurrent_local_review');
      }
      _paused = false;
      final scope = await _scope();
      if (scope == null ||
          scope['published'] != true ||
          scope['permission'] != 'write') {
        throw StateError('family_conflict_not_available');
      }
      final preview = await api.call('preview', request);
      final records = preview['records'] as List;
      if (records.length != 1 ||
          preview['requiresReview'] != false ||
          preview['accessId'] != binding.accessId ||
          preview['head'] is! int) {
        throw StateError('family_manual_review_required');
      }
      final record = familyMap(records.single);
      if (record['status'] != 'safe_merge' || record['kind'] != 'profile') {
        throw StateError('family_manual_review_required');
      }
      final suggestion = familyMap(record['suggestion']);
      final version = familyMap(record['current']);
      await familyValidateVersion(version);
      final server = familyMap(familyMap(version['value'])['data']);
      final data = familyMap(suggestion['data']);
      final fields = {
        ...server.keys,
        ...data.keys,
      }.where((k) => !familyEqual(server[k], data[k]));
      if (suggestion['kind'] != 'profile' ||
          suggestion['recordId'] != 'profile' ||
          suggestion['deleted'] != false ||
          suggestion['baseRevision'] != version['revision'] ||
          !fields.every((k) => ['name', 'breed', 'coat'].contains(k))) {
        throw StateError('family_manual_review_required');
      }
      // No local write yet. The newly rebased request has a new mutation ID;
      // the original cursor is retained for pulling all intervening changes.
      await _save({
        ..._state!,
        'confirmedConflict': false,
        'outbox': {
          ...outbox,
          'request': {
            ...request,
            'cursor': preview['head'],
            'mutationId': newRecordId(),
            'changes': [suggestion],
          },
          'acked': false,
        },
      });
    } catch (_) {
      _paused = true;
      rethrow;
    } finally {
      _manualOperation = false;
    }
    await syncNow();
  }

  Future<FamilyJson?> previewPending() async {
    await _load();
    final request = pendingMutation;
    if (request == null) return null;
    return api.call('preview', request);
  }
}

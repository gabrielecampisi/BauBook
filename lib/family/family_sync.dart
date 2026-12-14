import 'dart:async';

import '../record_id.dart';
import 'family_api.dart';
import 'family_journal.dart';
import 'family_records.dart';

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
    this.interval = const Duration(seconds: 60),
    this.debounce = const Duration(seconds: 2),
  });
  final FamilyBinding binding;
  final FamilyApi api;
  final FamilyJournal journal;
  final FamilyArchive archive;
  final Duration interval, debounce;
  FamilyJson? _state;
  Future<void>? _running;
  Timer? _timer;
  bool _foreground = false, _closed = false, _paused = false, _rerun = false;
  int _failures = 0;
  FamilySyncStatus status = FamilySyncStatus.idle;
  String? issue;
  DateTime? lastSync;
  bool get hasPending =>
      _state?['outbox'] != null || _state?['pending'] != null;
  FamilyJson? get pendingMutation => _state?['outbox'] == null
      ? null
      : familyCopy(familyMap(familyMap(_state!['outbox'])['request']));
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
      _state = saved;
      return;
    }
    await _save({
      'schema': 1,
      'binding': binding.identity,
      'deviceId': newRecordId(),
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
    await journal.close();
  }

  Future<void> syncNow() {
    if (_closed || _paused) return Future.value();
    if (_running != null) return _running!;
    _timer?.cancel();
    final task = _cycle();
    _running = task;
    return task.whenComplete(() {
      _running = null;
      if (_foreground && !_closed && !_paused) {
        final delay = _rerun
            ? debounce
            : Duration(
                milliseconds:
                    interval.inMilliseconds * (1 << _failures.clamp(0, 5)),
              );
        _rerun = false;
        _timer = Timer(delay, () => unawaited(syncNow()));
      }
    });
  }

  void _checkActive() {
    if (_closed || _paused) throw StateError('family_paused');
  }

  Future<FamilyJson?> _scope() async {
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
        if (v['deleted'] == true || v['revision'] > w || records.containsKey(k)) {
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
        s['pending'] == null) {
      await _save({
        ...s,
        'initialized': false,
        'versions': <String, dynamic>{},
        'baseline': <String, dynamic>{},
        'cursor': 0,
        'revoked': true,
      });
    } else if (local != null || s['outbox'] != null || s['pending'] != null) {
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
      if (scope['published'] != true) {
        throw StateError('family_draft_requires_publish');
      }
      await _recover();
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
        final ack = await api.call('push', familyMap(outbox['request']));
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
      if (before == null || !familyEqual(await familyProject(before), expected)) {
        throw StateError('family_concurrent_local_review');
      }
      if (queued == null && pulled['cursor'] == _state!['cursor']) {
        status = FamilySyncStatus.upToDate;
        lastSync = DateTime.now();
        _failures = 0;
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
      };
      await _stage(before, after, next);
      status = FamilySyncStatus.upToDate;
      lastSync = DateTime.now();
      _failures = 0;
    } on FamilyApiException catch (e) {
      issue = e.code;
      status = e.code == 'RESET_REQUIRED'
          ? FamilySyncStatus.resetRequired
          : e.status == 403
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

  Future<FamilyJson?> previewPending() async {
    await _load();
    final request = pendingMutation;
    if (request == null) return null;
    return api.call('preview', request);
  }
}

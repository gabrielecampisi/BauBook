import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:baubook/family/family_api.dart';
import 'package:baubook/family/family_device.dart';
import 'package:baubook/pet_journal.dart';
import 'package:baubook/family/family_journal.dart';
import 'package:baubook/family/family_journal_native.dart';
import 'package:baubook/family/family_records.dart';
import 'package:baubook/family/family_sync.dart';
import 'package:baubook/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cryptography/cryptography.dart';
import 'package:baubook/store.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

Dog dog(String id) => Dog(
  id: id,
  name: 'Muffin',
  breed: '',
  microchip: '',
  birthDate: DateTime(2020),
);

class MemoryArchive implements FamilyArchive {
  final animals = <String, FamilyJson>{};
  @override
  Future<FamilyJson?> readAnimal(String id) async =>
      animals[id] == null ? null : familyCopy(animals[id]!);
  @override
  Future<bool> compareAndApply(
    String id,
    FamilyJson? before,
    FamilyJson? after,
  ) async {
    if (!familyEqual(animals[id], before)) return false;
    if (after == null) {
      animals.remove(id);
    } else {
      animals[id] = familyCopy(after);
    }
    return true;
  }
}

class MemoryJournal implements FamilyJournal {
  FamilyJson? state;
  bool failFinalize = false;
  @override
  Future<FamilyJson?> read() async => state == null ? null : familyCopy(state!);
  @override
  Future<void> replace(FamilyJson next) async {
    if (failFinalize && state?['pending'] != null && next['pending'] == null) {
      failFinalize = false;
      throw const FileSystemException('simulated interruption');
    }
    state = familyCopy(next);
  }

  @override
  Future<void> close() async {}
}

class FakeApi implements FamilyApi {
  final versions = <String, dynamic>{};
  final groups = <FamilyJson>[];
  final receipts = <String, int>{};
  final requests = <FamilyJson>[];
  int revision = 0;
  int callCount = 0;
  FamilyApiException? retryError;
  String permission = 'write';
  bool offline = false,
      revoked = false,
      dropAfterCommit = false,
      conflict = false,
      published = true,
      dropAfterPublish = false;
  Future<void> seed(FamilyJson source) async {
    final projection = await familyProject(source);
    revision = 1;
    for (final item in projection.entries) {
      final r = familyMap(item.value);
      versions[item.key] = {
        'kind': r['kind'],
        'recordKey': item.key.split(':').last,
        'revision': revision,
        'schemaVersion': 1,
        'deleted': false,
        'value': {
          'recordId': r['recordId'],
          if (r.containsKey('day')) 'day': r['day'],
          'data': r['data'],
        },
      };
    }
  }

  Future<int> commit(List changes) async {
    revision++;
    final records = <FamilyJson>[];
    for (final raw in changes) {
      final c = familyMap(raw);
      final key = await familyRecordKey(c['kind'], c['recordId'], c['day']);
      final v = <String, dynamic>{
        'kind': c['kind'],
        'recordKey': key,
        'revision': revision,
        'schemaVersion': 1,
        'deleted': c['deleted'],
        if (c['deleted'] != true)
          'value': {
            'recordId': c['recordId'],
            if (c.containsKey('day')) 'day': c['day'],
            'data': c['data'],
          },
      };
      versions["${c['kind']}:$key"] = v;
      records.add(v);
    }
    groups.add({'revision': revision, 'records': records});
    return revision;
  }

  Future<void> rename(String name) async {
    final p = familyMap(
      versions.values.firstWhere((v) => v['kind'] == 'profile'),
    );
    final data = familyCopy(familyMap(familyMap(p['value'])['data']))
      ..['name'] = name;
    await commit([
      {
        'kind': 'profile',
        'recordId': 'profile',
        'deleted': false,
        'data': data,
      },
    ]);
  }

  @override
  Future<FamilyJson> call(String action, FamilyJson data) async {
    callCount++;
    if (retryError != null) throw retryError!;
    if (offline) throw TimeoutException('offline');
    switch (action) {
      case 'manifest':
        return {
          'policyRevision': 1,
          'animals': [
            if (!revoked)
              {
                'animal': 'remote',
                'scopeId': 1,
                'accessId': 0,
                'published': published,
                'permission': permission,
              },
          ],
          'hasMore': false,
        };
      case 'snapshot':
        return {
          'scopeId': 1,
          'accessId': 0,
          'watermark': revision,
          'records': versions.values.toList(),
          'hasMore': false,
        };
      case 'pull':
        return {
          'groups': groups
              .where((g) => (g['revision'] as int) > (data['after'] as int))
              .toList(),
          'cursor': revision,
          'hasMore': false,
        };
      case 'publish':
        if (data['expectedCount'] != versions.length ||
            data['expectedHead'] != revision) {
          throw const FamilyApiException('PUBLICATION_CONFLICT', 409);
        }
        published = true;
        if (dropAfterPublish) {
          dropAfterPublish = false;
          throw TimeoutException('lost publication');
        }
        return {'published': true, 'revision': revision};
      case 'push':
        requests.add(familyCopy(data));
        if (conflict) throw const FamilyApiException('RECORD_CONFLICT', 409);
        final id = data['mutationId'] as String;
        final ack = receipts[id] ??= await commit(data['changes'] as List);
        if (dropAfterCommit) {
          dropAfterCommit = false;
          throw TimeoutException('lost response');
        }
        return {'revision': ack};
      default:
        throw StateError(action);
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late MemoryArchive archive;
  late MemoryJournal journal;
  late FakeApi api;
  FamilySyncController controller({
    bool received = false,
    DateTime Function()? now,
  }) => FamilySyncController(
    binding: FamilyBinding(
      familyId: 'family',
      accountId: 'account',
      animalId: 'remote',
      scopeId: 1,
      accessId: 0,
      localId: 'local',
      received: received,
    ),
    api: api,
    journal: journal,
    archive: archive,
    now: now ?? DateTime.now,
  );
  setUp(() async {
    archive = MemoryArchive();
    journal = MemoryJournal();
    api = FakeApi();
    await api.seed(dog('remote').toJson());
    archive.animals['private'] = dog('private').toJson();
  });

  test('delta only, durable offline queue and idempotent retry; private fields retained', () async {
    final local = dog('local')
      ..ownerName = 'Private'
      ..photoPath = '/local/photo';
    archive.animals['local'] = local.toJson();
    var c = controller();
    await c.syncNow();
    expect(c.status, FamilySyncStatus.upToDate);
    archive.animals['local']!['name'] = 'New name';
    api.offline = true;
    await c.syncNow();
    expect(c.status, FamilySyncStatus.offline);
    final mutation = c.pendingMutation!;
    expect((mutation['changes'] as List).length, 1);
    expect(mutation.toString(), isNot(contains('/local/photo')));
    expect(mutation.toString(), isNot(contains('Private')));
    await c.close();
    c = controller();
    api.offline = false;
    api.dropAfterCommit = true;
    await c.syncNow();
    expect(c.status, FamilySyncStatus.offline);
    expect(api.revision, 2);
    await c.close();
    c = controller();
    await c.syncNow();
    expect(c.status, FamilySyncStatus.upToDate);
    expect(api.requests.length, 2);
    expect(api.requests.last, mutation);
    expect(api.revision, 2);
    expect(archive.animals['local']!['photoPath'], '/local/photo');
    expect(archive.animals['local']!['ownerName'], 'Private');
    expect(archive.animals['private']!['name'], 'Muffin');
    await c.syncNow();
    expect(api.requests.length, 2);
    await c.close();
  });

  test('received snapshot, WAL recovery and clean revocation', () async {
    var c = controller(received: true);
    await c.syncNow();
    expect(c.status, FamilySyncStatus.upToDate);
    expect(archive.animals['local']!['name'], 'Muffin');
    await api.rename('Remote update');
    journal.failFinalize = true;
    await c.syncNow();
    expect(c.status, FamilySyncStatus.offline);
    expect(archive.animals['local']!['name'], 'Remote update');
    expect(journal.state!['cursor'], 1);
    expect(journal.state!['pending'], isNotNull);
    await c.close();
    c = controller(received: true);
    await c.syncNow();
    expect(c.status, FamilySyncStatus.upToDate);
    expect(journal.state!['cursor'], 2);
    expect(journal.state!['pending'], isNull);
    expect(api.requests, isEmpty);
    api.revoked = true;
    await c.syncNow();
    expect(c.status, FamilySyncStatus.revoked);
    expect(archive.animals.containsKey('local'), false);
    expect(archive.animals.containsKey('private'), true);
    await c.close();
  });

  test('conflict keeps local edits and durable request', () async {
    archive.animals['local'] = dog('local').toJson();
    final c = controller();
    await c.syncNow();
    archive.animals['local']!['name'] = 'Local change';
    api.conflict = true;
    await c.syncNow();
    expect(c.status, FamilySyncStatus.review);
    expect(c.hasPending, true);
    expect(archive.animals['local']!['name'], 'Local change');
    expect(journal.state!['cursor'], 1);
    await c.close();
  });

  test('read-only local modification never uploaded', () async {
    api.permission = 'read';
    final c = controller(received: true);
    await c.syncNow();
    archive.animals['local']!['name'] = 'Local change';
    await c.syncNow();
    expect(c.status, FamilySyncStatus.review);
    expect(api.requests, isEmpty);
    await c.close();
  });

  test(
    'foreground and save trigger synchronization without manual push',
    () async {
      archive.animals['local'] = dog('local').toJson();
      final c = FamilySyncController(
        binding: const FamilyBinding(
          familyId: 'family',
          accountId: 'account',
          animalId: 'remote',
          scopeId: 1,
          accessId: 0,
          localId: 'local',
          received: false,
        ),
        api: api,
        journal: journal,
        archive: archive,
        debounce: const Duration(milliseconds: 10),
        interval: const Duration(milliseconds: 50),
      );
      Future<void> until(bool Function() check) async {
        for (var i = 0; i < 200 && !check(); i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
        expect(check(), true);
      }

      try {
        c.setForeground(true);
        await until(() => c.status == FamilySyncStatus.upToDate);
        archive.animals['local']!['name'] = 'Local update';
        c.localSaved();
        await until(
          () => api.revision == 2 && c.status == FamilySyncStatus.upToDate,
        );
        await api.rename('Remote update');
        await until(() => archive.animals['local']!['name'] == 'Remote update');
      } finally {
        await c.close();
      }
    },
  );

  test('initial snapshot refuses an existing divergent original', () async {
    archive.animals['local'] = dog('local').toJson()..['name'] = 'Original';
    final c = controller();
    await c.syncNow();
    expect(c.status, FamilySyncStatus.review);
    expect(archive.animals['local']!['name'], 'Original');
    expect(api.requests, isEmpty);
    await c.close();
  });

  test(
    'AppStore applies only the selected animal and persists local-only data',
    () async {
      final a = dog('local')
        ..ownerName = 'Private'
        ..photoPath = '/local/photo';
      final b = dog('private');
      SharedPreferences.setMockInitialValues({
        'auto_backup_enabled': false,
        'dogs_v1': jsonEncode([a.toJson(), b.toJson()]),
      });
      FlutterSecureStorage.setMockInitialValues({});
      final store = AppStore();
      await store.load();
      final c = FamilySyncController(
        binding: const FamilyBinding(
          familyId: 'family',
          accountId: 'account',
          animalId: 'remote',
          scopeId: 1,
          accessId: 0,
          localId: 'local',
          received: false,
        ),
        api: api,
        journal: journal,
        archive: store,
      );
      await c.syncNow();
      expect(c.status, FamilySyncStatus.upToDate);
      await api.rename('Remote update');
      await c.syncNow();
      expect(c.status, FamilySyncStatus.upToDate);
      final saved = (await store.readAnimal('local'))!;
      expect(saved['name'], 'Remote update');
      expect(saved['ownerName'], 'Private');
      expect(saved['photoPath'], '/local/photo');
      expect(await store.readAnimal('private'), b.toJson());
      expect(store.dogs.first.name, 'Remote update');
      await c.close();
    },
  );

  test(
    'explicit draft publication retries lost push and publication receipts',
    () async {
      api = FakeApi()
        ..published = false
        ..dropAfterCommit = true
        ..dropAfterPublish = true;
      archive.animals['local'] = dog('local').toJson();
      var c = controller();
      await c.startInitialPublication();
      expect(c.status, FamilySyncStatus.offline);
      expect(api.published, false);
      expect(api.revision, 1);
      await c.close();
      c = controller();
      await c.syncNow();
      expect(c.status, FamilySyncStatus.offline);
      expect(api.published, true);
      expect(api.revision, 1);
      await c.close();
      c = controller();
      await c.syncNow();
      expect(c.status, FamilySyncStatus.upToDate);
      expect(api.requests[0], api.requests[1]);
      expect(c.hasPending, false);
      await c.close();
    },
  );

  test(
    'daily quota defers repeat sync and resumes without losing local edits',
    () async {
      var clock = DateTime.utc(2026, 12, 15);
      archive.animals['local'] = dog('local').toJson();
      final c = controller(now: () => clock);
      try {
        await c.syncNow();
        archive.animals['local']!['name'] = 'Offline edit';
        api.retryError = const FamilyApiException(
          'FREE_TIER_LIMIT',
          429,
          retryAfter: Duration(minutes: 10),
        );
        await c.syncNow();
        expect(c.status, FamilySyncStatus.offline);
        final count = api.callCount;
        api.retryError = null;
        await c.syncNow();
        expect(api.callCount, count);
        expect(archive.animals['local']!['name'], 'Offline edit');
        clock = clock.add(const Duration(minutes: 10));
        await c.syncNow();
        expect(c.status, FamilySyncStatus.upToDate, reason: c.issue);
        expect(archive.animals['local']!['name'], 'Offline edit');
        expect(api.requests, isNotEmpty);
        expect(c.hasPending, false);
      } finally {
        await c.close();
      }
    },
  );

  test('existing draft is not overwritten by another device', () async {
    api.published = false;
    archive.animals['local'] = dog('local').toJson();
    final c = controller();
    await expectLater(c.startInitialPublication(), throwsStateError);
    expect(api.requests, isEmpty);
    await c.close();
  });

  test('explicit server conflict choice preserves local-only fields', () async {
    archive.animals['local'] = (dog('local')..ownerName = 'Private').toJson();
    final c = controller();
    await c.syncNow();
    archive.animals['local']!['name'] = 'Local';
    await api.rename('Server');
    api.conflict = true;
    await c.syncNow();
    expect(c.status, FamilySyncStatus.review);
    await c.acceptServerConflict();
    expect(archive.animals['local']!['name'], 'Server');
    expect(archive.animals['local']!['ownerName'], 'Private');
    expect(c.hasPending, false);
    await c.close();
  });

  test(
    'installation identity remains stable across scopes and differs by account',
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      final a = await Future.wait([
        FamilyDeviceIdentity.load('account-a'),
        FamilyDeviceIdentity.load('account-a'),
      ]);
      expect(a[0], a[1]);
      expect(await FamilyDeviceIdentity.load('account-a'), a[0]);
      expect(await FamilyDeviceIdentity.load('account-b'), isNot(a[0]));
    },
  );

  test('large initial publication writes multiple bounded groups', () async {
    api = FakeApi()..published = false;
    final local = dog('local');
    for (var i = 0; i < 25; i++) {
      local.journal.add(
        JournalRecord(
          id: 'note$i',
          kind: JournalKind.note,
          date: DateTime(2026),
          text: 'Synthetic $i',
        ),
      );
    }
    archive.animals['local'] = local.toJson();
    final c = controller();
    await c.startInitialPublication();
    expect(c.status, FamilySyncStatus.upToDate, reason: c.issue);
    expect(api.requests, hasLength(3));
    expect(
      api.requests.every((r) => (r['changes'] as List).length <= 12),
      true,
    );
    expect(api.versions, hasLength(27));
    expect(api.published, true);
    await c.close();
  });

  test(
    'native journal persists atomically and rejects duplicate open',
    () async {
      final directory = await Directory.systemTemp.createTemp('bb-family-test');
      final key = await AesGcm.with256bits().newSecretKey();
      try {
        var j = await NativeFamilyJournal.open(
          'scope1',
          directory: directory,
          testKey: key,
        );
        await j.replace({'cursor': 7, 'private': 'synthetic secret'});
        final file = File('${directory.path}/scope1.json');
        expect(await file.readAsString(), isNot(contains('synthetic secret')));
        await expectLater(
          NativeFamilyJournal.open(
            'scope1',
            directory: directory,
            testKey: key,
          ),
          throwsStateError,
        );
        await j.close();
        j = await NativeFamilyJournal.open(
          'scope1',
          directory: directory,
          testKey: key,
        );
        expect(await j.read(), {'cursor': 7, 'private': 'synthetic secret'});
        final envelope = familyMap(jsonDecode(await file.readAsString()));
        envelope['mac'] = base64Encode(List<int>.filled(16, 0));
        await file.writeAsString(jsonEncode(envelope));
        await expectLater(
          j.read(),
          throwsA(isA<SecretBoxAuthenticationError>()),
        );
        await j.close();
      } finally {
        await directory.delete(recursive: true);
      }
    },
  );
}

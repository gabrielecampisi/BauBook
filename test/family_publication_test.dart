import 'dart:convert';

import 'package:baubook/family/family_publication.dart';
import 'package:baubook/family/family_records.dart';
import 'package:baubook/family/family_sync.dart';
import 'package:baubook/models.dart';
import 'package:baubook/store.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'family_sync_test.dart' show dog, FakeApi, MemoryJournal;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'publication preview matches allowlist and orders renewable records',
    () async {
      final animal = dog('selected')
        ..ownerName = 'PRIVATE OWNER'
        ..ownerPhone = 'PRIVATE PHONE'
        ..vetName = 'PRIVATE VET'
        ..photoPath = '/private/photo'
        ..entries = [
          Entry(
            id: 'old',
            type: EntryType.vaccine,
            date: DateTime(2025),
            renewedById: 'new',
            path: '/private/file',
          ),
          Entry(id: 'new', type: EntryType.vaccine, date: DateTime(2026)),
          Entry(
            id: 'therapy',
            type: EntryType.therapy,
            date: DateTime(2026),
            doneDays: ['2026-01-01'],
          ),
          for (var i = 0; i < 15; i++)
            Entry(
              id: 'weight-$i',
              type: EntryType.weight,
              date: DateTime(2026),
              value: 10,
            ),
        ];
      final original = animal.toJson();
      final plan = await prepareFamilyPublication(original);
      expect(plan.target, await familyProject(original));
      expect(plan.counts, {
        'profile': 1,
        'entry': 18,
        'dose_day': 1,
        'care_plan': 1,
      });
      final changes = plan.batches.expand((b) => b).toList();
      expect(changes, hasLength(21));
      expect(plan.batches.every((b) => b.length <= 12), isTrue);
      expect(plan.payloadBytes, greaterThan(0));
      expect(
        changes.indexWhere((r) => r['recordId'] == 'new'),
        lessThan(changes.indexWhere((r) => r['recordId'] == 'old')),
      );
      for (final secret in [
        'PRIVATE OWNER',
        'PRIVATE PHONE',
        'PRIVATE VET',
        '/private/',
      ]) {
        expect(jsonEncode(changes), isNot(contains(secret)));
      }
      expect(animal.toJson(), original);
    },
  );

  test('invalid renewal graph refused before publication', () async {
    final animal = dog('selected')
      ..entries = [
        Entry(
          id: 'old',
          type: EntryType.vaccine,
          date: DateTime(2025),
          renewedById: 'missing',
        ),
      ];
    await expectLater(
      prepareFamilyPublication(animal.toJson()),
      throwsStateError,
    );
  });

  test('persisted archive preview selects one animal and rejects duplicate entry IDs', () async {
    final selected = dog('selected')..ownerName = 'Local owner';
    final private = dog('private')
      ..entries = [
        Entry(id: 'duplicate', type: EntryType.vaccine, date: DateTime(2025)),
      ];
    SharedPreferences.setMockInitialValues({
      'auto_backup_enabled': false,
      'dogs_v1': jsonEncode([selected.toJson(), private.toJson()]),
    });
    FlutterSecureStorage.setMockInitialValues({});
    final store = AppStore();
    await store.load();
    final before = (await store.readAnimal('selected'))!;
    final preview = await prepareFamilyPublication(before);
    expect(preview.counts['entry'], isNull);
    expect(await store.readAnimal('private'), private.toJson());
    final incoming = dog('received')
      ..entries = [
        Entry(id: 'duplicate', type: EntryType.vaccine, date: DateTime(2026)),
      ];
    expect(
      await store.compareAndApply('received', null, incoming.toJson()),
      isFalse,
    );
    expect(await store.readAnimal('received'), isNull);
    expect(await store.readAnimal('selected'), before);
    expect(await store.readAnimal('private'), private.toJson());
    store.dispose();
  });
  test('explicit draft stays inactive on resume, publishes only selected pet and merges delta', () async {
    final selected = dog('selected')..ownerName = 'LOCAL PRIVATE OWNER';
    final other = dog('other')..name = 'PRIVATE OTHER PET';
    SharedPreferences.setMockInitialValues({
      'auto_backup_enabled': false,
      'dogs_v1': jsonEncode([selected.toJson(), other.toJson()]),
    });
    FlutterSecureStorage.setMockInitialValues({});
    final store = AppStore();
    await store.load();
    final api = FakeApi()..published = false;
    final sync = store.attachFamilySync(
      const FamilyBinding(
        familyId: 'family',
        accountId: 'account',
        animalId: 'remote',
        scopeId: 1,
        accessId: 0,
        localId: 'selected',
        received: false,
      ),
      api,
      MemoryJournal(),
      startAutomatically: false,
    );
    try {
      store.familyForeground(false);
      store.familyForeground(true);
      await Future<void>.delayed(Duration.zero);
      expect(api.callCount, 0);
      expect(api.published, isFalse);
      await sync.startInitialPublication();
      expect(sync.status, FamilySyncStatus.upToDate, reason: sync.issue);
      expect(api.published, isTrue);
      expect(jsonEncode(api.requests), isNot(contains('PRIVATE OTHER PET')));
      expect(jsonEncode(api.requests), isNot(contains('LOCAL PRIVATE OWNER')));
      await api.rename('Shared edit');
      await sync.syncNow();
      expect((await store.readAnimal('selected'))!['name'], 'Shared edit');
      expect(
        (await store.readAnimal('selected'))!['ownerName'],
        'LOCAL PRIVATE OWNER',
      );
      expect(await store.readAnimal('other'), other.toJson());
      store.familyForeground(false);
      store.activateFamilySync(sync);
    } finally {
      await store.closeFamilySync();
      store.dispose();
    }
  }, skip: !familyClientEnabled);
}

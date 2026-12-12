import 'dart:convert';

import 'package:baubook/models.dart';
import 'package:baubook/store.dart';
import 'package:baubook/utils.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final type in [
    EntryType.vaccine,
    EntryType.parasite,
    EntryType.deworming,
  ]) {
    test(
      'renew ${type.name}: preserve old record and prevent duplicate',
      () async {
        final old = Entry(
          id: 'original',
          type: type,
          date: DateTime(2025, 12, 10),
          nextDate: DateTime(2026, 12, 10),
          repeatMonths: 4,
          title: 'Original product',
          kind: type == EntryType.parasite ? 'Collare' : '',
          cost: 30,
          notes: 'Original notes',
        );
        final dog = Dog(
          id: 'dog',
          name: 'Luna',
          breed: '',
          microchip: '',
          birthDate: DateTime(2020),
          entries: [old],
        );
        FlutterSecureStorage.setMockInitialValues({});
        SharedPreferences.setMockInitialValues({
          'auto_backup_enabled': false,
          'dogs_v1': jsonEncode([dog.toJson()]),
        });
        final store = AppStore();
        await store.load();
        final live = store.dogs.single;
        final previous = live.entries.single;
        final date = DateTime(2026, 12, 12);
        final first = store.advanceEntry(live, previous, administeredOn: date);
        final duplicate = await store.advanceEntry(
          live,
          previous,
          administeredOn: date,
        );
        expect(duplicate, isNull);
        expect(await first, addMonths(date, 4));
        expect(live.entries.length, 2);
        final fresh = live.entries.last;
        expect(previous.date, old.date);
        expect(previous.notes, old.notes);
        expect(previous.cost, old.cost);
        expect(previous.nextDate, isNull);
        expect(previous.previousNextDate, old.nextDate);
        expect(previous.renewedById, fresh.id);
        expect(fresh.date, date);
        expect(fresh.nextDate, addMonths(date, 4));
        expect(fresh.title, old.title);
        expect(fresh.cost, isNull);
        expect(fresh.notes, isEmpty);
        expect(fresh.renewed, isFalse);
        final archive =
            jsonDecode(utf8.decode(await store.createBackupBytes())) as Map;
        final records = (archive['dogs'] as List).single['entries'] as List;
        expect(records.length, 2);
        expect(records.first['renewedById'], fresh.id);
        expect(
          records.first['previousNextDate'],
          old.nextDate!.toIso8601String(),
        );
        final reopened = AppStore();
        await reopened.load();
        final restored = reopened.dogs.single;
        expect(restored.entries.length, 2);
        expect(restored.entries.first.renewed, isTrue);
        expect(restored.entries.first.nextDate, isNull);
        expect(
          await reopened.advanceEntry(restored, restored.entries.first),
          isNull,
        );
      },
    );
  }
}

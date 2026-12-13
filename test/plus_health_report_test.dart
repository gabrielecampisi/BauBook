import 'dart:convert';

import 'package:baubook/models.dart';
import 'package:baubook/plus_health_report.dart';
import 'package:flutter_test/flutter_test.dart';

Dog animal(String id, List<Entry> entries, {String? name}) => Dog(
  id: id,
  name: name ?? id,
  breed: '',
  microchip: 'MICROCHIP_PRIVATE',
  birthDate: DateTime(2020),
  ownerName: 'OWNER_PRIVATE',
  vetPhone: 'VET_PHONE_PRIVATE',
  entries: entries,
);

void main() {
  final now = DateTime(2026, 12, 13);
  test('isolates year, animal and category and preserves active deadlines', () {
    final a = animal('a', [
      Entry(
        id: '1',
        type: EntryType.vaccine,
        date: DateTime(2025, 2),
        title: 'V1',
        nextDate: DateTime(2026, 12, 10),
        renewedById: '2',
      ),
      Entry(
        id: '2',
        type: EntryType.vaccine,
        date: DateTime(2026, 1),
        title: 'V1',
        nextDate: DateTime(2026, 12, 13),
      ),
      Entry(
        id: '3',
        type: EntryType.vaccine,
        date: DateTime(2026, 2),
        nextDate: DateTime(2027, 1, 12),
      ),
      Entry(
        id: '4',
        type: EntryType.weight,
        date: DateTime(2026, 2),
        value: 12,
      ),
      Entry(
        id: '5',
        type: EntryType.vaccine,
        date: DateTime(2025, 6),
        title: 'V2',
        nextDate: DateTime(2026, 12, 1),
      ),
      Entry(
        id: '6',
        type: EntryType.visit,
        date: DateTime(2026, 12, 1),
        nextDate: DateTime(2026, 12, 1),
      ),
    ]);
    final b = animal('b', [
      Entry(id: '7', type: EntryType.vaccine, date: DateTime(2026, 3)),
    ]);
    final report = PlusHealthReport.calculate(
      [a],
      year: 2026,
      now: now,
      category: EntryType.vaccine,
    );
    expect(report.rows.map((r) => r.entry.id), ['3', '2']);
    expect(report.monthly.take(3), [1, 1, 0]);
    expect(report.byType[EntryType.vaccine], 2);
    expect(report.overdue(now), 1);
    expect(report.today(now), 1);
    expect(report.upcoming(now), 1);
    expect(PlusHealthReport.years([a, b], now), [2026, 2025]);
    final all = PlusHealthReport.calculate([a, b], year: 2026, now: now);
    expect(all.rows.length, 5);
    expect(a.entries.length, 6);
    expect(a.entries.first.renewedById, '2');
  });

  test(
    'CSV exports filtered data, escapes formulas and omits notes by default',
    () {
      final a = animal('a', [
        Entry(
          id: '1',
          type: EntryType.weight,
          date: DateTime(2026, 4, 1),
          title: ' =HYPERLINK("x")',
          value: 12.5,
          notes: 'NOTE_PRIVATE',
        ),
        Entry(
          id: '2',
          type: EntryType.visit,
          date: DateTime(2025, 4, 1),
          title: 'OTHER_YEAR',
        ),
      ], name: '+formula');
      final report = PlusHealthReport.calculate([a], year: 2026, now: now);
      final csv = utf8.decode(report.csv(includeNotes: false, language: 'it'));
      expect(csv, contains('"\'+formula"'));
      expect(csv, contains('"\' =HYPERLINK(""x"")"'));
      expect(csv, contains('12,5'));
      for (final secret in [
        'NOTE_PRIVATE',
        'OTHER_YEAR',
        'OWNER_PRIVATE',
        'VET_PHONE_PRIVATE',
        'MICROCHIP_PRIVATE',
      ]) {
        expect(csv, isNot(contains(secret)));
      }
      final notes = utf8.decode(report.csv(includeNotes: true, language: 'en'));
      expect(notes, contains('NOTE_PRIVATE'));
      expect(notes, contains('12.5'));
    },
  );
}

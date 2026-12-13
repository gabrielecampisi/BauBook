import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:baubook/appearance.dart';
import 'package:baubook/models.dart';
import 'package:baubook/widget_snapshot.dart';

void main() {
  setUpAll(() => initializeDateFormatting());
  final now = DateTime(2026, 12, 13);
  final dog = Dog(
    id: 'pet1',
    name: 'Muffin test name',
    breed: '',
    microchip: 'secret-chip',
    birthDate: DateTime(2020),
    ownerPhone: 'secret-phone',
    entries: [
      Entry(
        id: 'therapy1',
        type: EntryType.therapy,
        date: now,
        title: 'Secret medicine',
        notes: 'secret-note',
        reminders: [const TherapyReminder(everyDays: 2)],
      ),
    ],
  );
  Map<String, dynamic> build(bool enabled, bool details) =>
      WidgetSnapshot.build(
        enabled: enabled,
        animals: [dog],
        palette: BauPalette.baseline,
        details: details,
        selectedId: null,
        now: now,
      );

  test('free and private snapshots contain no individual records', () {
    final locked = jsonEncode(build(false, true));
    final private = jsonEncode(build(true, false));
    for (final encoded in [locked, private]) {
      expect(encoded, isNot(contains(dog.name)));
      expect(encoded, isNot(contains('Secret medicine')));
      expect(encoded, isNot(contains('secret-phone')));
      expect(encoded, isNot(contains('secret-chip')));
      expect(encoded, isNot(contains('secret-note')));
    }
    expect(build(false, true).containsKey('animals'), isFalse);
  });
  test('therapy schedule respects interval and private fields are omitted', () {
    final snapshot = build(true, true);
    final therapies = snapshot['therapyDays'] as Map;
    expect(therapies['2026-12-13']['rows'], hasLength(1));
    expect(therapies['2026-12-14']['rows'], isEmpty);
    expect(therapies['2026-12-15']['rows'], hasLength(1));
    expect(jsonEncode(snapshot), isNot(contains('secret-note')));
  });

  test('Muffin scenarios follow actual therapy and deadline data', () {
    final actual = DateTime.now();
    final today = DateTime(actual.year, actual.month, actual.day);
    final testTime = today.add(const Duration(hours: 9));
    Dog pet(List<Entry> entries) => Dog(
      id: 'muffin-pet',
      name: 'Test',
      breed: '',
      microchip: '',
      birthDate: DateTime(2020),
      entries: entries,
    );
    String scenario(List<Dog> animals) {
      final result = WidgetSnapshot.build(
        enabled: true,
        animals: animals,
        palette: BauPalette.baseline,
        details: false,
        selectedId: null,
        now: testTime,
      );
      return ((result['muffinDays'] as Map)[Entry.dayKey(today)]
              as Map)['scenario']
          as String;
    }

    final therapy = Entry(
      id: 'therapy',
      type: EntryType.therapy,
      date: today,
      reminders: const [TherapyReminder(hour: 10)],
    );
    final deadline = Entry(
      id: 'due',
      type: EntryType.vaccine,
      date: today.subtract(const Duration(days: 30)),
      nextDate: today.add(const Duration(days: 2)),
    );
    expect(scenario([]), 'welcome');
    expect(scenario([pet([])]), 'ok');
    expect(
      scenario([
        pet([therapy]),
      ]),
      'therapy',
    );
    expect(
      scenario([
        pet([deadline]),
      ]),
      'due',
    );
  });

  test('all daily therapies are retained and sorted across animals', () {
    Entry therapy(String id, List<TherapyReminder> reminders) => Entry(
      id: id,
      type: EntryType.therapy,
      date: now,
      title: id,
      reminders: reminders,
    );
    final first = Dog(
      id: 'first',
      name: 'Maggie',
      breed: '',
      microchip: '',
      birthDate: DateTime(2020),
      entries: [
        therapy('Evening', [const TherapyReminder(hour: 20)]),
        therapy('Midday', [const TherapyReminder(hour: 12)]),
        therapy('Afternoon', [const TherapyReminder(hour: 16)]),
      ],
    );
    final second = Dog(
      id: 'second',
      name: 'Epifanio',
      breed: '',
      microchip: '',
      birthDate: DateTime(2020),
      entries: [
        therapy('Morning and evening', [
          const TherapyReminder(hour: 18),
          const TherapyReminder(hour: 8),
        ]),
        therapy('Morning', [const TherapyReminder(hour: 9)]),
      ],
    );
    Map section({bool details = true, String? selected}) {
      final data = WidgetSnapshot.build(
        enabled: true,
        animals: [first, second],
        palette: BauPalette.baseline,
        details: details,
        selectedId: selected,
        now: now,
      );
      return (data['therapyDays'] as Map)['2026-12-13'] as Map;
    }

    final all = section();
    final rows = (all['rows'] as List).cast<Map>();
    expect(rows, hasLength(5));
    expect(all['summary'], startsWith('0 / 5'));
    expect(rows.map((r) => r['id']), [
      'second',
      'second',
      'first',
      'first',
      'first',
    ]);
    expect(rows.first['subtitle'], startsWith('08:00, 18:00'));
    expect(rows.last['subtitle'], startsWith('20:00'));
    final filtered = section(selected: 'second');
    expect(filtered['rows'], hasLength(2));
    expect(filtered['summary'], startsWith('0 / 2'));
    final private = section(details: false);
    expect(private['rows'], isEmpty);
    expect(private['summary'], startsWith('0 / 5'));
  });

  test('scadenze e animali non vengono troncati dopo tre righe', () {
    final today = DateTime.now();
    final animals = [
      for (var i = 0; i < 5; i++)
        Dog(
          id: 'pet$i',
          name: 'Pet $i',
          breed: '',
          microchip: '',
          birthDate: DateTime(2020),
          entries: [
            Entry(
              id: 'vaccine$i',
              type: EntryType.vaccine,
              date: today.subtract(const Duration(days: 60)),
              title: 'Vaccine $i',
              nextDate: today.add(Duration(days: 5 - i)),
            ),
          ],
        ),
    ];
    final snapshot = WidgetSnapshot.build(
      enabled: true,
      animals: animals,
      palette: BauPalette.baseline,
      details: true,
      selectedId: null,
      now: today,
    );
    final due = (snapshot['deadlines'] as Map)['rows'] as List;
    expect(due, hasLength(5));
    expect(due.map((r) => r['id']), ['pet4', 'pet3', 'pet2', 'pet1', 'pet0']);
    expect(
      ((snapshot['statsDays'] as Map)[Entry.dayKey(today)] as Map)['values'],
      [5, 0, 5, 5],
    );
    expect(snapshot.containsKey('animals'), isFalse);
  });
}

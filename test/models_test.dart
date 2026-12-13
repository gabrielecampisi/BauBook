import 'package:baubook/models.dart';
import 'package:baubook/utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('giorni civili indipendenti dalle ore e dal cambio DST', () {
    expect(
      calendarDaysBetween(DateTime(2026, 3, 29, 23), DateTime(2026, 3, 30)),
      1,
    );
    expect(
      calendarDaysBetween(DateTime(2026, 10, 25), DateTime(2026, 10, 26)),
      1,
    );
    expect(
      calendarDaysBetween(DateTime(2026, 3, 30), DateTime(2026, 3, 29, 23)),
      -1,
    );
  });

  test('addMonths gestisce fine mese e cambio anno', () {
    expect(addMonths(DateTime(2026, 1, 31), 1), DateTime(2026, 2, 28));
    expect(addMonths(DateTime(2026, 11, 30), 3), DateTime(2027, 2, 28));
  });

  test('la prossima vaccinazione è di default un anno dopo', () {
    expect(addOneYear(DateTime(2024, 5, 10)), DateTime(2025, 5, 10));
    expect(addOneYear(DateTime(2024, 2, 29)), DateTime(2025, 2, 28));
  });

  test('serializzazione e scadenze future', () {
    final future = DateTime.now().add(const Duration(days: 30));
    final dog = Dog(
      id: '1',
      name: 'Rex',
      breed: 'Labrador',
      microchip: '123',
      birthDate: DateTime(2020, 1, 1),
      entries: [
        Entry(
          id: 'a',
          type: EntryType.vaccine,
          date: DateTime(2020, 1, 1),
          nextDate: DateTime(2021, 1, 1),
        ),
        Entry(
          id: 'b',
          type: EntryType.vaccine,
          date: DateTime.now(),
          nextDate: future,
        ),
        Entry(
          id: 'c',
          type: EntryType.weight,
          date: DateTime.now(),
          value: 25.5,
        ),
      ],
    );
    final copy = Dog.fromJson(dog.toJson());
    expect(copy.entries.length, 3);
    expect(copy.upcoming.map((e) => e.id), ['b']);
    expect(copy.latest(EntryType.weight)!.value, 25.5);
  });

  test('tipo animale: predefinito cane, i gatti restano gatti nel backup', () {
    final cat = Dog(
      id: '2',
      name: 'Micia',
      breed: 'Europeo',
      microchip: '',
      birthDate: DateTime(2021, 3, 1),
      type: AnimalType.cat,
      entries: [
        Entry(
          id: 'd',
          type: EntryType.fivfelv,
          date: DateTime(2026, 1, 5),
          title: 'Positivo',
        ),
      ],
    );
    expect(cat.isCat, isTrue);
    final copy = Dog.fromJson(cat.toJson());
    expect(copy.type, AnimalType.cat);
    expect(copy.latest(EntryType.fivfelv)!.title, 'Positivo');

    // Backup vecchi senza il campo: diventano cani, senza perdere le voci.
    final old = cat.toJson()..remove('type');
    final restored = Dog.fromJson(old);
    expect(restored.type, AnimalType.dog);
    expect(restored.entries.length, 1);
  });
}

import 'package:baubook/models.dart';
import 'package:baubook/utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
        Entry(id: 'a', type: EntryType.vaccine, date: DateTime(2020, 1, 1), nextDate: DateTime(2021, 1, 1)),
        Entry(id: 'b', type: EntryType.vaccine, date: DateTime.now(), nextDate: future),
        Entry(id: 'c', type: EntryType.weight, date: DateTime.now(), value: 25.5),
      ],
    );
    final copy = Dog.fromJson(dog.toJson());
    expect(copy.entries.length, 3);
    expect(copy.upcoming.map((e) => e.id), ['b']);
    expect(copy.latest(EntryType.weight)!.value, 25.5);
  });
}

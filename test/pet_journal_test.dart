import 'package:baubook/ai_privacy.dart';
import 'package:baubook/models.dart';
import 'package:baubook/pet_journal.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final day = DateTime(2026, 12, 13, 8, 30);
  final meal = JournalRecord(
    id: 'meal',
    kind: JournalKind.meal,
    date: day,
    text: 'Crocchette',
    grams: 52.5,
    notes: 'Appunto privato',
  );
  final note = JournalRecord(
    id: 'note',
    kind: JournalKind.note,
    date: day,
    text: 'ANNOTAZIONE_PRIVATA',
  );
  test('journal round trips independently of clinical entries', () {
    final animal = Dog(
      id: 'a',
      name: 'Remì',
      breed: '',
      microchip: '',
      birthDate: DateTime(2020),
      journal: [meal, note],
      entries: [Entry(id: 'v', type: EntryType.vaccine, date: day)],
    );
    final restored = Dog.fromJson(animal.toJson());
    expect(restored.journal.map((r) => r.toJson()), [
      meal.toJson(),
      note.toJson(),
    ]);
    expect(restored.entries.single.id, 'v');
    expect(AiPrivacy([restored], []).history(), isNot(contains(note.text)));
    final old = Dog.fromJson(animal.toJson()..remove('journal'));
    expect(old.journal, isEmpty);
    expect(old.entries.single.id, 'v');
    old.restoreFrom(restored);
    expect(old.journal.length, 2);
  });

  test(
    'optional quantities and date summary exclude other dates and notes',
    () {
      final entries = [
        meal,
        note,
        JournalRecord(
          id: 'missing',
          kind: JournalKind.meal,
          date: day,
          text: 'Umido',
        ),
        JournalRecord(
          id: 'yesterday',
          kind: JournalKind.meal,
          date: DateTime(2026, 12, 12),
          text: 'Pasto',
          grams: 90,
        ),
      ];
      final summary = JournalMealSummary.forDay(entries, day);
      expect(summary.count, 2);
      expect(summary.measuredCount, 1);
      expect(summary.grams, 52.5);
    },
  );

  test(
    'invalid quantities, malformed records and duplicate IDs are rejected',
    () {
      final raw = meal.toJson();
      for (final grams in [0, -1, double.nan, double.infinity, '12']) {
        expect(JournalRecord.fromJson({...raw, 'grams': grams}), isNull);
      }
      expect(JournalRecord.fromJson({...raw, 'date': 'invalid'}), isNull);
      expect(JournalRecord.fromJson({...raw, 'kind': 'unknown'}), isNull);
      expect(JournalRecord.fromJson({...raw, 'text': ' '}), isNull);
      expect(
        JournalRecord.readList([raw, raw, note.toJson(), 'corrupted']).length,
        2,
      );
      expect(JournalRecord.fromJson({...raw, 'grams': null})!.grams, isNull);
    },
  );
}

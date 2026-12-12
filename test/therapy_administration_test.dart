import 'package:baubook/gemini_service.dart';
import 'package:baubook/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Dog harry, camilla;
  late Entry therapy, other;
  late DateTime today;

  setUp(() {
    final now = DateTime.now();
    today = DateTime(now.year, now.month, now.day);
    therapy = Entry(
      id: 't1',
      type: EntryType.therapy,
      date: today.subtract(const Duration(days: 2)),
      title: 'Farmaco Uno',
    );
    other = Entry(
      id: 't2',
      type: EntryType.therapy,
      date: today,
      title: therapy.title,
    );
    harry = Dog(
      id: 'h',
      name: 'Harry',
      breed: '',
      microchip: '',
      birthDate: DateTime(2020),
      entries: [therapy],
    );
    camilla = Dog(
      id: 'c',
      name: 'Camilla',
      breed: '',
      microchip: '',
      birthDate: DateTime(2020),
      entries: [other],
    );
  });
  AssistantReply? resolve(
    String text, [
    List<AssistantExchange> turns = const [],
  ]) => GeminiService.resolveContextualAction(
    text,
    [harry, camilla],
    turns,
    () => 'unused',
  );

  test('administration proposes only the flag for the existing record', () {
    final reply = resolve('Ho dato la terapia a Harry')!;
    final action = reply.actions.single;
    expect(action.kind, ActionKind.therapyAdministration);
    expect(action.target, same(therapy));
    expect(action.patch, {'day': today, 'done': true});
    expect(therapy.doneOn(today), isFalse);
    final pending = AssistantExchange('Ho dato la terapia a Harry', reply);
    expect(resolve('Ho dato la terapia a Harry', [pending])!.actions, isEmpty);
    therapy.doneDays.add(Entry.dayKey(today));
    pending.applied = 1;
    pending.resolved = true;
    expect(resolve('Ho dato la terapia a Harry')!.actions, isEmpty);
    final also = resolve('anche a Camilla', [pending])!.actions.single;
    expect(also.kind, ActionKind.therapyAdministration);
    expect(also.target, same(other));
    final undo = resolve('no, cancella quello a Harry', [
      pending,
    ])!.actions.single;
    expect(undo.kind, ActionKind.therapyAdministration);
    expect(undo.patch['done'], false);
    expect(harry.entries, [therapy]);
  });

  test('clarifies animal and treatment; never inserts duplicates', () {
    final ambiguous = resolve('Ho dato la terapia')!;
    expect(ambiguous.actions, isEmpty);
    final clarified = resolve('Harry', [
      AssistantExchange('Ho dato la terapia', ambiguous),
    ])!;
    expect(clarified.actions.single.target, same(therapy));
    harry.entries.add(
      Entry(
        id: 't3',
        type: EntryType.therapy,
        date: today,
        title: 'Farmaco Due',
      ),
    );
    final prompt = 'Ho somministrato la terapia a Harry';
    final multiple = resolve(prompt)!;
    expect(multiple.actions, isEmpty);
    expect(
      resolve('Farmaco Due', [
        AssistantExchange(prompt, multiple),
      ])!.actions.single.target?.id,
      't3',
    );
    expect(
      resolve('Ho dato la terapia Sconosciuta a Camilla')!.actions,
      isEmpty,
    );
  });

  test(
    'does not mark negatives, other days, expired courses or new therapy',
    () {
      expect(resolve('Non ho dato la terapia a Harry')!.actions, isEmpty);
      expect(resolve('Ho dato la terapia a Harry ieri')!.actions, isEmpty);
      therapy.endDate = today.subtract(const Duration(days: 1));
      expect(resolve('Ho dato la terapia a Harry')!.actions, isEmpty);
      expect(resolve('Registra terapia nuova per Harry'), isNull);
    },
  );
}

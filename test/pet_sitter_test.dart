import 'dart:convert';

import 'package:baubook/models.dart';
import 'package:baubook/app_share_links.dart';
import 'package:baubook/pet_sitter_plan.dart';
import 'package:baubook/pet_sitter_report.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => initializeDateFormatting('it'));
  final date = DateTime(2026, 12, 13);
  Dog animal() => Dog(
    id: 'a',
    name: 'Remì',
    breed: '',
    microchip: 'PRIVATE_CHIP',
    birthDate: DateTime(2020),
    ownerName: 'PRIVATE_OWNER',
    ownerPhone: 'PRIVATE_PHONE',
    vetName: 'PRIVATE_VET',
    vetPhone: 'PRIVATE_VETPHONE',
    allergies: 'PRIVATE_ALLERGY',
    conditions: 'PRIVATE_CONDITION',
    entries: [
      Entry(
        id: 'active',
        type: EntryType.therapy,
        date: DateTime(2026, 12, 1),
        title: 'ACTIVE_THERAPY',
        dosage: 'REGISTERED_DOSE',
      ),
      Entry(
        id: 'past',
        type: EntryType.therapy,
        date: DateTime(2026, 11, 1),
        endDate: DateTime(2026, 11, 30),
        title: 'PAST_THERAPY',
      ),
      Entry(
        id: 'future',
        type: EntryType.therapy,
        date: DateTime(2026, 12, 14),
        title: 'FUTURE_THERAPY',
      ),
      Entry(
        id: 'renewed',
        type: EntryType.therapy,
        date: DateTime(2026, 12, 1),
        renewedById: 'active',
        title: 'RENEWED_THERAPY',
      ),
      Entry(
        id: 'note',
        type: EntryType.visit,
        date: date,
        title: 'PRIVATE_VISIT',
      ),
    ],
  );

  test(
    'export includes only explicit fields, not unrelated clinical history',
    () {
      final dog = animal();
      final private = PetSitterReport.build(
        dog,
        const PetSitterPlan(feeding: 'Routine privata'),
        date,
      );
      expect(private.text, contains('Routine privata'));
      for (final forbidden in [
        'PRIVATE_CHIP',
        'PRIVATE_OWNER',
        'PRIVATE_PHONE',
        'PRIVATE_VET',
        'PRIVATE_ALLERGY',
        'PRIVATE_CONDITION',
        'ACTIVE_THERAPY',
        'PRIVATE_VISIT',
      ]) {
        expect(private.text, isNot(contains(forbidden)));
      }
      final selected = PetSitterReport.build(
        dog,
        const PetSitterPlan(
          includeVet: true,
          includeHealth: true,
          includeTherapies: true,
        ),
        date,
      );
      for (final expected in [
        'PRIVATE_VET',
        'PRIVATE_VETPHONE',
        'PRIVATE_ALLERGY',
        'PRIVATE_CONDITION',
        'ACTIVE_THERAPY',
        'REGISTERED_DOSE',
      ]) {
        expect(selected.text, contains(expected));
      }
      for (final forbidden in [
        'PRIVATE_OWNER',
        'PRIVATE_PHONE',
        'PRIVATE_CHIP',
        'PAST_THERAPY',
        'FUTURE_THERAPY',
        'RENEWED_THERAPY',
        'PRIVATE_VISIT',
      ]) {
        expect(selected.text, isNot(contains(forbidden)));
      }
    },
  );

  test('plan round trip and old backups', () {
    final dog = animal()
      ..petSitter = const PetSitterPlan(
        routine: 'Passeggiata',
        includeVet: true,
      );
    final copy = Dog.fromJson(dog.toJson());
    expect(copy.petSitter.toJson(), dog.petSitter.toJson());
    expect(
      Dog.fromJson(dog.toJson()..remove('petSitter')).petSitter.isEmpty,
      true,
    );
    expect(PetSitterPlan.fromJson({'includeVet': 'true'}), isNull);
    expect(
      PetSitterPlan.fromJson({'feeding': List.filled(2001, 'x').join()}),
      isNull,
    );
  });

  test('PDF is generated locally with long instructions', () async {
    final report = PetSitterReport.build(
      animal(),
      PetSitterPlan(
        feeding: List.filled(100, 'Alimentazione\n').join(),
        routine: List.filled(120, 'Routine ').join(),
        includeVet: true,
      ),
      date,
    );
    final bytes = await report.pdf();
    expect(ascii.decode(bytes.take(4).toList()), '%PDF');
    expect(bytes.length, greaterThan(1000));
    final pdf = latin1.decode(bytes);
    final pages = RegExp(r'/Type\s*/Page\b').allMatches(pdf).length;
    expect(pages, greaterThan(1));
    expect(RegExp(RegExp.escape(appDownloadUrl)).allMatches(pdf).length, pages);
  });
}

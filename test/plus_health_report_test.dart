import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:baubook/health_report_export.dart';
import 'package:baubook/models.dart';
import 'package:baubook/plus_health_report.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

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
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => initializeDateFormatting());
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
  test('date range, same period last year, per-pet weights and therapy confirmations', () {
    final a = animal('a', [
      Entry(id: 'past', type: EntryType.visit, date: DateTime(2025, 12, 5)),
      Entry(id: 'outside', type: EntryType.visit, date: DateTime(2025, 11, 5)),
      Entry(
        id: 'w1',
        type: EntryType.weight,
        date: DateTime(2026, 12, 1),
        value: 10,
      ),
      Entry(
        id: 'w2',
        type: EntryType.weight,
        date: DateTime(2026, 12, 10),
        value: 12,
      ),
      Entry(
        id: 'invalid',
        type: EntryType.weight,
        date: DateTime(2026, 12, 11),
        value: -1,
      ),
      Entry(
        id: 'therapy',
        type: EntryType.therapy,
        date: DateTime(2026, 12, 1),
        endDate: DateTime(2026, 12, 31),
        reminders: [
          const TherapyReminder(everyDays: 2),
          const TherapyReminder(everyDays: 2, hour: 20),
        ],
        doneDays: [
          '2026-12-01',
          '2026-12-03',
          '2026-12-03',
          '2026-12-04',
          '2026-12-31',
        ],
      ),
      Entry(
        id: 'future',
        type: EntryType.therapy,
        date: DateTime(2026, 12, 20),
      ),
      Entry(
        id: 'due',
        type: EntryType.vaccine,
        date: DateTime(2025, 1),
        nextDate: DateTime(2026, 12, 20),
      ),
    ]);
    final b = animal('b', [
      Entry(
        id: 'b1',
        type: EntryType.weight,
        date: DateTime(2026, 12, 2),
        value: 5,
      ),
    ]);
    final report = PlusHealthReport.calculate(
      [a, b],
      year: 2026,
      now: now,
      from: DateTime(2026, 12, 1),
      to: DateTime(2026, 12, 31),
    );
    expect(report.previousTotal, 1);
    expect(report.rows.any((r) => r.entry.id == 'outside'), isFalse);
    expect(report.activeTherapies, 1);
    expect(report.scheduledDays, 7);
    expect(report.confirmedDays, 2);
    expect(report.unconfirmedDays, 5);
    expect(report.adherence, closeTo(2 / 7, .0001));
    expect(report.dueWithin(now, 7), 1);
    expect(report.weights, hasLength(2));
    expect(report.weights.first.points, hasLength(2));
    expect(report.weights.first.changePercent, closeTo(20, .001));
    expect(report.weights.last.changePercent, isNull);
  });

  test('native workbook includes category sheets and safe literal text', () {
    final a = animal('a', [
      Entry(
        id: '1',
        type: EntryType.visit,
        date: DateTime(2026, 12, 1),
        title: '=SUM(1,2) < &',
        notes: 'PRIVATE_NOTE',
      ),
      Entry(
        id: '2',
        type: EntryType.analysis,
        date: DateTime(2026, 12, 2),
        title: 'EXCLUDED_PDF',
        excludeFromPdf: true,
      ),
    ]);
    final report = PlusHealthReport.calculate([a], year: 2026, now: now);
    final zip = ZipDecoder().decodeBytes(
      HealthReportExport(report, includeNotes: false).xlsx(),
    );
    expect(zip.findFile('xl/workbook.xml'), isNotNull);
    final xml = zip.files
        .where((f) => f.name.endsWith('.xml'))
        .map((f) => utf8.decode(f.content))
        .join();
    expect(xml, contains('=SUM(1,2) &lt; &amp;'));
    expect(xml, contains('t="inlineStr"'));
    expect(xml, isNot(contains('<f>')));
    expect(xml, isNot(contains('PRIVATE_NOTE')));
    expect(xml, isNot(contains('OWNER_PRIVATE')));
    expect(xml, isNot(contains('VET_PHONE_PRIVATE')));
    expect(zip.findFile('xl/worksheets/sheet5.xml'), isNotNull);
    final pdfReport = PlusHealthReport.calculate(
      [a],
      year: 2026,
      now: now,
      forPdf: true,
    );
    expect(pdfReport.rows.map((r) => r.entry.id), ['1']);
  });
  test('PDF export produces a local document with filtered records', () async {
    final a = animal('a', [
      Entry(id: '1', type: EntryType.visit, date: DateTime(2026, 12, 1)),
      Entry(
        id: '2',
        type: EntryType.analysis,
        date: DateTime(2026, 12, 2),
        excludeFromPdf: true,
      ),
    ]);
    final report = PlusHealthReport.calculate(
      [a],
      year: 2026,
      now: now,
      forPdf: true,
    );
    final bytes = await HealthReportExport(report, includeNotes: false).pdf();
    expect(utf8.decode(bytes.take(5).toList()), '%PDF-');
    expect(bytes.length, greaterThan(1000));
  });
}

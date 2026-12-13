import 'dart:convert';
import 'dart:typed_data';

import 'l10n.dart';
import 'models.dart';

typedef HealthRow = ({Dog animal, Entry entry});

/// Read-only projection of existing health records. No clinical conclusions
/// or changes to reminders, treatments, records or owner details.
class PlusHealthReport {
  const PlusHealthReport._(this.rows, this.monthly, this.byType, this.due);
  final List<HealthRow> rows;
  final List<int> monthly;
  final Map<EntryType, int> byType;

  /// Active, recorded deadlines up to 30 calendar days from today, including past ones.
  final List<HealthRow> due;

  static List<int> years(Iterable<Dog> animals, DateTime now) => {
    now.year,
    for (final animal in animals)
      for (final entry in animal.entries) entry.date.year,
  }.toList()..sort((a, b) => b.compareTo(a));

  factory PlusHealthReport.calculate(
    Iterable<Dog> animals, {
    required int year,
    required DateTime now,
    EntryType? category,
  }) {
    final rows = <HealthRow>[];
    final due = <HealthRow>[];
    final monthly = List<int>.filled(12, 0);
    final counts = {for (final type in EntryType.values) type: 0};
    for (final animal in animals) {
      for (final entry in animal.entries) {
        if (category != null && entry.type != category) continue;
        final row = (animal: animal, entry: entry);
        if (entry.date.year == year) {
          rows.add(row);
          monthly[entry.date.month - 1]++;
          counts[entry.type] = counts[entry.type]! + 1;
        }
        final deadline = entry.nextDate;
        if (deadline == null || entry.renewed) continue;
        final days = calendarDaysBetween(now, deadline);
        if (days > 30) continue;
        // Match the existing overdue rule: past appointments are not
        // automatically marked as missed, and superseded legacy records
        // must not create duplicate overdue reminders.
        if (days < 0 &&
            (entry.isAppointment ||
                animal.entries.any(
                  (other) =>
                      other.id != entry.id &&
                      other.type == entry.type &&
                      other.title.toLowerCase() == entry.title.toLowerCase() &&
                      other.date.isAfter(entry.date),
                ))) {
          continue;
        }
        due.add(row);
      }
    }
    rows.sort((a, b) => b.entry.date.compareTo(a.entry.date));
    due.sort((a, b) => a.entry.nextDate!.compareTo(b.entry.nextDate!));
    return PlusHealthReport._(
      List.unmodifiable(rows),
      List.unmodifiable(monthly),
      Map.unmodifiable(counts),
      List.unmodifiable(due),
    );
  }

  int overdue(DateTime now) =>
      due.where((r) => calendarDaysBetween(now, r.entry.nextDate!) < 0).length;
  int today(DateTime now) =>
      due.where((r) => calendarDaysBetween(now, r.entry.nextDate!) == 0).length;
  int upcoming(DateTime now) =>
      due.where((r) => calendarDaysBetween(now, r.entry.nextDate!) > 0).length;

  /// UTF-8 BOM helps desktop Excel; locale-appropriate column separator.
  /// Neutralize potentially executable spreadsheet formulas in user text.
  Uint8List csv({required bool includeNotes, required String language}) {
    final separator = language == 'en' ? ',' : ';';
    String text(String value) {
      final unsafe =
          RegExp(r'^[\s\uFEFF]*[=+\-@]').hasMatch(value) ||
          value.startsWith('\t') ||
          value.startsWith('\r') ||
          value.startsWith('\n');
      final safe = unsafe ? "'$value" : value;
      return '"${safe.replaceAll('"', '""')}"';
    }

    String date(DateTime? date) => date == null ? '' : Entry.dayKey(date);
    final header = [
      l10n.msgAnimale,
      l10n.msgSpecie,
      l10n.msgTipo,
      l10n.msgData,
      l10n.msgNome,
      l10n.msgScadenza,
      l10n.msgFine,
      l10n.healthReportDose,
      l10n.msgPesoKg,
      if (includeNotes) l10n.msgNote,
    ];
    final output = StringBuffer('\uFEFF')
      ..writeln(header.map(text).join(separator));
    for (final row in rows) {
      final entry = row.entry;
      final weight =
          entry.type == EntryType.weight && entry.value?.isFinite == true
          ? entry.value!.toString()
          : '';
      output.writeln(
        [
          text(row.animal.displayName),
          text(row.animal.type.label),
          text(entry.type.label),
          text(date(entry.date)),
          text(entry.displayTitle),
          text(date(entry.renewed ? null : entry.nextDate)),
          text(date(entry.endDate)),
          text(entry.dosage),
          weight.isEmpty
              ? ''
              : (separator == ';' ? weight.replaceAll('.', ',') : weight),
          if (includeNotes) text(entry.notes),
        ].join(separator),
      );
    }
    return Uint8List.fromList(utf8.encode(output.toString()));
  }
}

import 'dart:convert';
import 'dart:typed_data';

import 'l10n.dart';
import 'models.dart';
import 'regional_formats.dart';

typedef HealthRow = ({Dog animal, Entry entry});

class HealthWeightTrend {
  const HealthWeightTrend(this.animal, this.points);
  final Dog animal;
  final List<Entry> points;
  double get first => points.first.value!;
  double get last => points.last.value!;
  double get minimum =>
      points.map((e) => e.value!).reduce((a, b) => a < b ? a : b);
  double get maximum =>
      points.map((e) => e.value!).reduce((a, b) => a > b ? a : b);
  double? get changePercent =>
      points.length < 2 ? null : (last - first) / first * 100;
}

/// Read-only projection of existing health records. No clinical conclusions
/// or changes to reminders, treatments, records or owner details.
class PlusHealthReport {
  const PlusHealthReport._(
    this.rows,
    this.monthly,
    this.byType,
    this.due,
    this.start,
    this.end,
    this.asOf,
    this.previousMonthly,
    this.previousByType,
    this.activeTherapies,
    this.scheduledDays,
    this.confirmedDays,
    this.weights,
  );
  final List<HealthRow> rows;
  final List<int> monthly;
  final Map<EntryType, int> byType;
  final DateTime start, end, asOf;
  final List<int> previousMonthly;
  final Map<EntryType, int> previousByType;
  final int activeTherapies, scheduledDays, confirmedDays;
  final List<HealthWeightTrend> weights;
  int get previousTotal => previousMonthly.fold(0, (sum, count) => sum + count);
  int get unconfirmedDays => scheduledDays - confirmedDays;
  double? get adherence =>
      scheduledDays == 0 ? null : confirmedDays / scheduledDays;

  int dueWithin(DateTime now, int days) => due.where((r) {
    final distance = calendarDaysBetween(now, r.entry.nextDate!);
    return distance > 0 && distance <= days;
  }).length;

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
    DateTime? from,
    DateTime? to,
    bool forPdf = false,
  }) {
    final yearStart = DateTime(year);
    final yearEnd = DateTime(year, 12, 31);
    DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
    DateTime bounded(DateTime? d, DateTime fallback) {
      if (d == null) return fallback;
      final day = dateOnly(d);
      return day.isBefore(yearStart)
          ? yearStart
          : day.isAfter(yearEnd)
          ? yearEnd
          : day;
    }

    final start = bounded(from, yearStart);
    final end = bounded(to, yearEnd);
    if (end.isBefore(start)) throw ArgumentError('Invalid report period');
    DateTime lastYear(DateTime d) {
      final maxDay = DateTime(d.year - 1, d.month + 1, 0).day;
      return DateTime(d.year - 1, d.month, d.day.clamp(1, maxDay));
    }

    final previousStart = lastYear(start);
    final previousEnd = lastYear(end);
    bool inPeriod(DateTime date, DateTime lo, DateTime hi) {
      final day = dateOnly(date);
      return !day.isBefore(lo) && !day.isAfter(hi);
    }

    final previousMonthly = List<int>.filled(12, 0);
    final previousCounts = {for (final t in EntryType.values) t: 0};
    final weights = <HealthWeightTrend>[];
    int activeTherapies = 0, scheduledDays = 0, confirmedDays = 0;
    final today = dateOnly(now);
    final rows = <HealthRow>[];
    final due = <HealthRow>[];
    final monthly = List<int>.filled(12, 0);
    final counts = {for (final type in EntryType.values) type: 0};
    for (final animal in animals) {
      final points = <Entry>[];
      for (final entry in animal.entries) {
        if (forPdf && entry.excludeFromPdf) continue;
        if (category != null && entry.type != category) continue;
        final row = (animal: animal, entry: entry);
        if (inPeriod(entry.date, previousStart, previousEnd)) {
          previousMonthly[entry.date.month - 1]++;
          previousCounts[entry.type] = previousCounts[entry.type]! + 1;
        }
        if (inPeriod(entry.date, start, end)) {
          rows.add(row);
          monthly[entry.date.month - 1]++;
          counts[entry.type] = counts[entry.type]! + 1;
          if (entry.type == EntryType.weight &&
              entry.value != null &&
              entry.value!.isFinite &&
              entry.value! > 0) {
            points.add(entry);
          }
        }
        if (entry.type == EntryType.therapy) {
          final therapyStart = dateOnly(entry.date);
          DateTime? therapyEnd = entry.endDate == null
              ? null
              : dateOnly(entry.endDate!);
          if (!entry.renewed &&
              !therapyStart.isAfter(today) &&
              (therapyEnd == null || !therapyEnd.isBefore(today))) {
            activeTherapies++;
          }
          // A superseded therapy may only be counted until its known successor.
          if (entry.renewed) {
            final successor = animal.entries
                .where((e) => e.id == entry.renewedById)
                .firstOrNull;
            if (successor != null) {
              final stop = DateTime(
                successor.date.year,
                successor.date.month,
                successor.date.day - 1,
              );
              if (therapyEnd == null || stop.isBefore(therapyEnd)) {
                therapyEnd = stop;
              }
            }
          }
          if ((!entry.renewed ||
                  animal.entries.any((e) => e.id == entry.renewedById)) &&
              entry.reminders.isNotEmpty) {
            final first = therapyStart.isAfter(start) ? therapyStart : start;
            var last = end.isBefore(today) ? end : today;
            if (therapyEnd != null && therapyEnd.isBefore(last)) {
              last = therapyEnd;
            }
            final done = entry.doneDays.toSet();
            for (
              var day = first;
              !day.isAfter(last);
              day = DateTime(day.year, day.month, day.day + 1)
            ) {
              final elapsed = calendarDaysBetween(therapyStart, day);
              if (!entry.reminders.any(
                (r) => elapsed % r.everyDays.clamp(1, 3650) == 0,
              )) {
                continue;
              }
              scheduledDays++;
              if (done.contains(Entry.dayKey(day))) confirmedDays++;
            }
          }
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
      if (points.isNotEmpty) {
        points.sort((a, b) => a.date.compareTo(b.date));
        weights.add(HealthWeightTrend(animal, List.unmodifiable(points)));
      }
    }
    rows.sort((a, b) => b.entry.date.compareTo(a.entry.date));
    due.sort((a, b) => a.entry.nextDate!.compareTo(b.entry.nextDate!));
    return PlusHealthReport._(
      List.unmodifiable(rows),
      List.unmodifiable(monthly),
      Map.unmodifiable(counts),
      List.unmodifiable(due),
      start,
      end,
      today,
      List.unmodifiable(previousMonthly),
      Map.unmodifiable(previousCounts),
      activeTherapies,
      scheduledDays,
      confirmedDays,
      List.unmodifiable(weights),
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
      RegionalFormats.current.weightLabel,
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

/// Local journal records, distinct from clinical records and reminders.
enum JournalKind { note, meal }

class JournalRecord {
  const JournalRecord({
    required this.id,
    required this.kind,
    required this.date,
    required this.text,
    this.grams,
    this.notes = '',
  });

  final String id;
  final JournalKind kind;
  final DateTime date;
  final String text;
  final double? grams;
  final String notes;

  static const maxTextLength = 4000;
  static const maxFoodLength = 240;

  bool get isValid =>
      id.trim().isNotEmpty &&
      text.trim().isNotEmpty &&
      text.length <=
          (kind == JournalKind.meal ? maxFoodLength : maxTextLength) &&
      notes.length <= maxTextLength &&
      (kind == JournalKind.meal
          ? grams == null ||
                (grams!.isFinite && grams! > 0 && grams! <= 1000000)
          : grams == null);

  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kind.name,
    'date': date.toIso8601String(),
    'text': text,
    if (grams != null) 'grams': grams,
    if (notes.isNotEmpty) 'notes': notes,
  };

  static JournalRecord? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'], text = raw['text'], notes = raw['notes'] ?? '';
    final kind = JournalKind.values
        .where((k) => k.name == raw['kind'])
        .firstOrNull;
    final date = raw['date'] is String
        ? DateTime.tryParse(raw['date'] as String)
        : null;
    final grams = raw['grams'];
    if (id is! String ||
        text is! String ||
        notes is! String ||
        kind == null ||
        date == null ||
        (grams != null && grams is! num)) {
      return null;
    }
    final value = JournalRecord(
      id: id,
      kind: kind,
      date: date,
      text: text,
      grams: (grams as num?)?.toDouble(),
      notes: notes,
    );
    return value.isValid ? value : null;
  }

  static List<JournalRecord> readList(Object? raw) {
    if (raw is! List) return [];
    final seen = <String>{};
    return [
      for (final item in raw)
        if (fromJson(item) case final record?)
          if (seen.add(record.id)) record,
    ];
  }
}

/// Recorded food quantities, never a recommendation or nutritional estimate.
/// Missing quantities are counted separately rather than assumed to be zero.
class JournalMealSummary {
  const JournalMealSummary(this.count, this.measuredCount, this.grams);
  final int count;
  final int measuredCount;
  final double grams;

  factory JournalMealSummary.forDay(
    Iterable<JournalRecord> entries,
    DateTime day,
  ) {
    var count = 0, measured = 0;
    var total = 0.0;
    for (final entry in entries) {
      if (entry.kind != JournalKind.meal ||
          entry.date.year != day.year ||
          entry.date.month != day.month ||
          entry.date.day != day.day) {
        continue;
      }
      count++;
      if (entry.grams case final grams?) {
        measured++;
        total += grams;
      }
    }
    return JournalMealSummary(count, measured, total);
  }
}

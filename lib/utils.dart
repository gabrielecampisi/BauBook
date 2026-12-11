import 'package:material_ui/material_ui.dart';

import 'l10n.dart';
import 'models.dart';
import 'regional_formats.dart';

/// Uses the generated ARB DateTime formatter and active app locale.
String fmtDate(DateTime d) => l10n.localizedDate(d);

String fmtCost(Entry e) =>
    formatMoney(e.cost ?? 0, RegionalFormats.current.currency);

Map<String, double> expenseTotals(Iterable<Entry> entries) {
  final totals = <String, double>{};
  for (final e in entries) {
    if (e.cost == null || e.cost! <= 0) continue;
    totals.update(
      RegionalFormats.current.currency,
      (v) => v + e.cost!,
      ifAbsent: () => e.cost!,
    );
  }
  return totals;
}

const parasiteKinds = [
  'Spot-On',
  'Collare',
  'Pasticca',
  'Spray',
  'Shampoo',
  'Iniezione',
  'Altro',
];

/// Link wa.me dal numero; senza prefisso internazionale assume l'Italia (+39).
Uri? whatsappUri(String phone) {
  var digits = phone.replaceAll(RegExp(r'[^\d+]'), '');
  if (digits.startsWith('+')) {
    digits = digits.substring(1);
  } else if (digits.startsWith('00')) {
    digits = digits.substring(2);
  } else if (digits.isNotEmpty) {
    digits = '39$digits';
  }
  return digits.length < 8 ? null : Uri.parse('https://wa.me/$digits');
}

DateTime addMonths(DateTime d, int months) {
  final total = d.year * 12 + (d.month - 1) + months;
  final y = total ~/ 12, m = total % 12 + 1;
  final last = DateTime(y, m + 1, 0).day;
  return DateTime(y, m, d.day > last ? last : d.day);
}

/// Intervallo di ripetizione di una voce ricorrente, in mesi.
int? entryRepeatMonths(Entry e) =>
    (e.repeatMonths != null && e.repeatMonths! > 0)
    ? e.repeatMonths
    : switch (e.type) {
        EntryType.vaccine => 12,
        EntryType.deworming => 3,
        EntryType.parasite => defaultRepeatMonths(e.kind),
        _ => null,
      };

/// Intervallo di ripetizione tipico per tipo di antiparassitario (mesi).
int defaultRepeatMonths(String kind) => switch (kind) {
  'Collare' => 6,
  'Iniezione' => 6,
  'Pasticca' => 3,
  _ => 1,
};

String icsForEntry(String dogName, String what, DateTime day) {
  String two(int n) => n.toString().padLeft(2, '0');
  String ymd(DateTime d) => '${d.year}${two(d.month)}${two(d.day)}';
  final end = DateTime(day.year, day.month, day.day + 1);
  String escape(String text) => text
      .replaceAll(r'\', r'\\')
      .replaceAll('\r\n', r'\n')
      .replaceAll('\n', r'\n')
      .replaceAll('\r', r'\n')
      .replaceAll(';', r'\;')
      .replaceAll(',', r'\,');
  final description = escape('$dogName: $what');
  return 'BEGIN:VCALENDAR\r\nVERSION:2.0\r\nPRODID:-//BauBook//IT\r\n'
      'BEGIN:VEVENT\r\nUID:${day.microsecondsSinceEpoch}-${what.hashCode}@baubook\r\n'
      'DTSTAMP:${ymd(DateTime.now())}T000000Z\r\nDTSTART;VALUE=DATE:${ymd(day)}\r\nDTEND;VALUE=DATE:${ymd(end)}\r\n'
      'SUMMARY:$description\r\n'
      'BEGIN:VALARM\r\nTRIGGER:-P1D\r\nACTION:DISPLAY\r\nDESCRIPTION:$description\r\nEND:VALARM\r\n'
      'END:VEVENT\r\nEND:VCALENDAR\r\n';
}

DateTime addOneYear(DateTime d) {
  // 29 febbraio -> 28 febbraio dell'anno successivo
  final isLeapDay = d.month == 2 && d.day == 29;
  return DateTime(d.year + 1, d.month, isLeapDay ? 28 : d.day);
}

class DateField extends StatelessWidget {
  final String label;
  final DateTime? value;
  final ValueChanged<DateTime> onChanged;
  final DateTime? firstDate;
  final DateTime? lastDate;
  final VoidCallback? onClear;

  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.firstDate,
    this.lastDate,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () async {
        final first = firstDate ?? DateTime(1990);
        final last = lastDate ?? DateTime(2100);
        final original = value ?? DateTime.now();
        final initial = original.isBefore(first)
            ? first
            : (original.isAfter(last) ? last : original);
        final d = await showDatePicker(
          context: context,
          initialDate: initial,
          firstDate: first,
          lastDate: last,
        );
        if (d != null && context.mounted) onChanged(d);
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: tr(label),
          prefixIcon: const Icon(Icons.calendar_today_outlined),
          suffixIcon: onClear != null && value != null
              ? IconButton(icon: const Icon(Icons.clear), onPressed: onClear)
              : null,
        ),
        child: Text(value == null ? l10n.msgSeleziona : fmtDate(value!)),
      ),
    );
  }
}

/// Rilascia i controller di un dialog dopo la sua animazione di chiusura.
void disposeLater(Iterable<ChangeNotifier> controllers) {
  Future.delayed(const Duration(milliseconds: 500), () {
    for (final c in controllers) {
      c.dispose();
    }
  });
}

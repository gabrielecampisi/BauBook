import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'l10n.dart';
import 'models.dart';
import 'pet_sitter_plan.dart';
import 'pdf_footer.dart';
import 'utils.dart';

typedef SitterSection = ({String title, String text});

/// An explicit, immutable export snapshot. Only selected fields are copied.
class PetSitterReport {
  const PetSitterReport._(this.title, this.date, this.sections);
  final String title;
  final String date;
  final List<SitterSection> sections;

  factory PetSitterReport.build(Dog animal, PetSitterPlan plan, DateTime now) {
    final sections = <SitterSection>[];
    void add(String title, Iterable<String> lines) {
      final text = lines
          .map((line) => line.trim())
          .where((line) => line.isNotEmpty)
          .join('\n');
      if (text.isNotEmpty) sections.add((title: title, text: text));
    }

    String field(String label, String value) =>
        value.trim().isEmpty ? '' : '$label: ${value.trim()}';
    add(l10n.plusExpenseAnimal, [
      field(l10n.msgNome, animal.displayName),
      field(l10n.msgSpecie, animal.type.label),
      field(l10n.msgRazza, animal.breed),
    ]);
    add(l10n.sitterFeeding, [plan.feeding]);
    add(l10n.sitterRoutine, [plan.routine]);
    add(l10n.sitterCare, [plan.care]);
    add(l10n.sitterEmergency, [plan.emergency]);
    if (plan.includeOwner) {
      add(l10n.msgProprietario, [
        field(l10n.msgNome, animal.ownerName),
        field(l10n.msgTelefono, animal.ownerPhone),
      ]);
    }
    if (plan.includeVet) {
      add(l10n.msgVeterinario, [
        field(l10n.msgNome, animal.vetName),
        field(l10n.msgTelefonoFisso, animal.vetPhone),
        field(l10n.msgTelefonoMobile, animal.vetMobile),
        animal.vetAddress,
      ]);
    }
    if (plan.includeHealth) {
      add(l10n.msgAllergieEMalattieCroniche, [
        field(l10n.msgAllergie, animal.allergies),
        field(l10n.msgPatologie, animal.conditions),
      ]);
    }
    if (plan.includeTherapies) {
      final active =
          animal.entries
              .where(
                (e) =>
                    e.type == EntryType.therapy &&
                    !e.renewed &&
                    calendarDaysBetween(e.date, now) >= 0 &&
                    (e.endDate == null ||
                        calendarDaysBetween(now, e.endDate!) >= 0),
              )
              .toList()
            ..sort((a, b) => a.date.compareTo(b.date));
      if (active.isNotEmpty) {
        add(l10n.sitterTherapies, [
          l10n.sitterTherapyNotice,
          for (final e in active) ...[
            e.displayTitle,
            field(l10n.healthReportDose, e.dosage),
            field(l10n.msgInizioTerapia, fmtDate(e.date)),
            if (e.endDate != null)
              field(l10n.msgFineTerapia, fmtDate(e.endDate!)),
            for (final reminder in e.reminders)
              '${l10n.msgOgniNGiorni(reminder.everyDays.toString())} · ${reminder.hour.toString().padLeft(2, '0')}:${reminder.minute.toString().padLeft(2, '0')}',
          ],
        ]);
      } else {
        add(l10n.sitterTherapies, [l10n.sitterNoTherapies]);
      }
    }
    return PetSitterReport._(
      l10n.sitterTitle,
      fmtDate(now),
      List.unmodifiable(sections),
    );
  }

  String get text => [
    title,
    date,
    for (final s in sections) '${s.title}\n${s.text}',
  ].join('\n\n');

  // Small text chunks let MultiPage break even very long free-form instructions
  // without hiding or clipping sections. No network font loading.
  static Iterable<String> _chunks(String text) sync* {
    for (final line in text.split('\n')) {
      final chars = line.runes.toList();
      if (chars.isEmpty) {
        yield ' ';
        continue;
      }
      for (var offset = 0; offset < chars.length;) {
        var end = (offset + 350).clamp(0, chars.length);
        if (end < chars.length) {
          final space = chars.lastIndexOf(32, end - 1);
          if (space > offset + 100) end = space + 1;
        }
        yield String.fromCharCodes(chars.sublist(offset, end));
        offset = end;
      }
    }
  }

  Future<Uint8List> pdf() async {
    final logoData = await rootBundle.load('assets/logo_baubook.png');
    final logo = pw.MemoryImage(
      logoData.buffer.asUint8List(
        logoData.offsetInBytes,
        logoData.lengthInBytes,
      ),
    );
    final regular = pw.Font.ttf(
      await rootBundle.load('assets/fonts/Baloo2-Regular.ttf'),
    );
    final bold = pw.Font.ttf(
      await rootBundle.load('assets/fonts/Baloo2-Bold.ttf'),
    );
    final doc = pw.Document(
      title: title,
      theme: pw.ThemeData.withFont(base: regular, bold: bold),
    );
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        maxPages: 100,
        header: (_) => pw.Text(
          'BauBook',
          style: pw.TextStyle(
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.blueGrey700,
          ),
        ),
        footer: (ctx) => bauBookPdfFooter(
          logo,
          pageNumber: '${ctx.pageNumber} / ${ctx.pagesCount}',
        ),
        build: (_) => [
          pw.SizedBox(height: 12),
          pw.Text(
            title,
            style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold),
          ),
          pw.Text(date),
          for (final section in sections) ...[
            pw.SizedBox(height: 12),
            pw.Container(
              color: PdfColors.blueGrey100,
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 5,
              ),
              width: double.infinity,
              child: pw.Text(
                section.title,
                style: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ),
            pw.SizedBox(height: 5),
            for (final line in _chunks(section.text))
              pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 3),
                child: pw.Text(line, style: const pw.TextStyle(fontSize: 11)),
              ),
          ],
        ],
      ),
    );
    return doc.save();
  }
}

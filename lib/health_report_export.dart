import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'l10n.dart';
import 'models.dart';
import 'pdf_footer.dart';
import 'plus_health_report.dart';
import 'regional_formats.dart';
import 'utils.dart';

/// Local exports: never include owner contacts, attachment paths or files.
class HealthReportExport {
  const HealthReportExport(this.report, {required this.includeNotes});
  final PlusHealthReport report;
  final bool includeNotes;

  List<String> get headers => [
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

  List<Object> record(HealthRow row) {
    final e = row.entry;
    String date(DateTime? d) => d == null ? '' : Entry.dayKey(d);
    return [
      row.animal.displayName,
      row.animal.type.label,
      e.type.label,
      date(e.date),
      e.displayTitle,
      date(e.renewed ? null : e.nextDate),
      date(e.endDate),
      e.dosage,
      if (e.type == EntryType.weight && e.value?.isFinite == true)
        e.value!
      else
        '',
      if (includeNotes) e.notes,
    ];
  }

  List<List<Object>> get metrics => [
    [
      l10n.healthReportDateRange,
      '${fmtDate(report.start)} – ${fmtDate(report.end)}',
    ],
    [l10n.healthReportRecords, report.rows.length],
    [l10n.healthReportPreviousPeriod, report.previousTotal],
    [l10n.healthReportActiveTherapies, report.activeTherapies],
    [l10n.healthReportTherapyDays, report.scheduledDays],
    [l10n.healthReportConfirmedDays, report.confirmedDays],
    [l10n.healthReportUnconfirmedDays, report.unconfirmedDays],
    [l10n.healthReportAdherenceNote],
    if (report.adherence != null)
      [
        l10n.healthReportConfirmedDays,
        NumberFormat.percentPattern(L10n.code).format(report.adherence),
      ],
    [l10n.healthReportCurrentScope],
    [l10n.healthReportOverdue, report.overdue(report.asOf)],
    [l10n.healthReportToday, report.today(report.asOf)],
    [l10n.healthReportNext7, report.dueWithin(report.asOf, 7)],
    [l10n.healthReportNext15, report.dueWithin(report.asOf, 15)],
    [l10n.healthReportUpcoming, report.upcoming(report.asOf)],
  ];

  List<List<Object>> get summary => [
    ...metrics,
    [l10n.msgTipo, '${report.start.year}', '${report.start.year - 1}'],
    for (final t in EntryType.values)
      [t.label, report.byType[t]!, report.previousByType[t]!],
  ];

  /// Minimal native OOXML workbook using the ZIP package already used by BauBook.
  /// User text is always an inline string, never an Excel formula.
  Uint8List xlsx() {
    final sheets = <(String, List<List<Object>>)>[
      (l10n.msgRiepilogo, summary),
      (
        l10n.healthReportMonthly,
        [
          [l10n.msgData, '${report.start.year}', '${report.start.year - 1}'],
          for (var m = 0; m < 12; m++)
            [
              DateFormat.MMMM(L10n.code)
                  .format(DateTime(report.start.year, m + 1)),
              report.monthly[m],
              report.previousMonthly[m],
            ],
        ],
      ),
      (
        l10n.healthReportDeadlines,
        [headers, for (final row in report.due) record(row)],
      ),
      for (final type in EntryType.values)
        if (report.rows.any((r) => r.entry.type == type))
          (
            type.label,
            [
              headers,
              for (final row in report.rows.where((r) => r.entry.type == type))
                record(row),
            ],
          ),
    ];
    final zip = Archive();
    void add(String name, String body) {
      final bytes = utf8.encode(
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>$body',
      );
      zip.addFile(ArchiveFile(name, bytes.length, bytes));
    }

    const ns = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
    const rel =
        'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
    const pkg = 'http://schemas.openxmlformats.org/package/2006/relationships';
    String xml(String s) => s
        .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'), '')
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
    String sheetName(int i, String name) {
      final clean = name.replaceAll(RegExp(r'[\[\]:*?/\\]'), ' ').trim();
      // Prefix ensures uniqueness even after localization and truncation.
      final full = '${i + 1} $clean';
      final runes = full.runes.toList();
      return String.fromCharCodes(runes.take(31));
    }

    add(
      '[Content_Types].xml',
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
          '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
          '<Default Extension="xml" ContentType="application/xml"/>'
          '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
          '${[for (var i = 1; i <= sheets.length; i++) '<Override PartName="/xl/worksheets/sheet$i.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'].join()}'
          '</Types>',
    );
    add(
      '_rels/.rels',
      '<Relationships xmlns="$pkg"><Relationship Id="rId1" Type="$rel/officeDocument" Target="xl/workbook.xml"/></Relationships>',
    );
    add(
      'xl/workbook.xml',
      '<workbook xmlns="$ns" xmlns:r="$rel"><sheets>'
          '${[for (var i = 0; i < sheets.length; i++) '<sheet name="${xml(sheetName(i, sheets[i].$1))}" sheetId="${i + 1}" r:id="rId${i + 1}"/>'].join()}'
          '</sheets></workbook>',
    );
    add(
      'xl/_rels/workbook.xml.rels',
      '<Relationships xmlns="$pkg">'
          '${[for (var i = 1; i <= sheets.length; i++) '<Relationship Id="rId$i" Type="$rel/worksheet" Target="worksheets/sheet$i.xml"/>'].join()}'
          '</Relationships>',
    );
    for (var i = 0; i < sheets.length; i++) {
      final rows = sheets[i].$2;
      final body = StringBuffer(
        '<worksheet xmlns="$ns"><cols><col min="1" max="3" width="27" customWidth="1"/><col min="4" max="10" width="23" customWidth="1"/></cols><sheetData>',
      );
      for (var r = 0; r < rows.length; r++) {
        body.write('<row r="${r + 1}">');
        for (var c = 0; c < rows[r].length; c++) {
          final value = rows[r][c];
          final address = '${String.fromCharCode(65 + c)}${r + 1}';
          if (value is num && value.isFinite) {
            body.write('<c r="$address"><v>$value</v></c>');
          } else {
            body.write(
              '<c r="$address" t="inlineStr"><is><t xml:space="preserve">${xml(value.toString())}</t></is></c>',
            );
          }
        }
        body.write('</row>');
      }
      body.write('</sheetData></worksheet>');
      add('xl/worksheets/sheet${i + 1}.xml', body.toString());
    }
    return Uint8List.fromList(ZipEncoder().encode(zip));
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
      title: l10n.healthReportTitle,
      theme: pw.ThemeData.withFont(base: regular, bold: bold),
    );
    pw.Widget heading(String text) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 12, bottom: 5),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: 15,
          fontWeight: pw.FontWeight.bold,
          color: PdfColors.blueGrey800,
        ),
      ),
    );
    final max = [
      ...report.monthly,
      ...report.previousMonthly,
    ].fold<int>(1, (a, b) => a > b ? a : b);
    pw.Widget bar(int n, PdfColor color) =>
        pw.Container(width: 210 * n / max, height: 6, color: color);
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        maxPages: 500,
        footer: (ctx) => bauBookPdfFooter(
          logo,
          pageNumber: '${ctx.pageNumber} / ${ctx.pagesCount}',
        ),
        build: (_) => [
          pw.Text(
            l10n.healthReportTitle,
            style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold),
          ),
          for (final row in metrics)
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 3),
              child: pw.Text(
                row.join(': '),
                style: const pw.TextStyle(fontSize: 10),
              ),
            ),
          heading(l10n.healthReportComparison),
          pw.TableHelper.fromTextArray(
            headers: [
              l10n.msgTipo,
              '${report.start.year}',
              '${report.start.year - 1}',
            ],
            data: [
              for (final t in EntryType.values)
                [t.label, '${report.byType[t]}', '${report.previousByType[t]}'],
            ],
            headerDecoration: const pw.BoxDecoration(color: PdfColors.blue100),
            cellStyle: const pw.TextStyle(fontSize: 10),
          ),
          heading(l10n.healthReportMonthly),
          pw.Text(
            '${report.start.year} • ${report.start.year - 1}',
            style: const pw.TextStyle(fontSize: 10),
          ),
          for (var m = 0; m < 12; m++)
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 3),
              child: pw.Row(
                children: [
                  pw.SizedBox(
                    width: 88,
                    child: pw.Text(
                      DateFormat.MMMM(L10n.code)
                          .format(DateTime(report.start.year, m + 1)),
                      style: const pw.TextStyle(fontSize: 9),
                    ),
                  ),
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        bar(report.monthly[m], PdfColors.blue700),
                        pw.SizedBox(height: 2),
                        bar(report.previousMonthly[m], PdfColors.blueGrey300),
                      ],
                    ),
                  ),
                  pw.Text(
                    '${report.monthly[m]} / ${report.previousMonthly[m]}',
                    style: const pw.TextStyle(fontSize: 10),
                  ),
                ],
              ),
            ),
          if (report.weights.isNotEmpty) ...[
            heading(
              l10n.regionalWeightChart(RegionalFormats.current.weight.symbol),
            ),
            for (final trend in report.weights) ...[
              pw.Text(
                '${trend.animal.displayName} · ${l10n.healthReportWeightMin}: ${RegionalFormats.current.weightText(trend.minimum)} · ${l10n.healthReportWeightMax}: ${RegionalFormats.current.weightText(trend.maximum)} · ${l10n.msgUltimoPeso}: ${RegionalFormats.current.weightText(trend.last)}',
                style: const pw.TextStyle(fontSize: 10),
              ),
              if (trend.changePercent != null)
                pw.Text(
                  '${l10n.healthReportWeightChange}: ${NumberFormat.decimalPercentPattern(locale: L10n.code, decimalDigits: 1).format(trend.changePercent! / 100)}',
                  style: const pw.TextStyle(fontSize: 10),
                ),
              if (trend.points.length > 1) _weightChart(trend),
            ],
          ],
          heading(l10n.healthReportDeadlines),
          for (final row in report.due)
            pw.Text(
              '${fmtDate(row.entry.nextDate!)} · ${row.animal.displayName} · ${row.entry.displayTitle}',
              style: const pw.TextStyle(fontSize: 10),
            ),
          if (report.due.isEmpty) pw.Text(l10n.healthReportNoDeadlines),
          heading(l10n.healthReportTimeline),
          for (final row in report.rows) ...[
            pw.Divider(color: PdfColors.grey300),
            for (final line in [
              '${fmtDate(row.entry.date)} · ${row.animal.displayName} · ${row.entry.type.label}',
              row.entry.displayTitle,
              if (row.entry.dosage.isNotEmpty)
                '${l10n.healthReportDose}: ${row.entry.dosage}',
              if (row.entry.type == EntryType.weight &&
                  row.entry.value?.isFinite == true)
                RegionalFormats.current.weightText(row.entry.value!),
              if (includeNotes && row.entry.notes.isNotEmpty) row.entry.notes,
            ])
              for (final chunk in _chunks(line))
                pw.Text(chunk, style: const pw.TextStyle(fontSize: 10)),
          ],
        ],
      ),
    );
    return doc.save();
  }

  pw.Widget _weightChart(HealthWeightTrend trend) {
    final points = trend.points;
    final step = (points.length / 5).ceil();
    final min = trend.minimum.floorToDouble();
    final max = trend.maximum.ceilToDouble() + 1;
    final formats = RegionalFormats.current;
    return pw.SizedBox(
      height: 140,
      child: pw.Chart(
        grid: pw.CartesianGrid(
          xAxis: pw.FixedAxis.fromStrings(
            [
              for (var i = 0; i < points.length; i++)
                if (i % step == 0 || i == points.length - 1)
                  fmtDate(points[i].date)
                else
                  '',
            ],
            marginStart: 20,
            marginEnd: 20,
            textStyle: const pw.TextStyle(fontSize: 8),
          ),
          yAxis: pw.FixedAxis(
            [min, (min + max) / 2, max],
            format: (v) => formats.weightText(v.toDouble()),
            textStyle: const pw.TextStyle(fontSize: 8),
          ),
        ),
        datasets: [
          pw.LineDataSet(
            drawSurface: false,
            isCurved: false,
            color: PdfColors.blue700,
            pointColor: PdfColors.blue700,
            drawPoints: true,
            data: [
              for (var i = 0; i < points.length; i++)
                pw.PointChartValue(i.toDouble(), points[i].value!),
            ],
          ),
        ],
      ),
    );
  }

  static Iterable<String> _chunks(String text) sync* {
    final chars = text.runes.toList();
    for (var i = 0; i < chars.length; i += 250) {
      yield String.fromCharCodes(chars.skip(i).take(250));
    }
  }
}

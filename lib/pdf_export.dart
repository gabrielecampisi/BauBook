import 'pdf_sections.dart';
import 'pdf_footer.dart';

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show rootBundle;
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'app_files.dart';
import 'models.dart';
import 'screens/qr_screen.dart' show emergencyText, emergencyQrCode;
import 'utils.dart';
import 'regional_formats.dart';
import 'l10n.dart';

const _accent = PdfColor.fromInt(0xFF5B50D6);
const _head = PdfColor.fromInt(0xFFECECF9);
const _line = PdfColor.fromInt(0xFFC9C7DC);
const _ink = PdfColor.fromInt(0xFF1E1B2E);
const _gray = PdfColor.fromInt(0xFF5A5870);

pw.Widget _h(String t) => pw.Padding(
  padding: const pw.EdgeInsets.only(top: 16, bottom: 7),
  child: pw.Row(
    children: [
      pw.Container(width: 3.5, height: 14, color: _accent),
      pw.SizedBox(width: 7),
      pw.Text(
        tr(t),
        style: pw.TextStyle(
          fontSize: 12,
          fontWeight: pw.FontWeight.bold,
          color: _ink,
        ),
      ),
    ],
  ),
);

pw.Widget _field(String label, String value) => pw.Column(
  crossAxisAlignment: pw.CrossAxisAlignment.start,
  children: [
    pw.Text(tr(label), style: const pw.TextStyle(fontSize: 7.5, color: _gray)),
    pw.Container(
      width: double.infinity,
      height: 22,
      alignment: pw.Alignment.bottomLeft,
      padding: const pw.EdgeInsets.only(bottom: 3),
      decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: _line)),
      ),
      child: pw.Text(
        value,
        style: const pw.TextStyle(fontSize: 10, color: _ink),
      ),
    ),
  ],
);

pw.Widget _pair(String l1, String v1, String l2, String v2) => pw.Padding(
  padding: const pw.EdgeInsets.only(bottom: 6),
  child: pw.Row(
    children: [
      pw.Expanded(child: _field(l1, v1)),
      pw.SizedBox(width: 22),
      pw.Expanded(child: _field(l2, v2)),
    ],
  ),
);

pw.Widget _box(String label, String value) => pw.Column(
  crossAxisAlignment: pw.CrossAxisAlignment.start,
  children: [
    pw.Text(
      tr(label),
      style: pw.TextStyle(
        fontSize: 8,
        fontWeight: pw.FontWeight.bold,
        color: _ink,
      ),
    ),
    pw.SizedBox(height: 4),
    pw.Container(
      width: double.infinity,
      constraints: const pw.BoxConstraints(minHeight: 70),
      padding: const pw.EdgeInsets.all(7),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: _line, width: .7),
      ),
      child: pw.Text(
        value,
        style: const pw.TextStyle(fontSize: 10, color: _ink),
      ),
    ),
  ],
);

pw.Widget _table(
  List<String> headers,
  List<List<String>> rows, {
  Map<int, pw.TableColumnWidth>? widths,
}) {
  if (rows.isEmpty) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: _line, width: .5),
      ),
      child: pw.Text(
        l10n.msgNessunDatoRegistrato,
        style: pw.TextStyle(fontSize: 9, color: _gray),
      ),
    );
  }
  return pw.TableHelper.fromTextArray(
    headers: [for (final h in headers) tr(h)],
    data: rows,
    columnWidths: widths,
    border: pw.TableBorder.all(color: _line, width: .5),
    headerDecoration: const pw.BoxDecoration(color: _head),
    headerStyle: pw.TextStyle(
      fontSize: 8.5,
      fontWeight: pw.FontWeight.bold,
      color: _ink,
    ),
    cellStyle: const pw.TextStyle(fontSize: 9, color: _ink),
    cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 5),
    cellAlignment: pw.Alignment.centerLeft,
    headerAlignment: pw.Alignment.centerLeft,
  );
}

Future<pw.ImageProvider?> _image(String? path) async {
  if (path == null || _pdfRe.hasMatch(path)) return null;
  try {
    final bytes = await readAppFileBytes(path);
    return bytes == null || bytes.isEmpty ? null : pw.MemoryImage(bytes);
  } catch (_) {
    return null;
  }
}

final _pdfRe = RegExp(r'\.pdf$', caseSensitive: false);

/// Pagine di un allegato PDF, rasterizzate in immagini per essere incluse nel libretto.
Future<List<pw.MemoryImage>> _pdfPages(String? path) async {
  if (kIsWeb || path == null || !_pdfRe.hasMatch(path)) return const [];
  try {
    final bytes = readAppFileBytesSync(path);
    if (bytes == null) return const [];
    final pages = <pw.MemoryImage>[];
    await for (final raster in Printing.raster(bytes, dpi: 150)) {
      pages.add(pw.MemoryImage(await raster.toPng()));
    }
    return pages;
  } catch (_) {
    return const [];
  }
}

pw.Widget _weightChart(List<Entry> items) {
  final pts = items.reversed.toList();
  final step = (pts.length / 6).ceil();
  final labels = [
    for (var i = 0; i < pts.length; i++)
      (i % step == 0 || i == pts.length - 1) ? fmtDate(pts[i].date) : '',
  ];
  final formats = RegionalFormats.current;
  final ys = pts.map((e) => e.value ?? 0);
  final minY = ys.reduce((a, b) => a < b ? a : b).floorToDouble();
  final maxY = ys.reduce((a, b) => a > b ? a : b).ceilToDouble() + 1;
  final mid = (minY + maxY) / 2;
  return pw.SizedBox(
    height: 150,
    child: pw.Chart(
      grid: pw.CartesianGrid(
        xAxis: pw.FixedAxis.fromStrings(
          labels,
          marginStart: 20,
          marginEnd: 20,
          textStyle: const pw.TextStyle(fontSize: 8),
        ),
        yAxis: pw.FixedAxis(
          [minY, mid, maxY],
          format: (v) =>
              '${formats.number(v.toDouble(), decimals: 1)} ${formats.weight.symbol}',
          textStyle: const pw.TextStyle(fontSize: 8),
        ),
      ),
      datasets: [
        pw.LineDataSet(
          drawSurface: false,
          isCurved: false,
          color: _accent,
          pointColor: _accent,
          drawPoints: true,
          data: [
            for (var i = 0; i < pts.length; i++)
              pw.PointChartValue(i.toDouble(), pts[i].value ?? 0),
          ],
        ),
      ],
    ),
  );
}

// Reserve footer space on single attachment pages as well as MultiPage pages.
pw.Widget _withAttachmentFooter(pw.ImageProvider logo, pw.Widget content) =>
    pw.Column(
      children: [
        pw.Expanded(child: content),
        bauBookPdfFooter(logo),
      ],
    );

/// Genera il libretto sanitario in PDF, senza aprire o condividere il file.
Future<Uint8List> buildDogPdf(
  Dog dog, {
  Set<PdfSection> sections = PdfSection.all,
}) async {
  final qrText = emergencyText(
    dog,
    includeHealth: sections.contains(PdfSection.allergies),
    includeOwner: sections.contains(PdfSection.owner),
  );
  final qrCode = sections.contains(PdfSection.emergencyQr)
      ? emergencyQrCode(qrText)
      : null;
  const qrSize = 112.0;
  final qrQuietZone = qrCode == null
      ? 0.0
      : qrSize * 4 / (qrCode.moduleCount + 8);
  // Keep the regular body text in Helvetica and use the Pet Sitter font
  // for all bold text, headings and table headers.
  final titleFont = pw.Font.ttf(
    await rootBundle.load('assets/fonts/Baloo2-Bold.ttf'),
  );
  final regularFallback = pw.Font.ttf(
    await rootBundle.load('assets/fonts/Baloo2-Regular.ttf'),
  );
  final theme = pw.ThemeData.withFont(
    bold: titleFont,
    fontFallback: [regularFallback],
  );
  final title = l10n.pdfHealthRecordTitle(dog.displayName);
  final logoData = await rootBundle.load('assets/logo_baubook.png');
  final logo = pw.MemoryImage(
    logoData.buffer.asUint8List(logoData.offsetInBytes, logoData.lengthInBytes),
  );
  final doc = pw.Document(theme: theme, title: title);
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final photo = await _image(dog.photoPath);

  final sex = [
    if (dog.sex.isNotEmpty)
      displayKnownValue(dog.sex, const ['Maschio', 'Femmina']),
    if (sections.contains(PdfSection.surgery) &&
        (dog.sex.isNotEmpty || dog.neutered))
      tr(
        dog.neutered
            ? (dog.sex == 'Femmina' ? 'sterilizzata' : 'sterilizzato')
            : 'non sterilizzato',
      ),
  ].join(', ');
  final coat = [
    dog.coat,
    if (dog.tattoo.isNotEmpty) '${l10n.msgTatuaggio_f0fb81fd} ${dog.tattoo}',
  ].where((s) => s.isNotEmpty).join(', ');
  final conditions = [
    if (dog.conditions.isNotEmpty) dog.conditions,
    if (dog.bloodType.isNotEmpty)
      '${l10n.msgGruppoSanguigno}: ${displayKnownValue(dog.bloodType, bloodTypesFor(dog.type))}',
  ].join('\n');

  final therapies = dog.of(EntryType.therapy);
  bool ongoing(Entry t) => t.endDate == null || !t.endDate!.isBefore(today);
  List<String> therapyRow(Entry t) => [
    t.displayTitle,
    t.dosage,
    fmtDate(t.date),
    t.endDate == null ? '' : fmtDate(t.endDate!),
    t.notes,
  ];
  final therapyHeaders = [
    l10n.msgFarmaco,
    l10n.msgPosologia,
    l10n.msgDal,
    l10n.msgAl,
    l10n.msgNote,
  ];
  const therapyWidths = <int, pw.TableColumnWidth>{
    0: pw.FlexColumnWidth(2.2),
    1: pw.FlexColumnWidth(2.2),
    2: pw.FlexColumnWidth(1.2),
    3: pw.FlexColumnWidth(1.2),
    4: pw.FlexColumnWidth(2.6),
  };

  final weights = dog.of(EntryType.weight);
  final analyses = !sections.contains(PdfSection.analysis)
      ? <Entry>[]
      : dog.of(EntryType.analysis).where((e) => !e.excludeFromPdf).toList();

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(40, 36, 40, 36),
      footer: (_) => bauBookPdfFooter(logo),
      header: (ctx) {
        final page = pw.Text(
          l10n.msgPaginaNDiT('${ctx.pageNumber}', '${ctx.pagesCount}'),
          style: const pw.TextStyle(fontSize: 8, color: _gray),
        );
        if (ctx.pageNumber == 1) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Expanded(
                    child: pw.Text(
                      title,
                      style: pw.TextStyle(
                        font: titleFont,
                        fontSize: 24,
                        color: _ink,
                      ),
                    ),
                  ),
                  pw.SizedBox(width: 12),
                  page,
                ],
              ),
              pw.SizedBox(height: 6),
              pw.Container(width: 34, height: 3, color: _accent),
            ],
          );
        }
        return pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 4),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Expanded(
                    child: pw.Text(
                      title,
                      style: pw.TextStyle(
                        font: titleFont,
                        fontSize: 14,
                        color: _ink,
                      ),
                    ),
                  ),
                  pw.SizedBox(width: 12),
                  page,
                ],
              ),
            ],
          ),
        );
      },
      build: (_) => [
        _h(
          sections.contains(PdfSection.owner)
              ? 'Animale e proprietario'
              : l10n.msgAnagrafica,
        ),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Column(
                children: [
                  _pair(
                    'Nome dell\'animale',
                    dog.displayName,
                    l10n.msgSpecieERazza,
                    '${dog.type.label}${dog.breed.isEmpty ? '' : ' - ${dog.breed}'}',
                  ),
                  _pair(
                    sections.contains(PdfSection.surgery)
                        ? 'Sesso, sterilizzato sì/no'
                        : l10n.msgSesso,
                    sex,
                    'Data di nascita',
                    '${fmtDate(dog.birthDate)} (${dog.age})',
                  ),
                  _pair(
                    'Mantello e segni particolari',
                    coat,
                    'Numero di microchip',
                    dog.microchip,
                  ),
                  if (sections.contains(PdfSection.owner))
                    _pair(
                      l10n.msgProprietario,
                      dog.ownerName,
                      'Telefono del proprietario',
                      dog.ownerPhone,
                    ),
                ],
              ),
            ),
            pw.SizedBox(width: 16),
            pw.Column(
              children: [
                if (photo != null) ...[
                  pw.ClipRect(
                    child: pw.Container(
                      width: 84,
                      height: 84,
                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(color: _line, width: .7),
                      ),
                      child: pw.Image(photo, fit: pw.BoxFit.cover),
                    ),
                  ),
                  pw.SizedBox(height: 8),
                ],
                if (qrCode != null) ...[
                  pw.BarcodeWidget(
                    barcode: pw.Barcode.qrCode(
                      errorCorrectLevel: pw.BarcodeQRCorrectionLevel.medium,
                    ),
                    data: qrText,
                    width: qrSize,
                    height: qrSize,
                    padding: pw.EdgeInsets.all(qrQuietZone),
                  ),
                  pw.SizedBox(height: 3),
                  pw.Text(
                    l10n.msgQRDiRiconoscimento,
                    style: pw.TextStyle(fontSize: 6.5, color: _gray),
                  ),
                ],
              ],
            ),
          ],
        ),
        if (sections.contains(PdfSection.allergies)) ...[
          _h('Allergie e malattie croniche'),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: _box(
                  'Allergie: alimenti, farmaci, altro',
                  dog.allergies,
                ),
              ),
              pw.SizedBox(width: 22),
              pw.Expanded(
                child: _box(
                  'Malattie croniche ed esigenze particolari',
                  conditions,
                ),
              ),
            ],
          ),
        ],
        if (sections.contains(PdfSection.therapy)) ...[
          _h('Farmaci in corso'),
          _table(therapyHeaders, [
            for (final t in therapies.where(ongoing)) therapyRow(t),
          ], widths: therapyWidths),
          if (therapies.any((t) => !ongoing(t))) ...[
            _h('Terapie concluse'),
            _table(therapyHeaders, [
              for (final t in therapies.where((t) => !ongoing(t)))
                therapyRow(t),
            ], widths: therapyWidths),
          ],
        ],
        if (sections.contains(PdfSection.vet)) ...[
          _h('Veterinari e contatti'),
          pw.Row(
            children: [
              pw.Expanded(
                flex: 3,
                child: _field('Veterinario di fiducia e clinica', dog.vetName),
              ),
              pw.SizedBox(width: 22),
              pw.Expanded(
                flex: 2,
                child: _field(l10n.msgTelefonoFisso, dog.vetPhone),
              ),
              pw.SizedBox(width: 22),
              pw.Expanded(
                flex: 2,
                child: _field(l10n.msgTelefonoMobile, dog.vetMobile),
              ),
            ],
          ),
          if (dog.vetAddress.trim().isNotEmpty)
            _field(l10n.msgIndirizzoVeterinario, dog.vetAddress),
        ],
        if (sections.contains(PdfSection.vaccine)) ...[
          _h('Vaccinazioni'),
          _table(
            [l10n.msgData, 'Vaccino', l10n.msgProssimoRichiamo, 'Note'],
            [
              for (final e in dog.of(EntryType.vaccine))
                [
                  fmtDate(e.date),
                  e.displayTitle,
                  e.nextDate == null ? '' : fmtDate(e.nextDate!),
                  e.notes,
                ],
            ],
            widths: const {
              0: pw.FlexColumnWidth(1.2),
              1: pw.FlexColumnWidth(2.4),
              2: pw.FlexColumnWidth(1.5),
              3: pw.FlexColumnWidth(3),
            },
          ),
        ],
        if (sections.contains(PdfSection.parasite)) ...[
          _h('Antiparassitari'),
          _table(
            [
              l10n.msgData,
              l10n.msgProdotto,
              l10n.msgTipo,
              l10n.msgProssimaScadenza,
              'Note',
            ],
            [
              for (final e in dog.of(EntryType.parasite))
                [
                  fmtDate(e.date),
                  e.displayTitle,
                  displayKnownValue(e.kind, parasiteKinds),
                  e.nextDate == null ? '' : fmtDate(e.nextDate!),
                  e.notes,
                ],
            ],
            widths: const {
              0: pw.FlexColumnWidth(1.2),
              1: pw.FlexColumnWidth(2.2),
              2: pw.FlexColumnWidth(1.3),
              3: pw.FlexColumnWidth(1.5),
              4: pw.FlexColumnWidth(2.6),
            },
          ),
        ],
        if (sections.contains(PdfSection.deworming)) ...[
          _h('Sverminazione'),
          _table(
            [l10n.msgData, l10n.msgTipo, l10n.msgProssimoRichiamo, 'Note'],
            [
              for (final e in dog.of(EntryType.deworming))
                [
                  fmtDate(e.date),
                  e.displayTitle,
                  e.nextDate == null ? '' : fmtDate(e.nextDate!),
                  e.notes,
                ],
            ],
            widths: const {
              0: pw.FlexColumnWidth(1.2),
              1: pw.FlexColumnWidth(2.4),
              2: pw.FlexColumnWidth(1.5),
              3: pw.FlexColumnWidth(3),
            },
          ),
        ],
        if (sections.contains(PdfSection.surgery)) ...[
          _h('Sterilizzazione e interventi'),
          _table(
            [l10n.msgData, l10n.msgTipologia, 'Note'],
            [
              for (final e in dog.of(EntryType.surgery))
                [fmtDate(e.date), e.displayTitle, e.notes],
            ],
            widths: const {
              0: pw.FlexColumnWidth(1.2),
              1: pw.FlexColumnWidth(2.4),
              2: pw.FlexColumnWidth(4),
            },
          ),
        ],
        if (sections.contains(PdfSection.visit)) ...[
          _h('Visite veterinarie'),
          _table(
            [
              l10n.msgData,
              l10n.msgMotivoDellaVisita,
              l10n.msgCosaEStatoPrescrittoOConsigliato,
            ],
            [
              for (final e in dog.of(EntryType.visit))
                [
                  '${fmtDate(e.date)}${e.isAppointment ? '\n(${l10n.msgProgrammata})' : ''}',
                  e.displayTitle,
                  [
                    if (e.nextDate != null && !e.isAppointment)
                      l10n.msgProssimaD(fmtDate(e.nextDate!)),
                    e.notes,
                  ].where((s) => s.isNotEmpty).join('\n'),
                ],
            ],
            widths: const {
              0: pw.FlexColumnWidth(1.4),
              1: pw.FlexColumnWidth(2.6),
              2: pw.FlexColumnWidth(4),
            },
          ),
        ],
        if (sections.contains(PdfSection.fivfelv)) ...[
          if (dog.of(EntryType.fivfelv).isNotEmpty) ...[
            _h('Test FIV/FeLV'),
            _table(
              [l10n.msgData, 'Esito', 'Note'],
              [
                for (final e in dog.of(EntryType.fivfelv))
                  [fmtDate(e.date), e.displayTitle, e.notes],
              ],
              widths: const {
                0: pw.FlexColumnWidth(1.4),
                1: pw.FlexColumnWidth(2),
                2: pw.FlexColumnWidth(3.6),
              },
            ),
          ],
        ],
        if (sections.contains(PdfSection.weight)) ...[
          _h(l10n.msgPeso),
          if (weights.length >= 2) ...[
            _weightChart(weights),
            pw.SizedBox(height: 8),
          ],
          _table(
            [
              l10n.msgData,
              RegionalFormats.current.weightLabel,
              'Variazione',
              'Note',
            ],
            [
              for (var i = 0; i < weights.length; i++)
                [
                  fmtDate(weights[i].date),
                  weights[i].value == null
                      ? '-'
                      : RegionalFormats.current.number(weights[i].value!),
                  i + 1 < weights.length &&
                          weights[i].value != null &&
                          weights[i + 1].value != null
                      ? RegionalFormats.current.weightText(
                          (weights[i].value ?? 0) - (weights[i + 1].value ?? 0),
                          decimals: 1,
                        )
                      : '',
                  weights[i].notes,
                ],
            ],
            widths: const {
              0: pw.FlexColumnWidth(1.4),
              1: pw.FlexColumnWidth(1.2),
              2: pw.FlexColumnWidth(1.2),
              3: pw.FlexColumnWidth(3.5),
            },
          ),
        ],
        if (sections.contains(PdfSection.analysis)) ...[
          _h('Esami e documenti'),
          _table(
            [l10n.msgData, l10n.msgEsameODocumento, l10n.msgDoveSiTrova],
            [
              for (final e in analyses)
                [
                  fmtDate(e.date),
                  e.title.isEmpty ? l10n.msgAnalisi : e.displayTitle,
                  e.attachments.isEmpty ? '' : l10n.msgAllegatoPaginaDedicata,
                ],
            ],
            widths: const {
              0: pw.FlexColumnWidth(1.4),
              1: pw.FlexColumnWidth(3.4),
              2: pw.FlexColumnWidth(2.4),
            },
          ),
        ],
      ],
    ),
  );

  for (final e in analyses) {
    for (final path in <String?>[
      if (e.attachments.isEmpty) null,
      ...e.attachments,
    ]) {
      final img = await _image(path);
      final pdfPages = img == null
          ? await _pdfPages(path)
          : const <pw.MemoryImage>[];
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.fromLTRB(40, 36, 40, 36),
          build: (_) => _withAttachmentFooter(
            logo,
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  title,
                  style: pw.TextStyle(
                    font: titleFont,
                    fontSize: 14,
                    color: _ink,
                  ),
                ),
                _h(l10n.msgEsameODocumento),
                pw.Text(
                  [
                    fmtDate(e.date),
                    if (e.title.isEmpty) l10n.msgAnalisi else e.displayTitle,
                  ].join('  -  '),
                  style: pw.TextStyle(
                    fontSize: 12,
                    fontWeight: pw.FontWeight.bold,
                    color: _ink,
                  ),
                ),
                if (e.notes.isNotEmpty)
                  pw.Padding(
                    padding: const pw.EdgeInsets.only(top: 4),
                    child: pw.Text(e.notes),
                  ),
                pw.SizedBox(height: 10),
                if (img != null)
                  pw.Expanded(
                    child: pw.Center(
                      child: pw.Image(img, fit: pw.BoxFit.contain),
                    ),
                  )
                else if (pdfPages.isEmpty && path != null)
                  pw.Text(
                    '${l10n.msgAllegato}: ${appFileDisplayName(path)}',
                    style: const pw.TextStyle(fontSize: 10),
                  ),
              ],
            ),
          ),
        ),
      );
      // Allegato PDF: le sue pagine entrano nel libretto, una per pagina.
      for (var i = 0; i < pdfPages.length; i++) {
        doc.addPage(
          pw.Page(
            pageFormat: PdfPageFormat.a4,
            margin: const pw.EdgeInsets.fromLTRB(40, 36, 40, 36),
            build: (_) => _withAttachmentFooter(
              logo,
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Expanded(
                        child: pw.Text(
                          title,
                          style: pw.TextStyle(
                            font: titleFont,
                            fontSize: 14,
                            color: _ink,
                          ),
                        ),
                      ),
                      pw.SizedBox(width: 12),
                      pw.Text(
                        l10n.msgAllegatoNDiT('${i + 1}', '${pdfPages.length}'),
                        style: const pw.TextStyle(fontSize: 8, color: _gray),
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 5),
                  pw.Text(
                    [
                      fmtDate(e.date),
                      if (e.title.isEmpty) l10n.msgAnalisi else e.displayTitle,
                    ].join('  -  '),
                    style: const pw.TextStyle(fontSize: 9, color: _gray),
                  ),
                  pw.SizedBox(height: 8),
                  pw.Expanded(
                    child: pw.Center(
                      child: pw.Image(pdfPages[i], fit: pw.BoxFit.contain),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }
    }
  }

  return doc.save();
}

Future<void> exportDogPdf(
  Dog dog, {
  Set<PdfSection> sections = PdfSection.all,
}) async {
  final bytes = await buildDogPdf(dog, sections: sections);
  final safeName = dog.displayName.replaceAll(
    RegExp(r'[\\/:*?"<>|\x00-\x1f]'),
    '_',
  );
  final name = 'baubook_$safeName.pdf';
  await exportPdfBytes(bytes, name);
}

Future<void> exportPdfBytes(Uint8List bytes, String name) async {
  if (kIsWeb) {
    await Printing.sharePdf(bytes: bytes, filename: name);
    return;
  }
  final file = File(
    '${(await getTemporaryDirectory()).path}${Platform.pathSeparator}$name',
  );
  await file.writeAsBytes(bytes, flush: true);
  final r = await OpenFilex.open(file.path, type: 'application/pdf');
  if (r.type != ResultType.done) {
    await Printing.sharePdf(bytes: bytes, filename: name);
  }
}

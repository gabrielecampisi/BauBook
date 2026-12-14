import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'app_share_links.dart';
import 'l10n.dart';
import 'pdf_export.dart' show exportPdfBytes;

List<String> vetPromoFeatures() => [
  l10n.vetPromoFeature1,
  l10n.vetPromoFeature2,
  l10n.vetPromoFeature3,
  l10n.vetPromoFeature4,
];

Future<Uint8List> buildVetPromoPdf() async {
  final regular = pw.Font.ttf(
    await rootBundle.load('assets/fonts/Baloo2-Regular.ttf'),
  );
  final bold = pw.Font.ttf(
    await rootBundle.load('assets/fonts/Baloo2-Bold.ttf'),
  );
  final logo = pw.MemoryImage(
    (await rootBundle.load('assets/logo_baubook.png')).buffer.asUint8List(),
  );
  final muffinBytes = (await rootBundle.load('assets/muffin_visite.webp'))
      .buffer
      .asUint8List();
  final muffinImage = img.decodeImage(muffinBytes);
  if (muffinImage == null) throw StateError('Unable to decode Muffin asset');
  final muffin = pw.MemoryImage(Uint8List.fromList(img.encodePng(muffinImage)));
  final pdf = pw.Document();
  const ink = PdfColor.fromInt(0xff263c35);
  const accent = PdfColor.fromInt(0xff176abb);
  pdf.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      theme: pw.ThemeData.withFont(
        base: regular,
        bold: bold,
        italic: regular,
        boldItalic: bold,
        icons: regular,
      ),
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Image(
                      logo,
                      width: 175,
                      height: 65,
                      fit: pw.BoxFit.contain,
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      l10n.vetPromoTagline,
                      style: pw.TextStyle(font: bold, fontSize: 12, color: ink),
                    ),
                  ],
                ),
              ),
              pw.Image(muffin, width: 106, height: 106, fit: pw.BoxFit.contain),
            ],
          ),
          pw.SizedBox(height: 8),
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: const PdfColor.fromInt(0xffeaf4fb),
              borderRadius: pw.BorderRadius.circular(10),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  l10n.vetPromoProblemHeading,
                  style: pw.TextStyle(font: bold, fontSize: 15, color: accent),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  l10n.vetPromoProblem,
                  style: const pw.TextStyle(fontSize: 12, color: ink),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 10),
          pw.Text(
            l10n.vetPromoFeatures,
            style: pw.TextStyle(font: bold, fontSize: 16, color: accent),
          ),
          pw.SizedBox(height: 5),
          for (final feature in vetPromoFeatures())
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 6),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    '•  ',
                    style: const pw.TextStyle(fontSize: 12, color: accent),
                  ),
                  pw.Expanded(
                    child: pw.Text(
                      feature,
                      style: const pw.TextStyle(fontSize: 12, color: ink),
                    ),
                  ),
                ],
              ),
            ),
          pw.SizedBox(height: 7),
          pw.Text(
            l10n.vetPromoFree,
            style: pw.TextStyle(font: bold, fontSize: 12, color: ink),
          ),
          pw.Spacer(),
          pw.Row(
            children: [
              pw.Container(
                color: PdfColors.white,
                padding: const pw.EdgeInsets.all(10),
                child: pw.BarcodeWidget(
                  barcode: pw.Barcode.qrCode(),
                  data: appDownloadUrl,
                  width: 112,
                  height: 112,
                ),
              ),
              pw.SizedBox(width: 16),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      l10n.vetPromoScan,
                      style: pw.TextStyle(
                        font: bold,
                        fontSize: 13,
                        color: accent,
                      ),
                    ),
                    pw.SizedBox(height: 6),
                    pw.UrlLink(
                      destination: appDownloadUrl,
                      child: pw.Text(
                        appDownloadUrl,
                        style: const pw.TextStyle(fontSize: 8, color: ink),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
  return pdf.save();
}

Future<void> exportVetPromoPdf() async =>
    exportPdfBytes(await buildVetPromoPdf(), 'BauBook.pdf');

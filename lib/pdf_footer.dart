import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'app_share_links.dart';

/// Shared footer for every locally generated BauBook PDF page.
/// The public app link is the same one shown by Share App; no pet data is used.
pw.Widget bauBookPdfFooter(
  pw.ImageProvider logo, {
  String? pageNumber,
}) => pw.Container(
  padding: const pw.EdgeInsets.only(top: 3),
  decoration: const pw.BoxDecoration(
    border: pw.Border(top: pw.BorderSide(color: PdfColors.grey400, width: .5)),
  ),
  child: pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.center,
    children: [
      pw.Expanded(
        child: pw.Align(
          alignment: pw.Alignment.centerLeft,
          child: pw.Image(logo, width: 80, height: 27, fit: pw.BoxFit.contain),
        ),
      ),
      if (pageNumber != null) ...[
        pw.Text(
          pageNumber,
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.blueGrey700),
        ),
        pw.SizedBox(width: 12),
      ],
      pw.UrlLink(
        destination: appDownloadUrl,
        child: pw.BarcodeWidget(
          barcode: pw.Barcode.qrCode(
            errorCorrectLevel: pw.BarcodeQRCorrectionLevel.medium,
          ),
          data: appDownloadUrl,
          width: 46,
          height: 46,
          padding: const pw.EdgeInsets.all(5),
          backgroundColor: PdfColors.white,
          drawText: false,
        ),
      ),
    ],
  ),
);

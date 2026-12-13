import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show Uint8List, kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../bau_design.dart';
import '../models.dart';
import '../theme.dart';
import '../l10n.dart';

String emergencyText(
  Dog d, {
  bool includeHealth = true,
  bool includeOwner = true,
}) {
  final species = switch (d.type) {
    AnimalType.dog => 'Cane / Dog',
    AnimalType.cat => 'Gatto / Cat',
  };
  final bloodType = switch (d.bloodType) {
    'DEA 1 positivo' => 'DEA 1 positivo / DEA 1 positive',
    'DEA 1 negativo' => 'DEA 1 negativo / DEA 1 negative',
    'Non noto' => 'Non noto / Unknown',
    _ => d.bloodType,
  };
  final lines = <String>[
    'Specie / Species: $species',
    'Nome / Name: ${d.displayName}',
    if (d.breed.isNotEmpty) 'Razza / Breed: ${d.breed}',
    if (d.microchip.isNotEmpty) 'Microchip: ${d.microchip}',
    if (includeHealth && d.bloodType.isNotEmpty)
      'Gruppo sanguigno / Blood type: $bloodType',
    if (includeHealth && d.allergies.isNotEmpty)
      'Allergie / Allergies: ${d.allergies}',
    if (includeHealth && d.conditions.isNotEmpty)
      'Patologie / Conditions: ${d.conditions}',
    if (includeOwner && d.ownerName.isNotEmpty)
      'Proprietario / Owner: ${d.ownerName}',
    if (includeOwner && d.ownerPhone.isNotEmpty)
      'Telefono / Phone: ${d.ownerPhone}',
  ];
  return lines.join('\n');
}

QrCode emergencyQrCode(String data) {
  final result = QrValidator.validate(
    data: data,
    errorCorrectionLevel: QrErrorCorrectLevel.M,
  );
  if (!result.isValid) {
    if (result.status == QrValidationStatus.contentTooLong) {
      throw FormatException(l10n.msgTroppiDatiPerCreareIlQRDi);
    }
    throw StateError(l10n.msgImpossibileCreareIlQRDiEmergenza);
  }
  final qr = result.qrCode!;
  try {
    QrImage(qr);
  } on InputTooLongException {
    throw FormatException(l10n.msgTroppiDatiPerCreareIlQRDi);
  }
  return qr;
}

/// Disegna il QR in un PNG quadrato con margine bianco, pronto da stampare.
Future<Uint8List> qrPngBytes(
  String data, {
  double size = 1024,
  double quietZone = 56,
}) async {
  const ink = Color(0xFF12203A);
  final qr = emergencyQrCode(data);
  final painter = QrPainter.withQr(
    qr: qr,
    gapless: true,
    eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: ink),
    dataModuleStyle: const QrDataModuleStyle(
      dataModuleShape: QrDataModuleShape.square,
      color: ink,
    ),
  );
  final margin = math.max(quietZone, size * 4 / qr.moduleCount).ceilToDouble();
  final side = size + margin * 2;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    Rect.fromLTWH(0, 0, side, side),
    Paint()..color = Colors.white,
  );
  canvas.save();
  canvas.translate(margin, margin);
  painter.paint(canvas, Size(size, size));
  canvas.restore();
  final image = await recorder.endRecording().toImage(
    side.toInt(),
    side.toInt(),
  );
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  return bytes!.buffer.asUint8List();
}

class QrScreen extends StatefulWidget {
  final Dog dog;
  const QrScreen({super.key, required this.dog});
  @override
  State<QrScreen> createState() => _QrScreenState();
}

class _QrScreenState extends State<QrScreen> {
  bool _busy = false;

  Dog get dog => widget.dog;

  String get _fileName {
    // Si tolgono solo i caratteri non validi nei nomi file: gli accenti restano.
    final safe = dog.displayName
        .replaceAll(RegExp(r'[\\/:*?"<>|\r\n]+'), '')
        .trim();
    return 'qr_${safe.isEmpty ? 'animale' : safe}.png';
  }

  void _msg(String t, BauToastKind kind) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(muffinToast(content: Text(t), kind: kind));

  Future<Uint8List> _bytes() => qrPngBytes(emergencyText(dog));

  Future<void> _share() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = await _bytes();
      final name = _fileName;
      final r = await SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(bytes, mimeType: 'image/png', name: name)],
          fileNameOverrides: [name],
          text: l10n.msgQRDiEmergenzaDiName(dog.displayName),
        ),
      );
      if (!mounted) return;
      if (r.status == ShareResultStatus.unavailable) {
        _msg(l10n.msgCondivisioneNonDisponibileUsaSalva, BauToastKind.warning);
      }
    } catch (e) {
      if (mounted) {
        _msg(
          l10n.msgEsportazioneNonRiuscitaE(
            e.toString().replaceFirst('Exception: ', ''),
          ),
          BauToastKind.error,
        );
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = await _bytes();
      final uri = await FilePicker.saveFile(
        fileName: _fileName,
        bytes: bytes,
        mimeType: 'image/png',
        dialogTitle: l10n.msgSalvaIlQR,
      );
      if (!mounted) return;
      if (uri != null) {
        _msg(
          kIsWeb ? l10n.msgQRScaricato : l10n.msgQRSalvato,
          BauToastKind.success,
        );
      }
    } catch (e) {
      if (mounted) {
        _msg(
          l10n.msgSalvataggioNonRiuscitoE(
            e.toString().replaceFirst('Exception: ', ''),
          ),
          BauToastKind.error,
        );
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final text = emergencyText(dog);
    const blue = Color(0xFFDFF2FD);
    const blueStitch = Color(0xFF7FBBE0);
    Widget dash(double w) => Container(
      width: w,
      height: 5,
      decoration: BoxDecoration(
        color: const Color(0xFFF6C84C),
        borderRadius: BorderRadius.circular(3),
      ),
    );
    Widget dashes() => Column(
      mainAxisSize: MainAxisSize.min,
      children: [dash(18), const SizedBox(height: 7), dash(12)],
    );
    return Scaffold(
      appBar: BauAppBar(title: '${l10n.msgQRDiEmergenza} · ${dog.displayName}'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          MuffinPerch(
            asset: 'assets/muffin_wizard_3.webp',
            centered: true,
            child: BauPanel(
              color: blue,
              stitch: blueStitch,
              child: Text(
                l10n.msgIlQRDiEmergenzaAiutaChiTrova,
                textAlign: TextAlign.center,
                style: BauDesign.body.copyWith(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: BauDesign.brown,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              dashes(),
              const SizedBox(width: 10),
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 280),
                  child: BauPanel(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: LayoutBuilder(
                            builder: (context, box) {
                              final side = box.maxWidth.clamp(120.0, 220.0);
                              QrCode qr;
                              try {
                                qr = emergencyQrCode(text);
                              } on FormatException catch (error) {
                                return Text(error.message);
                              } on StateError catch (error) {
                                return Text(error.message);
                              }
                              return RepaintBoundary(
                                key: const ValueKey('emergency-qr'),
                                child: QrImageView.withQr(
                                  qr: qr,
                                  size: side,
                                  padding: EdgeInsets.all(
                                    side * 4 / (qr.moduleCount + 8),
                                  ),
                                  backgroundColor: Colors.white,
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'BauBook',
                          style: BauDesign.title.copyWith(
                            fontSize: 17,
                            color: BauDesign.brown,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.pets,
                              size: 14,
                              color: BauDesign.brown,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                dog.displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: BauDesign.body.copyWith(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: BauDesign.brown,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              dashes(),
            ],
          ),
          const SizedBox(height: 16),
          BauPrimaryButton(
            label: l10n.msgSalvaPNG,
            leading: Icons.download_rounded,
            onTap: _busy ? null : _save,
          ),
          const SizedBox(height: 10),
          Align(
            child: BauSecondaryButton(
              label: l10n.msgCondividi,
              icon: Icons.ios_share,
              onTap: _busy ? null : _share,
            ),
          ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: LinearProgressIndicator(minHeight: 3),
            ),
          const SizedBox(height: 22),
          BauPanel(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Column(
              children: [
                Text(
                  l10n.msgCosaVedeChiLoInquadra,
                  textAlign: TextAlign.center,
                  style: BauDesign.title.copyWith(
                    fontSize: 19,
                    color: BauDesign.brown,
                  ),
                ),
                Text(
                  l10n.msgDatiEssenzialiLeggibiliSenzaApp,
                  textAlign: TextAlign.center,
                  style: BauDesign.body.copyWith(
                    fontSize: 12.5,
                    color: BauDesign.brown,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          BauPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final line in text.split('\n'))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          margin: const EdgeInsets.only(top: 7, right: 10),
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            color: BauDesign.action,
                            shape: BoxShape.circle,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            line,
                            style: BauDesign.body.copyWith(
                              fontSize: 13.5,
                              height: 1.4,
                              color: BauDesign.brown,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          BauPanel(
            color: blue,
            stitch: blueStitch,
            child: Row(
              children: [
                const IconBadge(Icons.print_outlined, Pal.blue, size: 38),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l10n.msgCondividiOSalvaIlQRComePNG,
                    style: BauDesign.body.copyWith(
                      fontSize: 12.5,
                      height: 1.4,
                      color: BauDesign.brown,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

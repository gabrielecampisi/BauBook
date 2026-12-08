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

String emergencyText(Dog d) {
  final lines = <String>[
    'Specie: ${d.type.label}',
    'Nome: ${d.name}',
    if (d.breed.isNotEmpty) 'Razza: ${d.breed}',
    if (d.microchip.isNotEmpty) 'Microchip: ${d.microchip}',
    if (d.bloodType.isNotEmpty) 'Gruppo sanguigno: ${d.bloodType}',
    if (d.allergies.isNotEmpty) 'Allergie: ${d.allergies}',
    if (d.conditions.isNotEmpty) 'Patologie: ${d.conditions}',
    if (d.ownerName.isNotEmpty) 'Proprietario: ${d.ownerName}',
    if (d.ownerPhone.isNotEmpty) 'Tel: ${d.ownerPhone}',
    if (d.vetName.isNotEmpty) 'Veterinario: ${d.vetName}',
    if (d.vetPhone.isNotEmpty) 'Tel vet (fisso): ${d.vetPhone}',
    if (d.vetMobile.isNotEmpty) 'Tel vet (mobile): ${d.vetMobile}',
  ];
  return lines.join('\n');
}

/// Disegna il QR in un PNG quadrato con margine bianco, pronto da stampare.
Future<Uint8List> qrPngBytes(
  String data, {
  double size = 1024,
  double quietZone = 56,
}) async {
  const ink = Color(0xFF12203A);
  final painter = QrPainter(
    data: data,
    version: QrVersions.auto,
    errorCorrectionLevel: QrErrorCorrectLevel.M,
    gapless: true,
    eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: ink),
    dataModuleStyle: const QrDataModuleStyle(
      dataModuleShape: QrDataModuleShape.square,
      color: ink,
    ),
  );
  final side = size + quietZone * 2;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    Rect.fromLTWH(0, 0, side, side),
    Paint()..color = Colors.white,
  );
  canvas.save();
  canvas.translate(quietZone, quietZone);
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
    final safe = dog.name.replaceAll(RegExp(r'[\\/:*?"<>|\r\n]+'), '').trim();
    return 'qr_${safe.isEmpty ? 'animale' : safe}.png';
  }

  void _msg(String t) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<Uint8List> _bytes() => qrPngBytes(emergencyText(dog));

  Future<void> _share() async {
    setState(() => _busy = true);
    try {
      final bytes = await _bytes();
      final name = _fileName;
      final r = await SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(bytes, mimeType: 'image/png', name: name)],
          fileNameOverrides: [name],
          text: 'QR di emergenza di ${dog.name}',
        ),
      );
      if (!mounted) return;
      if (r.status == ShareResultStatus.unavailable) {
        _msg(tr('Condivisione non disponibile: usa "Salva"'));
      }
    } catch (e) {
      if (mounted) {
        _msg(
          trp('Esportazione non riuscita: {e}', {
            'e': e.toString().replaceFirst('Exception: ', ''),
          }),
        );
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      final bytes = await _bytes();
      final uri = await FilePicker.saveFile(
        fileName: _fileName,
        bytes: bytes,
        mimeType: 'image/png',
        dialogTitle: tr('Salva il QR'),
      );
      if (!mounted) return;
      if (uri != null) _msg(kIsWeb ? tr('QR scaricato') : tr('QR salvato'));
    } catch (e) {
      if (mounted) {
        _msg(
          trp('Salvataggio non riuscito: {e}', {
            'e': e.toString().replaceFirst('Exception: ', ''),
          }),
        );
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final text = emergencyText(dog);
    return Scaffold(
      appBar: AppBar(title: BauTitle('QR di emergenza · ${dog.name}')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
        children: [
          MuffinPerch(
            message: tr(
              'Il QR di emergenza aiuta chi trova il tuo animale a contattarti!',
            ),
            child: Center(
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Pal.line),
                  boxShadow: cardShadow,
                ),
                child: Column(
                  children: [
                    QrImageView(
                      data: text,
                      size: 220,
                      backgroundColor: Colors.white,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.pets, size: 15, color: Pal.blue),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'BauBook · ${dog.name}',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: Pal.navy,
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
          const SizedBox(height: 16),
          Row(
            children: [
              if (!kIsWeb) ...[
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _busy ? null : _share,
                    icon: const Icon(Icons.ios_share, size: 19),
                    label: Text(tr('Condividi')),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _save,
                  icon: const Icon(Icons.download_outlined, size: 19),
                  label: Text(kIsWeb ? 'Scarica PNG' : 'Salva PNG'),
                ),
              ),
            ],
          ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: LinearProgressIndicator(minHeight: 3),
            ),
          const SizedBox(height: 22),
          const SectionHeader(
            'Cosa vede chi lo inquadra',
            subtitle: 'Dati essenziali, leggibili senza app',
            padding: EdgeInsets.only(bottom: 10),
          ),
          SurfaceCard(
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
                          margin: const EdgeInsets.only(top: 6, right: 9),
                          width: 5,
                          height: 5,
                          decoration: const BoxDecoration(
                            color: Pal.cyan,
                            shape: BoxShape.circle,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            line,
                            style: const TextStyle(
                              fontSize: 13,
                              height: 1.45,
                              color: Pal.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SurfaceCard(
            color: Pal.tint,
            child: Row(
              children: [
                const IconBadge(Icons.print_outlined, Pal.blue, size: 38),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    tr(
                      "Condividi o salva il QR come PNG: puoi stamparlo o applicarlo al collare, così chi trova l'animale ha subito i contatti.",
                    ),
                    style: const TextStyle(
                      fontSize: 12.5,
                      height: 1.4,
                      color: Pal.ink,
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

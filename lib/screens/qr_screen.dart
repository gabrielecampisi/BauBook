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
      appBar: BauAppBar(title: '${tr('QR di emergenza')} · ${dog.name}'),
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
                tr(
                  'Il QR di emergenza aiuta chi trova il tuo animale a contattarti!',
                ),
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
                            builder: (context, box) => QrImageView(
                              data: text,
                              size: box.maxWidth.clamp(120.0, 220.0),
                              backgroundColor: Colors.white,
                            ),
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
                                dog.name,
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
            label: kIsWeb ? tr('Scarica PNG') : tr('Salva PNG'),
            leading: Icons.download_rounded,
            onTap: _busy ? null : _save,
          ),
          if (!kIsWeb) ...[
            const SizedBox(height: 10),
            Align(
              child: BauSecondaryButton(
                label: tr('Condividi'),
                icon: Icons.ios_share,
                onTap: _busy ? null : _share,
              ),
            ),
          ],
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
                  tr('Cosa vede chi lo inquadra'),
                  textAlign: TextAlign.center,
                  style: BauDesign.title.copyWith(
                    fontSize: 19,
                    color: BauDesign.brown,
                  ),
                ),
                Text(
                  tr('Dati essenziali, leggibili senza app'),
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
                    tr(
                      "Condividi o salva il QR come PNG: puoi stamparlo o applicarlo al collare, così chi trova l'animale ha subito i contatti.",
                    ),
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

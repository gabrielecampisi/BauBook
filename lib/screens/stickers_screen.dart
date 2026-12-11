import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../bau_design.dart';
import '../l10n.dart';
import 'settings_layout.dart';

const _folder = 'assets/stickers/';
const _channel = MethodChannel('it.baubook.app/stickers');

class StickersScreen extends StatefulWidget {
  const StickersScreen({super.key});

  @override
  State<StickersScreen> createState() => _StickersScreenState();
}

class _StickersScreenState extends State<StickersScreen> {
  late final Future<Map<String, dynamic>> _pack = _load();
  bool _busy = false;

  Future<Map<String, dynamic>> _load() async =>
      jsonDecode(await rootBundle.loadString('${_folder}pack.json'))
          as Map<String, dynamic>;

  bool get _native =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  void _message(String message, BauToastKind kind) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(muffinToast(content: Text(tr(message)), kind: kind));
    }
  }

  Future<void> _add(Map<String, dynamic> pack) async {
    if (_busy) return;
    if (!_native) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(l10n.msgSimulazioneWhatsApp),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset('${_folder}tray.png', width: 72, height: 72),
                const SizedBox(height: 8),
                Text(pack['name'] as String, style: BauDesign.title),
                Text(l10n.stickerCount((pack['stickers'] as List).length)),
                const SizedBox(height: 12),
                Text(l10n.msgVuoiAggiungereIlPacchettoDiMuffinA),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.msgAnnulla),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.msgAggiungi),
            ),
          ],
        ),
      );
      if (confirmed == true) {
        _message(
          'Simulazione completata. Nessuno sticker è stato installato.',
          BauToastKind.success,
        );
      }
      return;
    }
    setState(() => _busy = true);
    try {
      final result = await _channel.invokeMethod<String>(
        'addPack',
        defaultTargetPlatform == TargetPlatform.iOS
            ? await _iosPayload(pack)
            : null,
      );
      if (result == 'unavailable') {
        _message(
          'WhatsApp non è installato o non supporta gli sticker.',
          BauToastKind.warning,
        );
      } else if (result == 'failed') {
        _message(
          'Non è stato possibile aggiungere gli sticker.',
          BauToastKind.error,
        );
      } else if (result == 'added') {
        _message('Sticker aggiunti a WhatsApp!', BauToastKind.success);
      }
    } catch (_) {
      _message(
        'Non è stato possibile aggiungere gli sticker.',
        BauToastKind.error,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String> _iosPayload(Map<String, dynamic> pack) async {
    Future<String> encode(String file) async {
      final bytes = await rootBundle.load('$_folder$file');
      return base64Encode(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
      );
    }

    return jsonEncode({
      'identifier': pack['identifier'],
      'name': pack['name'],
      'publisher': pack['publisher'],
      'tray_image': await encode(pack['tray_image_file'] as String),
      'stickers': [
        for (final item in pack['stickers'] as List)
          {
            'image_data': await encode(item['image_file'] as String),
            'emojis': item['emojis'],
            'accessibility_text': item['accessibility_text'],
          },
      ],
    });
  }

  Future<void> _download() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final data = await rootBundle.load('${_folder}muffin_stickers.zip');
      final path = await FilePicker.saveFile(
        fileName: 'muffin_stickers.zip',
        bytes: data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        mimeType: 'application/zip',
        dialogTitle: l10n.msgScaricaGliSticker,
      );
      if (path != null) {
        _message('Pacchetto sticker salvato.', BauToastKind.success);
      }
    } catch (_) {
      _message(
        'Non è stato possibile scaricare gli sticker.',
        BauToastKind.error,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
    future: _pack,
    builder: (context, snapshot) => SettingsPageLayout(
      title: l10n.msgStickerDiMuffin,
      children: (width, scale) => [
        SettingsHero(
          asset: 'assets/muffin_home.webp',
          size: 138 * scale,
          visibleBottom: .96,
          child: BauPanel(
            color: const Color(0xffdff2fd),
            stitch: const Color(0xff7fbbe0),
            child: Text(
              l10n.msgPortaMuffinNelleTueConversazioni,
              textAlign: TextAlign.center,
              style: BauDesign.title,
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (snapshot.hasError)
          BauPanel(child: Text(l10n.msgNonEStatoPossibileCaricareGliSticker))
        else if (!snapshot.hasData)
          const Center(child: CircularProgressIndicator())
        else ...[
          BauPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.msgStickerDiMuffin,
                  textAlign: TextAlign.center,
                  style: BauDesign.title,
                ),
                const SizedBox(height: 8),
                BauPrimaryButton(
                  label: l10n.msgAggiungiAWhatsApp,
                  leading: Icons.chat_bubble_outline,
                  onTap: _busy ? null : () => _add(snapshot.data!),
                ),
                const SizedBox(height: 8),
                BauSecondaryButton(
                  label: l10n.msgScaricaGliSticker,
                  icon: Icons.download_rounded,
                  onTap: _busy ? null : _download,
                ),
                if (_busy) const LinearProgressIndicator(),
                const SizedBox(height: 8),
                Text(
                  (_native
                      ? l10n.msgApriWhatsAppEConfermaLaggiuntaDelPacchetto
                      : l10n.msgNelBrowserPuoiSimulareLimportazioneOScaricare),
                  textAlign: TextAlign.center,
                  style: BauDesign.body,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          GridView.extent(
            maxCrossAxisExtent: 144,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            children: [
              for (final item in snapshot.data!['stickers'] as List)
                BauPanel(
                  padding: const EdgeInsets.all(5),
                  child: Image.asset(
                    '$_folder${item['image_file']}',
                    fit: BoxFit.contain,
                    semanticLabel: item['accessibility_text'] as String,
                  ),
                ),
            ],
          ),
        ],
      ],
    ),
  );
}

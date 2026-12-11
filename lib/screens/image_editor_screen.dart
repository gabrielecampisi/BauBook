import 'dart:io';
import 'dart:ui' as ui;

import 'package:crop_your_image/crop_your_image.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image/image.dart' as img;

import '../bau_design.dart';
import '../l10n.dart';

bool isImagePath(String? p) =>
    p != null &&
    RegExp(
      r'\.(jpe?g|png|gif|webp|heic|heif|bmp|tiff?|avif)$',
      caseSensitive: false,
    ).hasMatch(p);

/// Lavora su una copia: il file originale (anche se condiviso da più voci)
/// non viene sovrascritto. I formati non JPEG/PNG diventano PNG solo dopo
/// un editing confermato dall'utente.
Future<String?> editAttachmentImage(
  BuildContext context,
  String source,
  Future<String> Function(String) persist,
) async {
  Directory? temp;
  try {
    temp = await Directory.systemTemp.createTemp('bau_attachment_');
    final bytes = await File(source).readAsBytes();
    final ext =
        source.toLowerCase().endsWith('.jpg') ||
            source.toLowerCase().endsWith('.jpeg')
        ? 'jpg'
        : 'png';
    final staging = File('${temp.path}/image.$ext');
    if (RegExp(r'\.(jpe?g|png)$', caseSensitive: false).hasMatch(source)) {
      await staging.writeAsBytes(bytes);
    } else {
      Uint8List? converted;
      try {
        final codec = await ui.instantiateImageCodec(bytes);
        try {
          final frame = await codec.getNextFrame();
          try {
            final data = await frame.image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            converted = data?.buffer.asUint8List(
              data.offsetInBytes,
              data.lengthInBytes,
            );
          } finally {
            frame.image.dispose();
          }
        } finally {
          codec.dispose();
        }
      } catch (_) {
        final decoded = img.decodeImage(bytes);
        if (decoded != null) converted = img.encodePng(decoded);
      }
      if (converted == null) {
        throw StateError('Formato immagine non supportato');
      }
      await staging.writeAsBytes(converted);
    }
    if (!context.mounted) return null;
    if (!await editImage(context, staging.path)) return null;
    return await persist(staging.path);
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        muffinToast(
          kind: BauToastKind.error,
          content: Text(l10n.msgImpossibileModificareQuestaImmagine),
        ),
      );
    }
    return null;
  } finally {
    if (temp != null) {
      try {
        await temp.delete(recursive: true);
      } catch (_) {}
    }
  }
}

Uint8List _rotate(({Uint8List bytes, int angle}) a) {
  final src = img.decodeImage(a.bytes)!;
  return Uint8List.fromList(img.encodePng(img.copyRotate(src, angle: a.angle)));
}

Uint8List _encode(({Uint8List bytes, bool png}) a) {
  final src = img.decodeImage(a.bytes)!;
  return Uint8List.fromList(
    a.png ? img.encodePng(src) : img.encodeJpg(src, quality: 92),
  );
}

/// Apre l'editor (ruota e ritaglia) e sovrascrive il file. Restituisce true se salvato.
/// Con [square] il riquadro è quadrato e fisso: si sposta/ingrandisce la foto al suo interno.
Future<bool> editImage(
  BuildContext context,
  String path, {
  bool square = false,
}) async {
  final r = await Navigator.of(context).push<bool>(
    MaterialPageRoute(
      builder: (_) => ImageEditorScreen(path: path, square: square),
    ),
  );
  return r ?? false;
}

class ImageEditorScreen extends StatefulWidget {
  final String path;

  /// Ritaglio quadrato fisso con foto spostabile e zoomabile (foto del cane).
  final bool square;
  const ImageEditorScreen({super.key, required this.path, this.square = false});
  @override
  State<ImageEditorScreen> createState() => _ImageEditorScreenState();
}

class _ImageEditorScreenState extends State<ImageEditorScreen> {
  final _ctrl = CropController();
  Uint8List? _bytes;
  int _version = 0;
  bool _busy = false;
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    File(widget.path)
        .readAsBytes()
        .then((b) {
          if (mounted) setState(() => _bytes = b);
        })
        .catchError((Object error) {
          if (mounted) setState(() => _loadFailed = true);
        });
  }

  Future<void> _rotateBy(int angle) async {
    if (_bytes == null || _busy) return;
    setState(() => _busy = true);
    try {
      final out = await compute(_rotate, (bytes: _bytes!, angle: angle));
      if (!mounted) return;
      setState(() {
        _bytes = out;
        _version++;
      });
    } catch (error) {
      if (mounted) showSaveError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _onCropped(CropResult result) async {
    try {
      switch (result) {
        case CropSuccess(:final croppedImage):
          final png = widget.path.toLowerCase().endsWith('.png');
          final data = await compute(_encode, (bytes: croppedImage, png: png));
          final temporary = File(
            '${widget.path}.${DateTime.now().microsecondsSinceEpoch}.tmp',
          );
          try {
            await temporary.writeAsBytes(data, flush: true);
            await temporary.rename(widget.path);
          } finally {
            if (await temporary.exists()) await temporary.delete();
          }
          await FileImage(File(widget.path)).evict();
          PaintingBinding.instance.imageCache.clear();
          if (mounted) Navigator.pop(context, true);
        case CropFailure():
          if (mounted) {
            setState(() => _busy = false);
            ScaffoldMessenger.of(context).showSnackBar(
              muffinToast(
                kind: BauToastKind.error,
                content: Text(l10n.msgImpossibileSalvareLImmagine),
              ),
            );
          }
      }
    } catch (error) {
      if (mounted) {
        showSaveError(context, error);
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: BauAppBar(
        title: (widget.square
            ? l10n.msgSpostaEIngrandisci
            : l10n.msgModificaImmagine),
      ),
      body: _loadFailed
          ? Center(child: Text(l10n.msgImpossibileModificareQuestaImmagine))
          : _bytes == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: Column(
                    children: [
                      if (widget.square)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                          child: Text(
                            l10n.msgTrascinaLaFotoPerSpostarlaPizzicaPer,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: Colors.grey.shade700,
                            ),
                          ),
                        ),
                      Expanded(
                        child: Crop(
                          key: ValueKey(_version),
                          image: _bytes!,
                          controller: _ctrl,
                          aspectRatio: widget.square ? 1 : null,
                          interactive: widget.square,
                          fixCropRect: widget.square,
                          initialRectBuilder:
                              InitialRectBuilder.withSizeAndRatio(
                                size: 1,
                                aspectRatio: widget.square ? 1 : null,
                              ),
                          onCropped: _onCropped,
                        ),
                      ),
                    ],
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardTheme.color,
                      border: Border(
                        top: BorderSide(color: Theme.of(context).dividerColor),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton.outlined(
                          tooltip: l10n.msgRuotaASinistra,
                          icon: const Icon(Icons.rotate_left),
                          onPressed: _busy ? null : () => _rotateBy(-90),
                        ),
                        IconButton.outlined(
                          tooltip: l10n.msgRuotaADestra,
                          icon: const Icon(Icons.rotate_right),
                          onPressed: _busy ? null : () => _rotateBy(90),
                        ),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 46),
                          ),
                          icon: const Icon(Icons.check, size: 20),
                          label: BauSavingLabel(
                            saving: _busy,
                            label: l10n.msgSalva,
                          ),
                          onPressed: _busy
                              ? null
                              : () {
                                  if (_busy) return;
                                  setState(() => _busy = true);
                                  _ctrl.crop();
                                },
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

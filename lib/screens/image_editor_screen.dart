import 'dart:ui' as ui;

import 'package:crop_your_image/crop_your_image.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image/image.dart' as img;

import '../app_file_image.dart';
import '../app_files.dart';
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
  Future<String> Function(Uint8List bytes, String name) persist,
) async {
  try {
    final bytes = await readAppFileBytes(source);
    if (bytes == null) return null;
    final ext =
        source.toLowerCase().endsWith('.jpg') ||
            source.toLowerCase().endsWith('.jpeg')
        ? 'jpg'
        : 'png';
    Uint8List prepared = bytes;
    if (!RegExp(r'\.(jpe?g|png)$', caseSensitive: false).hasMatch(source)) {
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
      prepared = converted;
    }
    if (!context.mounted) return null;
    final edited = await editImageBytes(context, prepared, png: ext == 'png');
    if (edited == null) return null;
    return await persist(edited, 'image.$ext');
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
  final bytes = await readAppFileBytes(path);
  if (bytes == null || !context.mounted) return false;
  final png = path.toLowerCase().endsWith('.png');
  final edited = await editImageBytes(
    context,
    bytes,
    png: png,
    square: square,
  );
  if (edited == null) return false;
  await writeAppFileBytes(path, edited);
  await evictAppFileImage(path);
  notifyAppFileChanged();
  return true;
}

/// Apre l'editor su [bytes] e restituisce i nuovi byte, oppure null.
Future<Uint8List?> editImageBytes(
  BuildContext context,
  Uint8List bytes, {
  bool png = true,
  bool square = false,
}) => Navigator.of(context).push<Uint8List>(
  MaterialPageRoute(
    builder: (_) => ImageEditorScreen(
      initialBytes: bytes,
      png: png,
      square: square,
    ),
  ),
);

class ImageEditorScreen extends StatefulWidget {
  final String? path;
  final Uint8List? initialBytes;
  final bool png;

  /// Ritaglio quadrato fisso con foto spostabile e zoomabile (foto del cane).
  final bool square;
  const ImageEditorScreen({
    super.key,
    this.path,
    this.initialBytes,
    this.png = true,
    this.square = false,
  }) : assert(path != null || initialBytes != null);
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
    final initial = widget.initialBytes;
    if (initial != null) {
      _bytes = initial;
      return;
    }
    readAppFileBytes(widget.path!).then((b) {
      if (!mounted) return;
      if (b == null) {
        setState(() => _loadFailed = true);
      } else {
        setState(() => _bytes = b);
      }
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
          final data = await compute(
            _encode,
            (bytes: croppedImage, png: widget.png),
          );
          PaintingBinding.instance.imageCache.clear();
          if (mounted) Navigator.pop(context, data);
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

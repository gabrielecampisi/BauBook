import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

import 'app_files.dart';

/// Notifica che un file dell'app è cambiato (es. immagine ritagliata).
final appFileImageRevision = ValueNotifier<int>(0);

void notifyAppFileChanged() => appFileImageRevision.value++;

/// Immagine letta da un file dell'app: File su Android/iOS, IndexedDB sul web.
class AppFileImage extends StatefulWidget {
  const AppFileImage({
    super.key,
    required this.path,
    this.fit,
    this.width,
    this.height,
    this.errorBuilder,
  });

  final String path;
  final BoxFit? fit;
  final double? width;
  final double? height;
  final ImageErrorWidgetBuilder? errorBuilder;

  @override
  State<AppFileImage> createState() => _AppFileImageState();
}

class _AppFileImageState extends State<AppFileImage> {
  Future<Uint8List?>? _future;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) _future = readAppFileBytes(widget.path);
    appFileImageRevision.addListener(_onChanged);
  }

  @override
  void didUpdateWidget(AppFileImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (kIsWeb && oldWidget.path != widget.path) {
      _future = readAppFileBytes(widget.path);
    }
  }

  @override
  void dispose() {
    appFileImageRevision.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (!mounted) return;
    setState(() {
      if (kIsWeb) _future = readAppFileBytes(widget.path);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb) {
      return Image.file(
        File(widget.path),
        fit: widget.fit,
        width: widget.width,
        height: widget.height,
        errorBuilder: widget.errorBuilder,
      );
    }
    return FutureBuilder<Uint8List?>(
      future: _future,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes != null && bytes.isNotEmpty) {
          return Image.memory(
            bytes,
            fit: widget.fit,
            width: widget.width,
            height: widget.height,
            errorBuilder: widget.errorBuilder,
          );
        }
        if (snapshot.connectionState == ConnectionState.done &&
            widget.errorBuilder != null) {
          return widget.errorBuilder!(
            context,
            snapshot.error ?? StateError('Immagine non trovata'),
            snapshot.stackTrace,
          );
        }
        return SizedBox(width: widget.width, height: widget.height);
      },
    );
  }
}

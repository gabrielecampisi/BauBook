import 'dart:convert';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Compressed local background. Bounded for SharedPreferences, Web storage,
/// backups and safely importing shared themes. No source path or EXIF is kept.
class BauWallpaper {
  BauWallpaper._(this.encoded, Uint8List bytes)
    : bytes = bytes.asUnmodifiableView();
  static const maxBytes = 120 * 1024;
  static const maxDimension = 1600;
  static const maxInputBytes = 12 * 1024 * 1024;
  static const maxEncodedLength = ((maxBytes + 2) ~/ 3) * 4;
  final String encoded;
  final Uint8List bytes;

  static BauWallpaper? fromEncoded(Object? value) {
    if (value is! String || value.isEmpty || value.length > maxEncodedLength) {
      return null;
    }
    try {
      final bytes = base64Decode(value);
      if (bytes.isEmpty || bytes.length > maxBytes) return null;
      final info = img.JpegDecoder().startDecode(bytes);
      if (info == null ||
          info.width < 1 ||
          info.height < 1 ||
          info.width > maxDimension ||
          info.height > maxDimension) {
        return null;
      }
      return BauWallpaper._(value, bytes);
    } catch (_) {
      return null;
    }
  }
}

/// Run via compute on native. Re-encode a bounded still image into a fresh
/// RGB image to strip camera metadata and make all platforms use one format.
String? prepareBauWallpaper(Uint8List bytes) {
  if (bytes.isEmpty || bytes.length > BauWallpaper.maxInputBytes) return null;
  try {
    final decoder = img.findDecoderForData(bytes);
    if (decoder == null ||
        ![
          img.ImageFormat.jpg,
          img.ImageFormat.png,
          img.ImageFormat.webp,
        ].contains(decoder.format)) {
      return null;
    }
    final info = decoder.startDecode(bytes);
    if (info == null ||
        info.width < 1 ||
        info.height < 1 ||
        info.width * info.height > 24000000) {
      return null;
    }
    final decoded = decoder.decode(bytes, frame: 0);
    if (decoded == null) return null;
    final oriented = img.bakeOrientation(decoded);
    var scaled = oriented.width >= oriented.height
        ? (oriented.width > BauWallpaper.maxDimension
              ? img.copyResize(oriented, width: BauWallpaper.maxDimension)
              : oriented)
        : (oriented.height > BauWallpaper.maxDimension
              ? img.copyResize(oriented, height: BauWallpaper.maxDimension)
              : oriented);
    for (var attempt = 0; attempt < 4; attempt++) {
      final clean = img.Image(
        width: scaled.width,
        height: scaled.height,
        numChannels: 3,
      );
      img.fill(clean, color: img.ColorRgb8(255, 255, 255));
      img.compositeImage(clean, scaled);
      for (final quality in [76, 62, 48]) {
        final jpeg = img.encodeJpg(clean, quality: quality);
        if (jpeg.length <= BauWallpaper.maxBytes) return base64Encode(jpeg);
      }
      scaled = img.copyResize(
        scaled,
        width: (scaled.width * .7).round().clamp(1, BauWallpaper.maxDimension),
      );
    }
  } catch (_) {
    return null;
  }
  return null;
}

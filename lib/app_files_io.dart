import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/painting.dart' show FileImage;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Salva [bytes] nella cartella documenti dell'app e restituisce il percorso.
Future<String> saveAppFileBytes(Uint8List bytes, String fileName) async {
  final dir = await getApplicationDocumentsDirectory();
  final dest = p.join(dir.path, fileName);
  await File(dest).writeAsBytes(bytes, flush: true);
  return dest;
}

Future<Uint8List?> readAppFileBytes(String path) async {
  try {
    final file = File(path);
    return await file.exists() ? await file.readAsBytes() : null;
  } catch (_) {
    return null;
  }
}

Uint8List? readAppFileBytesSync(String path) {
  try {
    final file = File(path);
    return file.existsSync() ? file.readAsBytesSync() : null;
  } catch (_) {
    return null;
  }
}

Future<void> writeAppFileBytes(String path, Uint8List bytes) =>
    File(path).writeAsBytes(bytes, flush: true);

bool appFileExists(String path) {
  try {
    return File(path).existsSync();
  } catch (_) {
    return false;
  }
}

Future<void> evictAppFileImage(String path) async {
  try {
    await FileImage(File(path)).evict();
  } catch (_) {}
}

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Android's Storage Access Framework in local-only mode. Temporary files
/// avoid transferring a potentially large backup in a single platform message.
abstract final class AndroidLocalBackups {
  static const _channel = MethodChannel('it.baubook.app/local_backup');

  static Future<bool> save(Uint8List bytes, String name) async {
    final cache = await getTemporaryDirectory();
    final folder = await cache.createTemp('baubook_export_');
    try {
      final file = File(p.join(folder.path, 'backup.json'));
      await file.writeAsBytes(bytes, flush: true);
      return await _channel.invokeMethod<bool>('save', {
            'name': name,
            'path': file.path,
          }) ??
          false;
    } finally {
      await folder.delete(recursive: true);
    }
  }

  static Future<Uint8List?> restore() async {
    final path = await _channel.invokeMethod<String>('restore');
    if (path == null) return null;
    final file = File(path);
    try {
      return await file.readAsBytes();
    } finally {
      await file.delete();
    }
  }
}

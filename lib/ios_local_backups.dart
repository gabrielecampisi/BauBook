import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

/// Manual iOS backups are kept in the app's shared Documents directory.
/// Finder/Apple Devices can copy them without a cloud provider.
class IosLocalBackups {
  const IosLocalBackups(this.documents);

  final Directory documents;
  static const folderName = 'baubook_backups';

  Directory get _folder => Directory(p.join(documents.path, folderName));

  Future<File> save(Uint8List bytes, String fileName) async {
    await _folder.create(recursive: true);
    final stem = p.basenameWithoutExtension(p.basename(fileName));
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final file = File(p.join(_folder.path, '${stem}_$stamp.json'));
    final temporary = File('${file.path}.tmp');
    try {
      await temporary.writeAsBytes(bytes, flush: true);
      return await temporary.rename(file.path);
    } finally {
      if (await temporary.exists()) await temporary.delete();
    }
  }

  /// Include automatic copies and original filenames copied from a PC/Mac
  /// into Documents, as well as manually imported JSON in the backup folder.
  Future<List<File>> list() async {
    await _folder.create(recursive: true);
    final copies = <({File file, DateTime modified})>[];
    for (final dir in [
      _folder,
      Directory(p.join(documents.path, 'baubook_auto')),
      documents,
    ]) {
      if (!await dir.exists()) continue;
      await for (final entry in dir.list(followLinks: false)) {
        if (entry is! File ||
            p.extension(entry.path).toLowerCase() != '.json') {
          continue;
        }
        final name = p.basename(entry.path).toLowerCase();
        if (dir.path == documents.path &&
            !name.startsWith('baubook_') &&
            !name.startsWith('libretto_digitale')) {
          continue;
        }
        copies.add((file: entry, modified: await entry.lastModified()));
      }
    }
    copies.sort((a, b) => b.modified.compareTo(a.modified));
    return copies.map((copy) => copy.file).toList(growable: false);
  }
}

import 'dart:io';
import 'dart:typed_data';

import 'package:baubook/ios_local_backups.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory documents;
  late IosLocalBackups backups;

  setUp(() async {
    documents = await Directory.systemTemp.createTemp('baubook_local_test_');
    backups = IosLocalBackups(documents);
  });

  tearDown(() async => documents.delete(recursive: true));

  test(
    'local copies retain exact bytes and never replace earlier copies',
    () async {
      final first = await backups.save(
        Uint8List.fromList([1, 2, 3]),
        'baubook_20261212.json',
      );
      final second = await backups.save(
        Uint8List.fromList([4, 5, 6]),
        'baubook_20261212.json',
      );
      expect(
        p.dirname(first.path),
        p.join(documents.path, IosLocalBackups.folderName),
      );
      expect(first.path, isNot(second.path));
      expect(await first.readAsBytes(), [1, 2, 3]);
      expect(await second.readAsBytes(), [4, 5, 6]);
      expect(
        (await backups.list()).map((f) => f.path),
        unorderedEquals([first.path, second.path]),
      );
    },
  );

  test(
    'restore lists auto copies, imports and legacy PC copies, not other files',
    () async {
      expect(await backups.list(), isEmpty);
      final folder = Directory(
        p.join(documents.path, IosLocalBackups.folderName),
      );
      expect(await folder.exists(), isTrue);
      final imported = await File(p.join(folder.path, 'copied.json'))
          .writeAsString('{}');
      final automatic = await Directory(p.join(documents.path, 'baubook_auto'))
          .create();
      final auto = await File(
        p.join(automatic.path, 'baubook_auto_20261212.json'),
      ).writeAsString('{}');
      final legacy = await File(p.join(documents.path, 'baubook_20261211.json'))
          .writeAsString('{}');
      await File(p.join(documents.path, 'unrelated.json')).writeAsString('{}');
      await File(p.join(folder.path, 'unfinished.json.tmp'))
          .writeAsString('{}');
      expect(
        (await backups.list()).map((f) => f.path),
        unorderedEquals([imported.path, auto.path, legacy.path]),
      );
    },
  );
}

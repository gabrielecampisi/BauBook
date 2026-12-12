import 'dart:io';

import 'package:baubook/android_local_backups.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

class _Cache extends PathProviderPlatform {
  _Cache(this.path);
  final String path;
  @override
  Future<String?> getTemporaryPath() async => path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('it.baubook.app/local_backup');
  late Directory cache;
  late PathProviderPlatform previous;
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  setUp(() async {
    cache = await Directory.systemTemp.createTemp('baubook_android_backup_');
    previous = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _Cache(cache.path);
  });
  tearDown(() async {
    messenger.setMockMethodCallHandler(channel, null);
    PathProviderPlatform.instance = previous;
    await cache.delete(recursive: true);
  });

  test(
    'local export uses native local channel and cleans temporary file',
    () async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'save');
        expect(call.arguments['name'], 'backup.json');
        final file = File(call.arguments['path'] as String);
        expect(await file.readAsBytes(), [1, 2, 3]);
        return true;
      });
      expect(
        await AndroidLocalBackups.save(
          Uint8List.fromList([1, 2, 3]),
          'backup.json',
        ),
        isTrue,
      );
      expect(await cache.list().toList(), isEmpty);
    },
  );

  test(
    'cancellation does not create backup and removes temporary file',
    () async {
      messenger.setMockMethodCallHandler(channel, (call) async => null);
      expect(
        await AndroidLocalBackups.save(Uint8List.fromList([1]), 'backup.json'),
        isFalse,
      );
      expect(await AndroidLocalBackups.restore(), isNull);
      expect(await cache.list().toList(), isEmpty);
    },
  );

  test(
    'restore returns the imported bytes and removes only the cache copy',
    () async {
      final file = await File('${cache.path}/import.json')
          .writeAsBytes([4, 5, 6]);
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'restore');
        return file.path;
      });
      expect(await AndroidLocalBackups.restore(), [4, 5, 6]);
      expect(await file.exists(), isFalse);
    },
  );
}

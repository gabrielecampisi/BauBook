import 'dart:convert';
import 'dart:typed_data';

import 'package:baubook/app_files.dart';
import 'package:baubook/store.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('app_files su web: salva e rilegge i byte', () async {
    final bytes = Uint8List.fromList([1, 2, 3, 4, 5]);
    final path = await saveAppFileBytes(bytes, 'prova.png');
    expect(path, 'webfile:prova.png');
    expect(appFileExists(path), isTrue);
    expect(await readAppFileBytes(path), bytes);
    final read = await readAppFileBytes('webfile:prova.png');
    expect(read, bytes);
    expect(base64Decode(base64Encode(read!)), bytes);
  });

  test('restore su web salva i file e li associa agli animali', () async {
    SharedPreferences.setMockInitialValues({'auto_backup_enabled': false});
    FlutterSecureStorage.setMockInitialValues({});
    final store = AppStore();
    print('PRIMA LOAD');
    await store.load();
    print('DOPO LOAD');
    final bytes = Uint8List.fromList([9, 8, 7, 6]);
    final backup = Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          'app': 'baubook',
          'version': 1,
          'dogs': [
            {
              'id': 'd1',
              'name': 'Remi',
              'breed': '',
              'microchip': '',
              'birthDate': '2020-01-01T00:00:00.000',
              'photoPath': '/storage/emulated/0/Android/data/foto.png',
              'entries': [
                {
                  'id': 'e1',
                  'type': 'analysis',
                  'date': '2026-12-01T00:00:00.000',
                  'title': 'Analisi',
                  'notes': '',
                  'path': '/storage/emulated/0/Android/data/referto.png',
                  'extraPaths': [],
                },
              ],
            },
          ],
          'files': {
            'foto.png': base64Encode(bytes),
            'referto.png': base64Encode(bytes),
          },
        }),
      ),
    );
    print('PRIMA RESTORE');
    final result = await store.restoreBackupBytes(backup);
    print('DOPO RESTORE ${result.skippedFiles}');
    expect(result.skippedFiles, 0);
    final dog = store.dogs.single;
    expect(dog.photoPath, 'webfile:foto.png');
    expect(dog.entries.single.path, 'webfile:referto.png');
    expect(await readAppFileBytes(dog.photoPath!), bytes);
    final again = await store.restoreBackupBytes(backup);
    expect(again.skippedFiles, 0);
    expect(await readAppFileBytes(store.dogs.single.photoPath!), bytes);
  });
}

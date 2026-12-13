import 'dart:convert';
import 'dart:io';

import 'package:baubook/ai_privacy.dart';
import 'package:baubook/ai_backup.dart';
import 'package:baubook/gemini_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:baubook/models.dart';
import 'package:baubook/pet_journal.dart';
import 'package:baubook/pet_sitter_plan.dart';
import 'package:baubook/regional_formats.dart';
import 'package:baubook/notifications.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
// Test platform fake uses the existing resolved plugin, no dependency change.
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
import 'package:baubook/store.dart';
import 'package:baubook/utils.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Documents extends PathProviderPlatform {
  _Documents(this.path);
  final String path;
  @override
  Future<String?> getApplicationDocumentsPath() async => path;
}

class _FailingPreferences extends InMemorySharedPreferencesStore {
  _FailingPreferences()
    : super.withData({'flutter.auto_backup_enabled': false});
  bool failNextDog = false;
  bool failNextContacts = false;
  @override
  Future<bool> setValue(String valueType, String key, Object value) async {
    if (failNextContacts && key == 'flutter.useful_contacts_v1') {
      failNextContacts = false;
      return false;
    }
    if (failNextDog && key == 'flutter.dogs_v1') {
      failNextDog = false;
      return false;
    }
    return super.setValue(valueType, key, value);
  }
}

Dog _dog(String id, {String? photo}) => Dog(
  id: id,
  name: id,
  breed: '',
  microchip: '',
  birthDate: DateTime(2020),
  photoPath: photo,
);
Uint8List _backup(List<Dog> dogs, Map<String, String> files) =>
    Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          'app': 'baubook',
          'version': 1,
          'dogs': dogs.map((d) => d.toJson()).toList(),
          'files': files,
        }),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temp;
  late PathProviderPlatform oldPath;
  setUp(() async {
    temp = await Directory.systemTemp.createTemp('bau_integrity_');
    oldPath = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _Documents(temp.path);
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({'auto_backup_enabled': false});
  });
  tearDown(() async {
    PathProviderPlatform.instance = oldPath;
    await temp.delete(recursive: true);
  });

  test(
    'diario: modifica, riapertura, backup e cancellazione per animale',
    () async {
      final store = AppStore();
      await store.load();
      final a = _dog('journal-a'), b = _dog('journal-b');
      await store.saveDog(a);
      await store.saveDog(b);
      final original = JournalRecord(
        id: 'j',
        kind: JournalKind.meal,
        date: DateTime(2026, 12, 13, 8),
        text: 'Pasto',
        grams: 45,
      );
      await store.saveJournal(a.id, original);
      final updated = JournalRecord(
        id: 'j',
        kind: JournalKind.meal,
        date: original.date,
        text: 'Pasto modificato',
        grams: 50,
      );
      await store.saveJournal(a.id, updated);
      expect(a.journal.single.grams, 50);
      expect(b.journal, isEmpty);
      expect(a.entries, isEmpty);
      final reopened = AppStore();
      await reopened.load();
      expect(reopened.dogs.first.journal.single.text, 'Pasto modificato');
      final backup = await store.createBackupBytes();
      await store.deleteJournal(a.id, 'j');
      expect(a.journal, isEmpty);
      final result = await store.restoreBackupBytes(backup);
      expect(result.skippedEntries, 0);
      expect(store.dogs.first.journal.single.grams, 50);
      expect(store.dogs.last.journal, isEmpty);
    },
  );

  test('pet sitter: piano locale e ripristino isolato per animale', () async {
    final store = AppStore();
    await store.load();
    final a = _dog('sitter-a'), b = _dog('sitter-b');
    await store.saveDog(a);
    await store.saveDog(b);
    const plan = PetSitterPlan(feeding: 'Istruzioni', includeVet: true);
    await store.savePetSitter(a.id, plan);
    expect(a.petSitter.toJson(), plan.toJson());
    expect(b.petSitter.isEmpty, true);
    final reopened = AppStore();
    await reopened.load();
    expect(reopened.dogs.first.petSitter.feeding, 'Istruzioni');
    final backup = await store.createBackupBytes();
    await store.savePetSitter(a.id, const PetSitterPlan());
    final result = await store.restoreBackupBytes(backup);
    expect(result.skippedEntries, 0);
    expect(store.dogs.first.petSitter.includeVet, true);
    expect(store.dogs.last.petSitter.isEmpty, true);
  });
  test('backup regionale: ripristino preferenze, peso e valute', () async {
    final store = AppStore();
    await store.load();
    const formats = RegionalFormats(
      weight: WeightUnit.lb,
      distance: DistanceUnit.mi,
      volume: VolumeUnit.usFlOz,
      currency: 'USD',
    );
    await store.setRegionalFormats(formats);
    final dog = _dog('test');
    dog.entries.addAll([
      Entry(
        id: 'w',
        type: EntryType.weight,
        date: DateTime(2026),
        value: 10.123456789,
      ),
      Entry(
        id: 'c',
        type: EntryType.visit,
        date: DateTime(2026),
        cost: 15.5,
        costCurrency: 'USD',
      ),
    ]);
    await store.saveDog(dog);
    final bytes = await store.createBackupBytes();
    await store.setRegionalFormats(const RegionalFormats());
    final restored = await store.restoreBackupBytes(bytes);
    expect(restored.settingsRestoreFailed, false);
    expect(store.regionalFormats.toJson(), formats.toJson());
    expect(store.dogs.single.entries.first.value, 10.123456789);
    expect(store.dogs.single.entries.last.costCurrency, 'USD');
    expect(store.dogs.single.entries.last.cost, 15.5);
    await store.setRegionalFormats(const RegionalFormats());
  });

  test('backup: percorsi non validi rifiutati prima di scrivere', () async {
    final store = AppStore();
    await store.load();
    final dog = _dog('saved');
    await store.saveDog(dog);
    final file = File('${temp.path}/original.png');
    await file.writeAsString('original');
    for (final name in ['../bad', '/bad', r'..\bad']) {
      await expectLater(
        store.restoreBackupBytes(
          _backup(
            [_dog('new')],
            {
              'original.png': base64Encode([1]),
              name: base64Encode([2]),
            },
          ),
        ),
        throwsA(isA<BackupException>()),
      );
      expect(await file.readAsString(), 'original');
      expect(store.dogs.single.id, 'saved');
    }
  });

  test('backup: allegati omonimi isolati, vecchio file intatto', () async {
    final old = File('${temp.path}/original.png');
    await old.writeAsString('original');
    final store = AppStore();
    await store.load();
    await store.saveDog(_dog('old', photo: old.path));
    final result = await store.restoreBackupBytes(
      _backup(
        [_dog('new', photo: '/old/original.png')],
        {
          'original.png': base64Encode([1, 2, 3]),
        },
      ),
    );
    expect(result.skippedFiles, 0);
    expect(store.dogs.single.photoPath, isNot(old.path));
    expect(await File(store.dogs.single.photoPath!).readAsBytes(), [1, 2, 3]);
    expect(await old.readAsString(), 'original');
    final restored = AppStore();
    await restored.load();
    expect(restored.dogs.single.photoPath, store.dogs.single.photoPath);
  });

  test('nuovi ID univoci e ID precedenti invariati', () {
    final store = AppStore();
    final ids = {for (var i = 0; i < 10000; i++) store.newId()};
    expect(ids, hasLength(10000));
    expect(ids.every((id) => RegExp(r'^[0-9a-f]{32}$').hasMatch(id)), isTrue);
    final old = _dog('123456789');
    expect(Dog.fromJson(old.toJson()).id, old.id);
  });

  test(
    'backup: esportazione con due file omonimi e riferimenti condivisi',
    () async {
      final a = File('${temp.path}/a/referto.pdf');
      final b = File('${temp.path}/b/referto.pdf');
      await a.parent.create();
      await b.parent.create();
      await a.writeAsString('referto A');
      await b.writeAsString('referto B');
      final store = AppStore();
      await store.load();
      final dog = _dog('dog');
      dog.entries.add(
        Entry(
          id: 'old-entry',
          type: EntryType.analysis,
          date: DateTime(2026),
          path: a.path,
          extraPaths: [b.path, a.path],
        ),
      );
      await store.saveDog(dog);
      final bytes = await store.createBackupBytes();
      final decoded = jsonDecode(utf8.decode(bytes)) as Map;
      expect(decoded['files'], hasLength(2));
      expect(dog.entries.single.attachments, [a.path, b.path, a.path]);
      final restored = await store.restoreBackupBytes(bytes);
      expect(restored.skippedFiles, 0);
      final paths = store.dogs.single.entries.single.attachments;
      expect(paths[0], paths[2]);
      expect(paths[0], isNot(paths[1]));
      expect(await File(paths[0]).readAsString(), 'referto A');
      expect(await File(paths[1]).readAsString(), 'referto B');
    },
  );

  test(
    'backup: solo con password si possono esportare le chiavi API',
    () async {
      final store = AppStore();
      await store.load();
      await store.setApiKey(AiProvider.gemini, 'regression-test-key');
      final plain = jsonDecode(utf8.decode(await store.createBackupBytes()));
      expect(plain['ai'], isNot(contains('keys')));
      final protected = await store.createBackupBytes(
        password: 'test-password',
      );
      final outer = jsonDecode(utf8.decode(protected)) as Map;
      expect(outer['encrypted'], true);
      final clear = await BackupCrypto.decrypt('test-password', outer);
      expect(await AiBackupCrypto.decrypt(clear!['ai']['keys']), {
        'gemini': 'regression-test-key',
      });
      final excluded = await store.createBackupBytes(
        password: 'test-password',
        includeApiKeys: false,
      );
      final noKeys = await BackupCrypto.decrypt(
        'test-password',
        jsonDecode(utf8.decode(excluded)) as Map,
      );
      expect(noKeys!['ai'], isNot(contains('keys')));
      await store.setApiKey(AiProvider.gemini, 'current-key');
      await store.restoreBackupBytes(
        Uint8List.fromList(utf8.encode(jsonEncode(plain))),
      );
      expect(store.keyFor(AiProvider.gemini), 'current-key');
      final legacy = {
        'app': 'baubook',
        'version': 1,
        'dogs': [],
        'ai': {
          'keys': await AiBackupCrypto.encrypt({'gemini': 'legacy-key'}),
        },
      };
      final result = await store.restoreBackupBytes(
        Uint8List.fromList(utf8.encode(jsonEncode(legacy))),
      );
      expect(result.restoredKeys, 1);
      expect(store.keyFor(AiProvider.gemini), 'legacy-key');
    },
  );

  test('backup senza animali e preferenze: ripristino valido', () async {
    final store = AppStore();
    await store.load();
    await store.setDefaults(ownerName: 'Test');
    final bytes = await store.createBackupBytes();
    await store.setDefaults(ownerName: 'Changed');
    final result = await store.restoreBackupBytes(bytes);
    expect(result.dogs, 0);
    expect(store.defaultOwnerName, 'Test');
  });

  test(
    'salvataggio: conserva ultima copia leggibile dopo archivio corrotto',
    () async {
      final good = jsonEncode([_dog('original').toJson()]);
      SharedPreferences.setMockInitialValues({
        'dogs_v1': 'invalid',
        'dogs_v1_bak': good,
        'auto_backup_enabled': false,
      });
      final store = AppStore();
      await store.load();
      expect(store.dogs.single.id, 'original');
      await Future.wait([store.saveDog(_dog('a')), store.saveDog(_dog('b'))]);
      final prefs = await SharedPreferences.getInstance();
      expect((jsonDecode(prefs.getString('dogs_v1')!) as List).length, 3);
      expect((jsonDecode(prefs.getString('dogs_v1_bak')!) as List).length, 2);
      expect(store.dogs.map((d) => d.id), ['original', 'a', 'b']);
    },
  );

  test(
    'salvataggio: dato non finito non contamina archivio o memoria',
    () async {
      final store = AppStore();
      await store.load();
      final dog = _dog('saved');
      await store.saveDog(dog);
      final invalid = Entry(
        id: 'bad',
        date: DateTime(2026),
        type: EntryType.weight,
        value: double.nan,
      );
      await expectLater(
        store.saveEntry(dog, invalid),
        throwsA(isA<JsonUnsupportedObjectError>()),
      );
      expect(dog.entries, isEmpty);
      await store.saveEntry(
        dog,
        Entry(
          id: 'valid',
          date: DateTime(2026),
          type: EntryType.weight,
          value: 12.5,
        ),
      );
      final reopened = AppStore();
      await reopened.load();
      expect(reopened.dogs.single.entries.single.value, 12.5);
    },
  );

  test(
    'scadenza disattivata e ricorrenza personalizzata si conservano',
    () async {
      final store = AppStore();
      await store.load();
      final dog = _dog('saved');
      await store.saveDog(dog);
      final entry = Entry(
        id: 'v',
        type: EntryType.vaccine,
        date: DateTime(2026),
        nextDateExplicit: true,
        repeatMonths: 6,
      );
      await store.saveEntry(dog, entry);
      expect(entry.nextDate, isNull);
      final copy = Entry.fromJson(entry.toJson());
      expect(copy.nextDateExplicit, isTrue);
      expect(entryRepeatMonths(copy), 6);
      expect(
        Entry.fromJson({'id': 'old', 'type': 'vaccine', 'date': '2026-01-01'})
            .nextDateExplicit,
        isFalse,
      );
    },
  );

  test(
    'giorni terapia e file calendario usano date civili e testo escaped',
    () {
      final e = Entry(
        id: 't',
        type: EntryType.therapy,
        date: DateTime(2026, 12, 9, 20),
        endDate: DateTime(2026, 12, 10),
      );
      expect(e.totalDays, 2);
      expect(
        icsForEntry('Luna, Rex', 'a;b\nnota', DateTime(2026, 10, 25)),
        contains(r'SUMMARY:Luna\, Rex: a\;b\nnota'),
      );
      expect(finiteNumber('NaN'), isNull);
      expect(finiteNumber('Infinity'), isNull);
      expect(finiteNumber('1.25'), 1.25);
    },
  );

  test('privacy: protegge telefono noto anche con separatori diversi', () {
    final dog = _dog('saved')..ownerPhone = '06 1234 5678';
    final result = AiPrivacy([dog], []).encode('chiama 06.1234.5678');
    expect(result, isNot(contains('1234')));
    expect(result, contains('RISERVATO'));
  });
  test('errore di scrittura: rollback in memoria e su disco', () async {
    final platform = _FailingPreferences();
    SharedPreferencesStorePlatform.instance = platform;
    final store = AppStore();
    await store.load();
    final dog = _dog('saved');
    await store.saveDog(dog);
    platform.failNextDog = true;
    dog.name = 'changed';
    await expectLater(store.saveDog(dog), throwsStateError);
    expect(dog.name, 'saved');
    final reopened = AppStore();
    await reopened.load();
    expect(reopened.dogs.single.name, 'saved');
  });

  test('avvio: ricrea promemoria non terapeutici dopo init', () async {
    final store = AppStore();
    await store.load();
    final dog = _dog('saved');
    final day = DateTime.now().add(const Duration(days: 10));
    dog.entries.add(
      Entry(
        id: 'vaccine',
        type: EntryType.vaccine,
        date: DateTime(2026),
        nextDate: day,
      ),
    );
    await store.saveDog(dog);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    const channel = MethodChannel('dexterous.com/flutter/local_notifications');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final scheduled = <Map<dynamic, dynamic>>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'initialize':
        case 'requestNotificationsPermission':
        case 'canScheduleExactNotifications':
          return true;
        case 'pendingNotificationRequests':
          return [];
        case 'cancel':
          return null;
        case 'cancelAll':
          return null;
        case 'zonedSchedule':
          scheduled.add(Map<dynamic, dynamic>.from(call.arguments as Map));
          return null;
        default:
          throw MissingPluginException(call.method);
      }
    });
    try {
      await Notifications.init();
      await store.refreshNotifications();
      expect(
        scheduled,
        hasLength(2),
      ); // due scadenze coperte, nessun avviso di riapertura
    } finally {
      messenger.setMockMethodCallHandler(channel, null);
      debugDefaultTargetPlatformOverride = null;
      await Notifications.init();
    }
  });
  test(
    'ripristino: errore contatti non sostituisce animali o allegati',
    () async {
      final platform = _FailingPreferences();
      SharedPreferencesStorePlatform.instance = platform;
      final store = AppStore();
      await store.load();
      final file = File('${temp.path}/original.png');
      await file.writeAsString('original');
      await store.saveDog(_dog('saved', photo: file.path));
      final raw = {
        'app': 'baubook',
        'version': 1,
        'dogs': [_dog('replacement', photo: '/old/original.png').toJson()],
        'files': {
          'original.png': base64Encode([1, 2]),
        },
        'contacts': [UsefulContact(id: 'new', name: 'New').toJson()],
      };
      platform.failNextContacts = true;
      await expectLater(
        store.restoreBackupBytes(
          Uint8List.fromList(utf8.encode(jsonEncode(raw))),
        ),
        throwsStateError,
      );
      expect(store.dogs.single.id, 'saved');
      expect(await file.readAsString(), 'original');
      expect((await temp.list().toList()).whereType<Directory>(), isEmpty);
      final reopened = AppStore();
      await reopened.load();
      expect(reopened.dogs.single.id, 'saved');
    },
  );

  test(
    'backup: URL di provider differente non riceve la chiave esistente',
    () async {
      final store = AppStore();
      await store.load();
      await store.setCustomBaseUrl('https://old.example/v1');
      await store.setApiKey(AiProvider.custom, 'test-key');
      final raw = {
        'app': 'baubook',
        'version': 1,
        'dogs': [],
        'ai': {'baseUrl': 'https://other.example/v1'},
      };
      final result = await store.restoreBackupBytes(
        Uint8List.fromList(utf8.encode(jsonEncode(raw))),
      );
      expect(result.preservedCustomProvider, isTrue);
      expect(store.customBaseUrl, 'https://old.example/v1');
      expect(store.keyFor(AiProvider.custom), 'test-key');
    },
  );

  test(
    'Agent: chiarimento conserva il contesto senza inviare dati personali',
    () async {
      final dog = _dog('Luna')
        ..ownerPhone = '06 1234 5678'
        ..ownerName = 'Mario Rossi';
      var called = false;
      await http.runWithClient(
        () => GeminiService.ask(
          AiProvider.groq,
          'fake',
          'oggi',
          [dog],
          () => 'new',
          customModels: ['test'],
          previousRequest: 'Registra terapia a Luna Mario Rossi 06.1234.5678',
        ),
        () => MockClient((req) async {
          called = true;
          expect(req.body, contains('RICHIESTA PRECEDENTE DA CHIARIRE'));
          expect(req.body, contains('ANIMALE_1'));
          expect(req.body, isNot(contains('Mario')));
          expect(req.body, isNot(contains('1234')));
          return http.Response(
            jsonEncode({
              'choices': [
                {
                  'message': {'content': 'Quale farmaco?'},
                },
              ],
            }),
            200,
          );
        }),
      );
      expect(called, isTrue);
    },
  );
}

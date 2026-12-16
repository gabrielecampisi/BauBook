import 'dart:io';
import 'dart:convert';

import 'package:baubook/changelog.dart';
import 'package:baubook/gemini_service.dart';
import 'package:baubook/l10n.dart';
import 'package:baubook/models.dart';
import 'package:baubook/pdf_export.dart';
import 'package:baubook/utils.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _langs = ['en', 'fr', 'es', 'de'];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => initializeDateFormatting());
  tearDown(() => L10n.code = 'it');

  test('cataloghi generati e dati liberi', () {
    for (final lang in L10n.supported) {
      L10n.code = lang;
      expect(l10n.localeName, lang);
      expect(tr('Nome personale Zxq'), 'Nome personale Zxq');
      expect(l10n.ageMonths(0), contains('0'));
      expect(l10n.ageYears(1), contains('1'));
      expect(l10n.ageYears(2), contains('2'));
      expect(l10n.petsAdded(2, 'Fido {names}'), contains('Fido {names}'));
      expect(fmtDate(DateTime(2026, 3, 4)), isNotEmpty);
    }
  });

  test('novità e aiuto predefinito seguono il cambio lingua', () {
    List<String> changes(String version) =>
        changelog.firstWhere((r) => r.version == version).changes;
    L10n.code = 'it';
    expect(changes('1.0.5').last, contains('Condivisione'));
    for (final lang in _langs) {
      L10n.code = lang;
      expect(changes('1.0.5').last, isNot(contains('Condivisione')));
      expect(
        GeminiService.supportedCapabilities,
        isNot(contains('Ecco cosa posso fare')),
      );
    }
  });

  test('errori provider non espongono il corpo della risposta', () async {
    L10n.code = 'en';
    final dog = Dog(
      id: 'd',
      name: 'Fido',
      breed: '',
      microchip: '',
      birthDate: DateTime(2020),
    );
    for (final provider in [AiProvider.gemini, AiProvider.groq]) {
      await expectLater(
        http.runWithClient(
          () => GeminiService.ask(
            provider,
            'fake-key',
            'record vaccine for Fido',
            [dog],
            () => 'new',
            customModels: ['test'],
          ),
          () => MockClient(
            (_) async =>
                http.Response('{"error":{"message":"secret-value"}}', 401),
          ),
        ),
        throwsA(
          isA<AssistantException>().having(
            (e) => e.message,
            'message',
            allOf(contains('401'), isNot(contains('secret-value'))),
          ),
        ),
      );
    }
  });

  test('ARB: parità esatta delle chiavi e messaggi non vuoti', () {
    Map<String, dynamic> read(String lang) =>
        jsonDecode(File('lib/l10n/app_$lang.arb').readAsStringSync())
            as Map<String, dynamic>;
    final template = read('it');
    final keys = template.keys.where((k) => !k.startsWith('@')).toSet();
    expect(keys.length, greaterThan(750));
    for (final lang in L10n.supported) {
      final catalog = read(lang);
      expect(
        catalog.keys.where((k) => !k.startsWith('@')).toSet(),
        keys,
        reason: lang,
      );
      for (final key in keys) {
        expect(catalog[key], isA<String>());
        expect(
          (catalog[key] as String).trim(),
          isNotEmpty,
          reason: '$lang: $key',
        );
        final message = catalog[key] as String;
        final base = template[key] as String;
        if (!base.contains(', plural,') && !base.contains(', select,')) {
          Set<String> placeholders(String text) =>
              RegExp(r'\{(\w+)\}').allMatches(text).map((m) => m[1]!).toSet();
          expect(
            placeholders(message),
            placeholders(base),
            reason: '$lang: $key',
          );
        }
      }
    }
    final report = File('build/l10n_untranslated.json');
    if (report.existsSync()) {
      expect(jsonDecode(report.readAsStringSync()), isEmpty);
    }
  });

  test(
    'titoli predefiniti tradotti solo in visualizzazione, testi liberi no',
    () {
      final def = Entry(
        id: 'a',
        type: EntryType.deworming,
        date: DateTime(2026),
      )..title = 'Sverminazione';
      final free = Entry(
        id: 'b',
        type: EntryType.deworming,
        date: DateTime(2026),
      )..title = 'Il mio vermifugo Zxq';
      L10n.code = 'en';
      expect(def.displayTitle, 'Deworming');
      expect(def.title, 'Sverminazione');
      expect(free.displayTitle, 'Il mio vermifugo Zxq');
      expect(displayKnownValue('Collare', parasiteKinds), 'Collar');
      expect(displayKnownValue('Farmaco', parasiteKinds), 'Farmaco');
      L10n.code = 'it';
      expect(def.displayTitle, 'Sverminazione');
    },
  );

  test('tutte le associazioni legacy risolvono il messaggio ARB corretto', () {
    Map<String, dynamic> read(String file) =>
        jsonDecode(File('lib/l10n/$file').readAsStringSync())
            as Map<String, dynamic>;
    final aliases = read('legacy_ids.json');
    final source = read('app_it.arb');
    expect(aliases.values.toSet().length, aliases.length);
    for (final lang in L10n.supported) {
      L10n.code = lang;
      final catalog = read('app_$lang.arb');
      for (final alias in aliases.entries) {
        final id = alias.value as String;
        final metadata = source['@$id'] as Map<String, dynamic>?;
        final params = metadata?['placeholders'] as Map<String, dynamic>? ?? {};
        final args = {for (final p in params.keys) p: 'Zxq_$p'};
        final expected = (catalog[id] as String)
            .replaceAll("''", "'")
            .replaceAllMapped(RegExp(r'\{(\w+)\}'), (m) => args[m[1]] ?? m[0]!);
        expect(trp(alias.key, args), expected, reason: '$lang: $id');
      }
    }
  });

  test('titoli personali omonimi ai preset e compatibilità backup', () {
    final old = Entry(
      id: 'old',
      type: EntryType.surgery,
      date: DateTime(2026),
      title: 'Sterilizzazione',
    );
    final personal = Entry(
      id: 'personal',
      type: EntryType.surgery,
      date: DateTime(2026),
      title: 'Sterilizzazione',
      titleIsPreset: false,
    );
    final preset = Entry(
      id: 'preset',
      type: EntryType.surgery,
      date: DateTime(2026),
      title: 'Sterilizzazione',
      titleIsPreset: true,
    );
    expect(old.toJson().containsKey('titleIsPreset'), isFalse);
    for (final lang in L10n.supported) {
      L10n.code = lang;
      expect(Entry.fromJson(personal.toJson()).displayTitle, 'Sterilizzazione');
      expect(
        Entry.fromJson(preset.toJson()).displayTitle,
        tr('Sterilizzazione'),
      );
      expect(Entry.fromJson(old.toJson()).displayTitle, tr('Sterilizzazione'));
      expect(
        l10n.deleteAnimalConfirmation('Salva {name}'),
        contains('Salva {name}'),
      );
      expect(AiProvider.custom.label, l10n.customAiProvider);
      if (lang != 'it') {
        expect(AiProvider.custom.label, isNot('Altro provider OpenAI'));
      }
    }
  });

  test('il PDF si genera in ogni lingua con il locale attivo', () async {
    final dog = Dog(
      id: 'd',
      name: 'Zorbo',
      breed: 'Zxq',
      microchip: '1',
      birthDate: DateTime(2020),
      entries: [
        for (final ty in EntryType.values)
          Entry(id: ty.name, type: ty, date: DateTime(2026, 3, 4))
            ..title = 'Sverminazione',
      ],
    );
    final sizes = <String, int>{};
    for (final lang in ['it', ..._langs]) {
      L10n.code = lang;
      final bytes = await buildDogPdf(dog);
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
      sizes[lang] = bytes.length;
    }
    // Contenuti diversi per lingua (un PDF tutto italiano avrebbe stessa dimensione).
    expect(sizes.values.toSet().length, greaterThan(1));
  });

  test(
    'il testo estratto dal PDF segue la lingua e conserva i dati liberi',
    () async {
      const titles = {
        'it': 'Libretto Sanitario di Zorbo',
        'en': 'Health Record for Zorbo',
        'fr': 'Carnet de santé de Zorbo',
        'es': 'Cartilla sanitaria de Zorbo',
        'de': 'Gesundheitspass für Zorbo',
      };
      final dir = await Directory.systemTemp.createTemp('baubook_pdf_test_');
      try {
        for (final entry in titles.entries) {
          L10n.code = entry.key;
          final dog = Dog(
            id: 'd',
            name: 'Zorbo',
            breed: 'RazzaLiberaZxq',
            microchip: '1',
            birthDate: DateTime(2020),
          );
          final file = File('${dir.path}/test.pdf');
          await file.writeAsBytes(await buildDogPdf(dog));
          final result = await Process.run('/usr/bin/swift', [
            '-e',
            'import Foundation; import PDFKit; guard let d = PDFDocument(url: URL(fileURLWithPath: CommandLine.arguments[1])), let s = d.string else { exit(1) }; print(s)',
            file.path,
          ]);
          expect(result.exitCode, 0, reason: '${result.stderr}');
          expect(result.stdout, contains(entry.value), reason: entry.key);
          expect(result.stdout, contains('RazzaLiberaZxq'), reason: entry.key);
        }
      } finally {
        await dir.delete(recursive: true);
      }
    },
    timeout: const Timeout(Duration(minutes: 2)),
    skip: Platform.isMacOS ? false : 'Richiede PDFKit su macOS',
  );
}

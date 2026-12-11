import 'dart:io';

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

/// Parole/sigle che restano uguali in tutte le lingue.
bool _sameEverywhere(String s) =>
    !RegExp(r'[a-zàèéìòù]{4,}').hasMatch(s.toLowerCase()) ||
    const {
      'Email',
      'Microchip',
      'Spray',
      'Shampoo',
      'Spot-On',
      'Totale',
      'Provider',
      'Sistema',
      'Tipo',
      'Note',
      'Colore',
      'Calendario',
      'Peso',
      'Peso (kg)',
      'Veterinario',
      'Disclaimer',
      'veterinario',
      'Tipo: {v}',
      'Menu',
      'Stop',
      'WhatsApp',
      'Backup',
    }.contains(s);

final _lit = RegExp(
  r"""\b(?:tr|trp)\(\s*((?:(?:'(?:[^'\\\n]|\\.)*'|"(?:[^"\\\n]|\\.)*")\s*)+)""",
);
final _part = RegExp(
  r"""'((?:[^'\\\n]|\\.)*)'|"((?:[^"\\\n]|\\.)*)" """.trim(),
);

Set<String> _placeholders(String s) =>
    RegExp(r'\{(\w+)\}').allMatches(s).map((m) => m.group(1)!).toSet();

void main() {
  setUpAll(() => initializeDateFormatting());
  tearDown(() => L10n.code = 'it');

  test('precedenza catalogo locale, poi inglese e testo originale', () {
    const primary = {
      'en': {'k': 'English', 'only': 'English only'},
      'fr': {'own': 'français'},
    };
    const extra = {
      'en': {'extra': 'English extra'},
      'fr': {'k': 'français supplémentaire'},
    };
    expect(
      lookupTranslation('k', 'fr', primary, extra),
      'français supplémentaire',
    );
    expect(lookupTranslation('own', 'fr', primary, extra), 'français');
    expect(lookupTranslation('only', 'fr', primary, extra), 'English only');
    expect(lookupTranslation('extra', 'fr', primary, extra), 'English extra');
    expect(lookupTranslation('missing', 'fr', primary, extra), 'missing');
    expect(lookupTranslation('k', 'it', primary, extra), 'k');
  });

  test('novità e aiuto predefinito seguono il cambio lingua', () {
    L10n.code = 'it';
    expect(changelog.first.changes.last, contains('Condivisione'));
    for (final lang in _langs) {
      L10n.code = lang;
      expect(changelog.first.changes.last, isNot(contains('Condivisione')));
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

  test(
    'ogni chiave tr()/trp() letterale in lib ha una traduzione coerente',
    () {
      // Limite: controlla solo i letterali passati direttamente a tr()/trp();
      // non prova la copertura di testi costruiti dinamicamente o non avvolti.
      final keys = <String, String>{};
      for (final f in Directory('lib').listSync(recursive: true)) {
        if (f is! File || !f.path.endsWith('.dart')) continue;
        if (f.path.endsWith('l10n.dart') ||
            f.path.endsWith('l10n_extra.dart')) {
          continue;
        }
        for (final m in _lit.allMatches(f.readAsStringSync())) {
          final k = _part
              .allMatches(m.group(1)!)
              .map((p) => p.group(1) ?? p.group(2)!)
              .join()
              .replaceAll("\\'", "'")
              .replaceAll(r'\"', '"')
              .replaceAll(r'\n', '\n');
          keys[k] = f.path;
        }
      }
      expect(keys.length, greaterThan(300));
      final missing = <String>[];
      final badPlaceholders = <String>[];
      for (final lang in _langs) {
        L10n.code = lang;
        for (final e in keys.entries) {
          final k = e.key;
          if (k.contains(r'$')) continue;
          final t = L10n.t(k);
          if (t == k && !_sameEverywhere(k)) {
            missing.add('$lang: $k (${e.value})');
          }
          if (!_placeholders(k).containsAll(_placeholders(t)) ||
              !_placeholders(t).containsAll(_placeholders(k))) {
            badPlaceholders.add('$lang: $k');
          }
        }
      }
      expect(badPlaceholders, isEmpty);
      expect(missing, isEmpty, reason: missing.take(40).join('\n'));
    },
  );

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
        'it': 'Libretto sanitario personale',
        'en': 'Personal health record',
        'fr': 'Carnet de santé personnel',
        'es': 'Cartilla sanitaria personal',
        'de': 'Persönlicher Gesundheitspass',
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
    skip: Platform.isMacOS ? false : 'Richiede PDFKit su macOS',
  );
}

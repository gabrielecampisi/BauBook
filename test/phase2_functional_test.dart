import 'dart:convert';

import 'package:baubook/ai_privacy.dart';
import 'package:baubook/external_links.dart';
import 'package:baubook/gemini_service.dart';
import 'package:baubook/l10n.dart';
import 'package:baubook/models.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

Dog _archive() => Dog(
  id: 'private-dog-id',
  name: 'LunaUnica',
  breed: '',
  microchip: '',
  ownerName: 'Mario Rossi',
  vetPhone: '0612345678',
  birthDate: DateTime(2019),
  entries: [
    Entry(
      id: 'old-vax',
      type: EntryType.vaccine,
      title: 'AntirabbicaSpeciale',
      date: DateTime(2020, 5, 17),
      notes: 'NotaMedicaSegreta',
    ),
    Entry(
      id: 'old-analysis',
      type: EntryType.analysis,
      title: 'EmocromoSpeciale',
      date: DateTime(2021, 6, 18),
    ),
    for (var i = 0; i < 65; i++)
      Entry(
        id: 'weight-$i',
        type: EntryType.weight,
        value: 10 + i / 10,
        date: DateTime(2025, 1, i + 1),
      ),
  ],
);

void main() {
  tearDown(() => L10n.code = 'it');

  test('fallback nome localizzato senza alterare nomi reali o archivi', () {
    final raw = _archive().toJson()..remove('name');
    final dog = Dog.fromJson(raw);
    expect(dog.name, '');
    for (final lang in L10n.supported) {
      L10n.code = lang;
      expect(dog.displayName, l10n.msgSenzaNome);
      expect(dog.toJson()['name'], '');
      expect(l10n.analysisShareSubject('Luna'), contains('Luna'));
      expect(l10n.healthTools, isNotEmpty);
      expect(l10n.petSpayed, isNotEmpty);
      expect(l10n.petNeutered, isNotEmpty);
    }
    L10n.code = 'en';
    final named = Dog.fromJson(raw..['name'] = 'Senza nome');
    expect(named.displayName, 'Senza nome');
    expect(named.toJson()['name'], 'Senza nome');
  });

  test(
    'storico mirato: vaccinazione vecchia in cinque lingue, senza dati privati',
    () {
      final dog = _archive();
      for (final query in [
        'Quando è stata l’ultima vaccinazione?',
        'When was the last vaccine?',
        'Quand a eu lieu la dernière vaccination?',
        'Cuándo fue la última vacuna?',
        'Wann war die letzte Impfung?',
      ]) {
        final p = AiPrivacy([dog], []);
        final history = p.history(query: query, focused: true);
        expect(history, contains('[VOCE_1] 2020-05-17'));
        expect(history, contains('STORICO PARZIALE'));
        expect(history, isNot(contains(' — weight')));
        for (final secret in [
          'LunaUnica',
          'Mario',
          'Rossi',
          '0612345678',
          'old-vax',
          'AntirabbicaSpeciale',
          'NotaMedicaSegreta',
        ]) {
          expect(history, isNot(contains(secret)), reason: secret);
        }
      }
      final p = AiPrivacy([dog], []);
      final broad = p.history();
      expect(broad, contains('[VOCE_1]'));
      expect(broad, contains('[VOCE_2]'));
      expect(RegExp(r'\[VOCE_\d+\]').allMatches(broad), hasLength(40));
    },
  );

  test(
    'storico: titolo e data vecchi, prima pesata, riferimenti espliciti',
    () {
      final p = AiPrivacy([_archive()], []);
      expect(
        p.history(query: 'Quando EmocromoSpeciale?', focused: true),
        contains('[VOCE_2] 2021-06-18'),
      );
      expect(
        p.history(query: 'Cosa ho registrato il 17/05/2020?', focused: true),
        contains('[VOCE_1] 2020-05-17'),
      );
      final first = p.history(
        query: 'Quale è stato il primo peso?',
        focused: true,
      );
      expect(first, contains('[VOCE_3] 2025-01-01'));
      expect(RegExp(r'\[VOCE_\d+\]').allMatches(first), hasLength(40));
      expect(
        p.history(
          query: 'mostra pesi',
          referencedEntries: {'VOCE_1'},
          focused: true,
        ),
        contains('[VOCE_1] 2020-05-17'),
      );
    },
  );

  test(
    'provider: lo storico mirato non trasmette dati di animali non richiesti',
    () async {
      final dog = _archive();
      final other = Dog.fromJson(
        dog.toJson()
          ..['id'] = 'another-id'
          ..['name'] = 'CamillaUnica',
      );
      // A separate animal/entry list with a distinguishable record.
      other.entries = [
        Entry(
          id: 'other-entry',
          type: EntryType.vaccine,
          date: DateTime(2019, 7, 8),
        ),
      ];
      var calls = 0;
      final answer = await http.runWithClient(
        () => GeminiService.ask(
          AiProvider.groq,
          'fake-key',
          'Quando è stata l’ultima vaccinazione di LunaUnica?',
          [dog, other],
          () => 'new-id',
          customModels: ['test'],
        ),
        () => MockClient((request) async {
          calls++;
          final body = jsonDecode(request.body) as Map;
          final system = (body['messages'] as List).first['content'] as String;
          expect(system, contains('[VOCE_1] 2020-05-17'));
          expect(system, contains('STORICO PARZIALE'));
          expect(system, isNot(contains('2019-07-08')));
          expect(system, isNot(contains(' — weight')));
          for (final secret in [
            'LunaUnica',
            'CamillaUnica',
            'Mario Rossi',
            'AntirabbicaSpeciale',
            'old-vax',
          ]) {
            expect(request.body, isNot(contains(secret)));
          }
          return http.Response(
            jsonEncode({
              'choices': [
                {
                  'message': {'content': '2020-05-17'},
                },
              ],
            }),
            200,
          );
        }),
      );
      expect(calls, 1);
      expect(answer.actions, isEmpty);
    },
  );

  testWidgets('apertura link: successo, rifiuto ed eccezione', (t) async {
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    final messenger = t.binding.defaultBinaryMessenger;
    var outcome = 0;
    var calls = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method != 'launch') return false;
      calls++;
      expect(call.arguments['useWebView'], false);
      if (outcome == 2) throw PlatformException(code: 'no_handler');
      return outcome == 0;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    for (outcome = 0; outcome < 3; outcome++) {
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => openExternalLink(
                  context,
                  Uri(scheme: 'tel', path: '123'),
                  errorMessage: l10n.msgImpossibileAvviareLaChiamata,
                ),
                child: const Text('Apri'),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('Apri'));
      await t.pumpAndSettle();
      expect(
        find.text(l10n.msgImpossibileAvviareLaChiamata),
        outcome == 0 ? findsNothing : findsOneWidget,
      );
      expect(t.takeException(), isNull);
    }
    expect(calls, 3);
  });
}

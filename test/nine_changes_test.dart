import 'dart:convert';

import 'package:baubook/ai_privacy.dart';
import 'package:baubook/gemini_service.dart';
import 'package:baubook/models.dart';
import 'package:baubook/pdf_export.dart';
import 'package:baubook/screens/dog_list_screen.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:baubook/screens/assistant_screen.dart';
import 'package:baubook/screens/dog_detail_screen.dart';
import 'package:baubook/store.dart';
import 'package:baubook/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Dog sample() => Dog(
  id: 'secret-id-2939',
  name: 'Fuffi Unico',
  breed: 'Labrador',
  microchip: '987654321012345',
  birthDate: DateTime(2020),
  ownerName: 'Luigi Esempio',
  ownerPhone: '+39 06 12345678',
  vetName: 'Mario Rossi',
  vetPhone: '06 87654321',
  vetMobile: '333 1234567',
  entries: [
    Entry(
      id: 'secret-entry',
      type: EntryType.therapy,
      date: DateTime(2026, 12, 1),
      title: 'FarmacoAmoxicillina',
      notes: 'Mario Rossi 333-1234567 via Verdi 123, mail: prova@example.com',
      dosage: '2 mg',
      endDate: DateTime(2026, 12, 15),
    ),
  ],
);

void main() {
  setUpAll(() => initializeDateFormatting('it'));
  test('backup: nuovi campi mantengono compatibilità con i vecchi dati', () {
    final old = Entry.fromJson({
      'id': 'old',
      'type': 'therapy',
      'date': '2026-12-01',
    });
    expect(old.reminders.single.everyDays, 1);
    expect(old.reminders.single.hour, 9);
    expect(old.excludeFromPdf, false);
    final entry = Entry(
      id: 'new',
      type: EntryType.analysis,
      date: DateTime(2026),
      path: 'first.pdf',
      extraPaths: ['second.png', 'third.pdf'],
      excludeFromPdf: true,
    );
    final copy = Entry.fromJson(jsonDecode(jsonEncode(entry.toJson())));
    expect(copy.attachments, ['first.pdf', 'second.png', 'third.pdf']);
    expect(copy.excludeFromPdf, true);
    old.reminders = [];
    expect(Entry.fromJson(old.toJson()).reminders, isEmpty);
  });

  test('terapia: ogni N giorni, più orari, fine inclusa, nessuna notifica dopo fine', () {
    final e = Entry(
      id: 't',
      type: EntryType.therapy,
      date: DateTime(2026, 12, 1),
      endDate: DateTime(2026, 12, 5),
      reminders: [
        const TherapyReminder(everyDays: 2, hour: 8, minute: 15),
        const TherapyReminder(everyDays: 2, hour: 20),
      ],
    );
    expect(therapyOccurrences(e, DateTime(2026, 12, 3, 10)), [
      DateTime(2026, 12, 3, 20),
      DateTime(2026, 12, 5, 8, 15),
      DateTime(2026, 12, 5, 20),
    ]);
    expect(therapyOccurrences(e, DateTime(2026, 12, 6)), isEmpty);
    e.reminders.clear();
    expect(therapyOccurrences(e, DateTime(2026, 12, 1)), isEmpty);
    e.reminders = [const TherapyReminder(everyDays: 3, hour: 14, minute: 20)];
    final copy = Entry.fromJson(e.toJson());
    expect(copy.reminders.single.everyDays, 3);
    expect(copy.reminders.single.minute, 20);
  });

  test('promemoria senza fine: anche intervalli oltre 30 giorni', () {
    final entry = Entry(
      id: 't',
      type: EntryType.therapy,
      date: DateTime(2026, 1, 1),
      reminders: [const TherapyReminder(everyDays: 40, hour: 11)],
    );
    expect(therapyOccurrences(entry, DateTime(2026, 1, 2), limit: 2), [
      DateTime(2026, 2, 10, 11),
      DateTime(2026, 3, 22, 11),
    ]);
  });

  test('privacy: alias locali, numeri personali mascherati, nomi e note non inviati', () {
    final dog = sample();
    final p = AiPrivacy([dog], ['Giulia Bianchi', '328.999.9999']);
    final safe = p.encode(
      'Aggiungi terapia FarmacoAmoxicillina a Fuffi Unico oggi 2 mg. Luigi Esempio, Giulia Bianchi, 328 999 9999, +39 06 12345678',
    );
    final history = p.history();
    for (final secret in [
      'Fuffi',
      'Luigi',
      'Esempio',
      'Giulia',
      'Bianchi',
      'Mario',
      'Rossi',
      '333',
      '12345678',
      '328',
      '9999999',
      'Verdi',
      'prova',
      'example',
      'FarmacoAmoxicillina',
      'secret-entry',
      'secret-id',
      '987654321012345',
    ]) {
      expect('$safe\n$history', isNot(contains(secret)), reason: secret);
    }
    expect(safe, contains('ANIMALE_1'));
    expect(safe, contains('2 mg'));
    expect(p.decode(safe), contains('FarmacoAmoxicillina'));
    expect(history, contains('VOCE_1'));
  });

  test('payload HTTP reale di entrambi i formati: solo alias, risposta ricostruita in locale', () async {
    final dog = sample();
    for (final provider in [AiProvider.gemini, AiProvider.groq]) {
      var called = false;
      final reply = await http.runWithClient(
        () => GeminiService.ask(
          provider,
          'fake-key',
          'Registra terapia FarmacoAmoxicillina a Fuffi Unico oggi, Mario Rossi 3331234567',
          [dog],
          () => 'new-id',
          customModels: ['test'],
          history: 'SENSIBILE NON INVIARE',
        ),
        () => MockClient((req) async {
          called = true;
          for (final secret in [
            'FarmacoAmoxicillina',
            'Fuffi Unico',
            'Mario Rossi',
            '3331234567',
            'Luigi',
            'SENSIBILE NON INVIARE',
            'secret-entry',
          ]) {
            expect(req.body, isNot(contains(secret)), reason: secret);
          }
          final parsed = jsonDecode(req.body);
          final user = provider == AiProvider.gemini
              ? parsed['contents'][0]['parts'][0]['text'] as String
              : parsed['messages'][1]['content'] as String;
          final alias = RegExp(r'TESTO_\d+').firstMatch(user)![0]!;
          final args = {
            'dogs': ['ANIMALE_1'],
            'type': 'therapy',
            'title': alias,
            'date': '2026-12-09',
          };
          final body = provider == AiProvider.gemini
              ? {
                  'candidates': [
                    {
                      'content': {
                        'parts': [
                          {
                            'functionCall': {'name': 'add_entry', 'args': args},
                          },
                        ],
                      },
                    },
                  ],
                }
              : {
                  'choices': [
                    {
                      'message': {
                        'tool_calls': [
                          {
                            'function': {
                              'name': 'add_entry',
                              'arguments': jsonEncode(args),
                            },
                          },
                        ],
                      },
                    },
                  ],
                };
          return http.Response(jsonEncode(body), 200);
        }),
      );
      expect(called, true);
      expect(reply.actions.single.dogs.single, same(dog));
      expect(reply.actions.single.template.title, 'FarmacoAmoxicillina');
    }
  });

  test('prompt estraneo: aiuto completo senza inviare una richiesta', () async {
    final reply = await http.runWithClient(
      () => GeminiService.ask(
        AiProvider.groq,
        'fake',
        'Qual è la capitale della Francia?',
        [sample()],
        () => 'x',
      ),
      () => MockClient((_) async => throw StateError('non deve inviare')),
    );
    expect(reply.text, contains('sterilizzazioni'));
    expect(reply.text, contains('FIV/FeLV'));
    expect(reply.text, contains('eliminazione'));
    expect(reply.actions, isEmpty);
  });

  test(
    'PDF: analisi escluse e allegati delle visite non creano pagine',
    () async {
      final dog = sample()..entries.clear();
      int pages(List<int> bytes) =>
          RegExp(r'/Type\s*/Page\b').allMatches(latin1.decode(bytes)).length;
      final baseline = pages(await buildDogPdf(dog));
      expect(baseline, greaterThan(0));
      dog.entries.add(
        Entry(
          id: 'visit',
          type: EntryType.visit,
          date: DateTime(2026, 1, 1),
          title: 'Visita',
          path: '/nonexistent-a.pdf',
          extraPaths: ['/nonexistent-b.pdf'],
        ),
      );
      dog.entries.add(
        Entry(
          id: 'analysis',
          type: EntryType.analysis,
          date: DateTime(2026, 1, 1),
          title: 'Analisi privata',
          excludeFromPdf: true,
          path: '/nonexistent-c.pdf',
        ),
      );
      expect(pages(await buildDogPdf(dog)), baseline);
      dog.entries.last.excludeFromPdf = false;
      expect(pages(await buildDogPdf(dog)), baseline + 1);
    },
  );

  testWidgets('home: contatti in un solo pannello e azioni telefoniche', (
    t,
  ) async {
    final dog = sample();
    final store = AppStore()
      ..wizardCompleted = true
      ..dogs = [dog];
    await t.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      ChangeNotifierProvider.value(
        value: store,
        child: MaterialApp(
          theme: buildTheme(false),
          home: const DogListScreen(),
        ),
      ),
    );
    await t.pumpAndSettle();
    final contact = find.text('Dati proprietario e veterinario');
    await t.ensureVisible(contact);
    await t.tap(contact);
    await t.pumpAndSettle();
    expect(find.text('Dati proprietario'), findsOneWidget);
    expect(find.text('Dati veterinario'), findsOneWidget);
    expect(find.text('Telefono (mobile)'), findsOneWidget);
    expect(find.byType(TextField), findsNWidgets(6));
    expect(find.text('Indirizzo veterinario'), findsOneWidget);
    expect(
      find.text('Il numero mobile è quello usato per WhatsApp.'),
      findsNothing,
    );
    await t.pumpWidget(
      ChangeNotifierProvider.value(
        value: store,
        child: MaterialApp(
          key: const ValueKey('detail'),
          theme: buildTheme(false),
          home: DogDetailScreen(dogId: dog.id),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byTooltip('Chiama fisso'), findsOneWidget);
    expect(find.byTooltip('Chiama cellulare'), findsOneWidget);
    expect(find.byTooltip('WhatsApp'), findsOneWidget);
  });

  testWidgets(
    'disclaimer prima apertura, link permanente e guida configurazione',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      final store = AppStore()..dogs = [sample()];
      Widget app() => ChangeNotifierProvider.value(
        value: store,
        child: MaterialApp(
          theme: buildTheme(false),
          home: const Scaffold(body: AssistantScreen()),
        ),
      );
      await t.pumpWidget(app());
      await t.pumpAndSettle();
      expect(find.text('Disclaimer — Assistente AI'), findsOneWidget);
      await t.tap(find.text('Ho capito'));
      await t.pumpAndSettle();
      expect(find.text('Disclaimer'), findsOneWidget);
      await t.tap(find.text('Disclaimer'));
      await t.pumpAndSettle();
      expect(find.text('Disclaimer — Assistente AI'), findsOneWidget);
      await t.tap(find.text('Ho capito'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Chiave API'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Aiuto provider e chiavi API'));
      await t.pumpAndSettle();
      expect(
        find.text('Guida ai provider AI e alle chiavi API'),
        findsOneWidget,
      );
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
      await t.pumpWidget(app());
      await t.pumpAndSettle();
      expect(find.text('Disclaimer — Assistente AI'), findsNothing);
      expect(find.text('Disclaimer'), findsOneWidget);
    },
  );

  testWidgets('moduli analisi e terapia nuovi controlli', (t) async {
    final dog = sample();
    final store = AppStore()..dogs = [dog];
    for (final type in [
      EntryType.analysis,
      EntryType.therapy,
      EntryType.visit,
    ]) {
      await t.pumpWidget(
        ChangeNotifierProvider.value(
          value: store,
          child: MaterialApp(
            theme: buildTheme(false),
            home: Scaffold(
              body: EntrySheet(key: ValueKey(type), dog: dog, type: type),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      final attachments = find.text('Aggiungi allegati');
      await t.ensureVisible(attachments);
      expect(attachments, findsOneWidget);
      if (type == EntryType.analysis) {
        final flag = find.widgetWithText(
          CheckboxListTile,
          'Escludi questa analisi dal PDF',
        );
        await t.ensureVisible(flag);
        expect(t.widget<CheckboxListTile>(flag).value, false);
        await t.tap(flag);
        await t.pumpAndSettle();
        expect(t.widget<CheckboxListTile>(flag).value, true);
      }
      if (type == EntryType.therapy) {
        final add = find.text('Aggiungi promemoria');
        await t.ensureVisible(add);
        await t.tap(add);
        await t.pumpAndSettle();
        expect(find.text('Promemoria terapia'), findsOneWidget);
        await t.tap(find.widgetWithText(TextButton, 'Salva').last);
        await t.pumpAndSettle();
        expect(find.byTooltip('Elimina promemoria'), findsNWidgets(2));
        final remove = find.byTooltip('Elimina promemoria').last;
        await t.ensureVisible(remove);
        await t.tap(remove);
        await t.pumpAndSettle();
        expect(find.byTooltip('Elimina promemoria'), findsOneWidget);
      }
    }
  });
}

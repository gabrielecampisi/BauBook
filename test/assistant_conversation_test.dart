import 'dart:convert';

import 'package:baubook/gemini_service.dart';
import 'package:baubook/ai_privacy.dart';
import 'package:baubook/l10n.dart';
import 'package:baubook/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  final dog = Dog(
    id: 'private-animal-id',
    name: 'LunaUnica',
    breed: '',
    microchip: '',
    birthDate: DateTime(2020),
    ownerName: 'Mario Rossi',
    vetPhone: '0612345678',
  );
  final saved = Entry(
    id: 'private-entry-id',
    type: EntryType.therapy,
    date: DateTime(2026, 12, 1),
    title: 'FarmacoUnico',
    dosage: '2 mg',
  );

  for (final provider in [AiProvider.gemini, AiProvider.groq]) {
    test('multi-turn, contextual update and privacy: ${provider.name}', () async {
      dog.entries
        ..clear()
        ..add(saved);
      final conversation = [
        AssistantExchange(
          'Registra terapia FarmacoUnico a LunaUnica, Mario Rossi 06 12345678',
          AssistantReply('Quale posologia?', []),
        ),
        AssistantExchange(
          '2 mg',
          AssistantReply('', [
            ProposedAction([dog], saved),
          ]),
        )..applied = 1,
      ];
      final reply = await http.runWithClient(
        () => GeminiService.ask(
          provider,
          'fake-key',
          'No, invece 3 mg',
          [dog],
          () => 'unused',
          customModels: ['test'],
          conversation: conversation,
        ),
        () => MockClient((req) async {
          for (final private in [
            'Mario',
            'Rossi',
            '0612345678',
            '12345678',
            'LunaUnica',
            'FarmacoUnico',
            'private-entry-id',
            'private-animal-id',
          ]) {
            expect(req.body, isNot(contains(private)), reason: private);
          }
          final body = jsonDecode(req.body) as Map;
          final messages = provider == AiProvider.gemini
              ? body['contents'] as List
              : (body['messages'] as List).skip(1).toList();
          expect(messages.map((m) => m['role']), [
            'user',
            provider == AiProvider.gemini ? 'model' : 'assistant',
            'user',
            provider == AiProvider.gemini ? 'model' : 'assistant',
            'user',
          ]);
          expect(req.body, contains('confirmed_saved'));
          expect(req.body, contains('VOCE_1'));
          expect(req.body, contains('3 mg'));
          final args = {'entry_id': 'VOCE_1', 'dosage': '3 mg'};
          return http.Response(
            jsonEncode(
              provider == AiProvider.gemini
                  ? {
                      'candidates': [
                        {
                          'content': {
                            'parts': [
                              {
                                'functionCall': {
                                  'name': 'update_entry',
                                  'args': args,
                                },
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
                                  'name': 'update_entry',
                                  'arguments': jsonEncode(args),
                                },
                              },
                            ],
                          },
                        },
                      ],
                    },
            ),
            200,
          );
        }),
      );
      expect(reply.actions.single.kind, ActionKind.update);
      expect(reply.actions.single.target, same(saved));
      expect(reply.actions.single.patch['dosage'], '3 mg');
    });
  }

  test('short free-form clarification only inside relevant conversation', () {
    final turns = [
      AssistantExchange(
        'Registra terapia per LunaUnica',
        AssistantReply('Quale farmaco?', []),
      ),
    ];
    expect(
      GeminiService.acceptsMessage('FarmacoUnico', [dog], conversation: turns),
      isTrue,
    );
    expect(GeminiService.acceptsMessage('FarmacoUnico', [dog]), isFalse);
    expect(
      GeminiService.acceptsMessage('Qual è la capitale della Francia?', [
        dog,
      ], conversation: turns),
      isFalse,
    );
  });

  test(
    'cancelled and pending actions stay distinct, history limited',
    () async {
      final turns = [
        for (var i = 0; i < 12; i++)
          AssistantExchange(
            'Registra terapia per LunaUnica oggi',
            AssistantReply('Proposta', [
              ProposedAction([dog], saved),
            ]),
          )..resolved = i.isEven,
      ];
      await http.runWithClient(
        () => GeminiService.ask(
          AiProvider.groq,
          'fake',
          'E invece domani?',
          [dog],
          () => 'new',
          customModels: ['test'],
          conversation: turns,
        ),
        () => MockClient((req) async {
          final body = jsonDecode(req.body);
          expect(
            (body['messages'] as List).length,
            2 + 2 * GeminiService.maxConversationTurns,
          );
          expect(req.body, contains('cancelled'));
          expect(req.body, contains('proposed_not_saved'));
          return http.Response(
            jsonEncode({
              'choices': [
                {
                  'message': {'content': 'Quale data?'},
                },
              ],
            }),
            200,
          );
        }),
      );
    },
  );

  group('local conversational commands', () {
    late Dog remi;
    late Dog camilla;
    late Entry original;
    late Entry other;
    late List<AssistantExchange> turns;
    setUp(() {
      remi = Dog(
        id: 'r',
        name: 'Remì',
        breed: '',
        microchip: '',
        birthDate: DateTime(2020),
      );
      camilla = Dog(
        id: 'c',
        name: 'Camilla',
        breed: '',
        microchip: '',
        birthDate: DateTime(2020),
      );
      original = Entry(
        id: 'r-treatment',
        type: EntryType.parasite,
        date: DateTime(2026, 12, 12),
        nextDate: DateTime(2027, 1, 12),
        kind: 'Spot-On',
      );
      other = Entry(
        id: 'c-treatment',
        type: EntryType.parasite,
        date: DateTime(2026, 12, 12),
        nextDate: DateTime(2027, 1, 12),
        kind: 'Spot-On',
      );
      remi.entries.add(original);
      camilla.entries.add(other);
      turns = [
        AssistantExchange(
            'Registra antiparassitario a Remì',
            AssistantReply('', [
              ProposedAction([remi], original),
            ]),
          )
          ..applied = 1
          ..resolved = true,
        AssistantExchange(
            'anche a Camilla',
            AssistantReply('', [
              ProposedAction([camilla], other),
            ]),
          )
          ..applied = 1
          ..resolved = true,
      ];
    });

    test('exact screenshot: cancel Camilla, not Remì, no provider', () async {
      final reply = await http.runWithClient(
        () => GeminiService.ask(
          AiProvider.groq,
          'fake',
          'no, cancella quello a camilla',
          [remi, camilla],
          () => 'new',
          conversation: turns,
        ),
        () => MockClient(
          (_) async => throw StateError('No provider call expected'),
        ),
      );
      expect(reply.actions.single.kind, ActionKind.delete);
      expect(reply.actions.single.dogs.single, same(camilla));
      expect(reply.actions.single.target, same(other));
      expect(remi.entries, [original]);
      expect(camilla.entries, [other]); // Confirmation still required.
    });

    test('named reference may point to previous animal', () {
      final reply = GeminiService.resolveContextualAction(
        'Elimina quello di Remì',
        [remi, camilla],
        turns,
        () => 'new',
      )!;
      expect(reply.actions.single.target, same(original));
    });

    test('ambiguous multi-animal action must ask; named reference resolves exact ID', () {
      final multi = Entry(
        id: 'multi',
        type: EntryType.vaccine,
        date: DateTime(2026, 12, 12),
      );
      final r = Entry(id: 'multi:r', type: multi.type, date: multi.date);
      final c = Entry(id: 'multi:c', type: multi.type, date: multi.date);
      remi.entries.add(r);
      camilla.entries.add(c);
      final all = [
        AssistantExchange(
            'Vaccino a tutti',
            AssistantReply('', [
              ProposedAction([remi, camilla], multi),
            ]),
          )
          ..applied = 1
          ..resolved = true,
      ];
      expect(
        GeminiService.resolveContextualAction(
          'Cancella quello',
          [remi, camilla],
          all,
          () => 'new',
        )!.actions,
        isEmpty,
      );
      final named = GeminiService.resolveContextualAction(
        'Cancella quello a Camilla',
        [remi, camilla],
        all,
        () => 'new',
      )!;
      expect(named.actions.single.target, same(c));
    });

    test('pending or already deleted reference never removes older record', () {
      final pending = Entry(
        id: 'pending',
        type: EntryType.parasite,
        date: DateTime(2026, 12, 13),
      );
      turns.add(
        AssistantExchange(
          'Nuova proposta',
          AssistantReply('', [
            ProposedAction([camilla], pending),
          ]),
        ),
      );
      expect(
        GeminiService.resolveContextualAction(
          'Cancella quello a Camilla',
          [remi, camilla],
          turns,
          () => 'new',
        )!.text,
        l10n.assistantProposalCancelled,
      );
      turns.removeLast();
      camilla.entries.remove(other);
      turns.add(
        AssistantExchange(
            'Cancella quello a Camilla',
            AssistantReply('', [
              ProposedAction(
                [camilla],
                other,
                kind: ActionKind.delete,
                target: other,
              ),
            ]),
          )
          ..applied = 1
          ..resolved = true,
      );
      final reply = GeminiService.resolveContextualAction(
        'Cancella quello a Camilla',
        [remi, camilla],
        turns,
        () => 'new',
      )!;
      expect(reply.actions, isEmpty);
      expect(reply.text, l10n.assistantAlreadyDeleted);
    });

    test('replicate requested treatment locally without creating duplicate or copying history', () {
      turns.removeLast();
      camilla.entries.clear();
      final reply = GeminiService.resolveContextualAction(
        'anche a Camilla',
        [remi, camilla],
        turns,
        () => 'copy',
      )!;
      expect(reply.actions.single.kind, ActionKind.add);
      expect(reply.actions.single.dogs.single, same(camilla));
      expect(reply.actions.single.template.id, 'copy');
      expect(reply.actions.single.template.date, original.date);
      expect(reply.actions.single.template.nextDate, original.nextDate);
      expect(reply.actions.single.template.kind, original.kind);
      expect(camilla.entries, isEmpty);
      camilla.entries.add(other);
      expect(
        GeminiService.resolveContextualAction(
          'anche a Camilla',
          [remi, camilla],
          turns,
          () => 'copy',
        )!.actions,
        isEmpty,
      );
    });

    test(
      'deletion commands survive anonymization, personal information does not',
      () {
        camilla.ownerName = 'Mario Rossi';
        camilla.vetPhone = '0612345678';
        final encoded = AiPrivacy([
          camilla,
        ], []).encode('no, cancella quello a Camilla Mario Rossi 06 12345678');
        expect(encoded, contains('cancella'));
        expect(encoded, contains('ANIMALE_1'));
        expect(encoded, isNot(contains('Mario')));
        expect(encoded, isNot(contains('12345678')));
      },
    );

    test('wrong provider add tool is rejected for explicit deletion', () async {
      final reply = await http.runWithClient(
        () => GeminiService.ask(
          AiProvider.groq,
          'fake',
          'Cancella antiparassitario a Camilla del 12/12/2026',
          [remi, camilla],
          () => 'new',
          customModels: ['test'],
          conversation: turns,
        ),
        () => MockClient((req) async {
          expect(req.body, contains('ELIMINAZIONE'));
          return http.Response(
            jsonEncode({
              'choices': [
                {
                  'message': {
                    'tool_calls': [
                      {
                        'function': {
                          'name': 'add_entry',
                          'arguments': jsonEncode({
                            'dogs': ['ANIMALE_2'],
                            'type': 'parasite',
                            'date': '2026-12-12',
                          }),
                        },
                      },
                    ],
                  },
                },
              ],
            }),
            200,
          );
        }),
      );
      expect(reply.actions, isEmpty);
      expect(reply.text, l10n.assistantDeleteClarify);
    });

    test('negative command is not sent or executed', () {
      final reply = GeminiService.resolveContextualAction(
        'Non cancellare quello a Camilla',
        [remi, camilla],
        turns,
        () => 'new',
      )!;
      expect(reply.actions, isEmpty);
      expect(reply.text, l10n.assistantNoChange);
    });

    test('explicit correction cannot be converted into a new entry', () async {
      final reply = await http.runWithClient(
        () => GeminiService.ask(
          AiProvider.groq,
          'fake',
          'No, invece il 13 dicembre',
          [remi, camilla],
          () => 'new',
          customModels: ['test'],
          conversation: turns,
        ),
        () => MockClient((req) async {
          expect(req.body, contains('MODIFICA DI UNA VOCE ESISTENTE'));
          return http.Response(
            jsonEncode({
              'choices': [
                {
                  'message': {
                    'tool_calls': [
                      {
                        'function': {
                          'name': 'add_entry',
                          'arguments': jsonEncode({
                            'dogs': ['ANIMALE_2'],
                            'type': 'parasite',
                            'date': '2026-12-13',
                          }),
                        },
                      },
                    ],
                  },
                },
              ],
            }),
            200,
          );
        }),
      );
      expect(reply.actions, isEmpty);
      expect(reply.text, l10n.assistantUpdateClarify);
      expect(reply.clarificationKind, ActionKind.update);
    });

    test('local cancellation identifies the exact unsaved proposal', () {
      final proposal = AssistantExchange(
        'Registra peso a Camilla',
        AssistantReply('', [
          ProposedAction(
            [camilla],
            Entry(
              id: 'pending-weight',
              type: EntryType.weight,
              date: DateTime(2026, 12, 12),
              value: 15,
            ),
          ),
        ]),
      );
      turns.add(proposal);
      final reply = GeminiService.resolveContextualAction(
        'No, annulla quello a Camilla',
        [remi, camilla],
        turns,
        () => 'new',
      )!;
      expect(reply.cancelledProposal, same(proposal));
      expect(reply.actions, isEmpty);
      expect(camilla.entries, [other]);
    });

    test('read-only consultation cannot mutate a record', () async {
      final reply = await http.runWithClient(
        () => GeminiService.ask(
          AiProvider.groq,
          'fake',
          'Quando è stato fatto l’antiparassitario a Camilla?',
          [remi, camilla],
          () => 'new',
          customModels: ['test'],
          conversation: turns,
        ),
        () => MockClient(
          (_) async => http.Response(
            jsonEncode({
              'choices': [
                {
                  'message': {
                    'tool_calls': [
                      {
                        'function': {
                          'name': 'delete_entry',
                          'arguments': jsonEncode({'entry_id': 'VOCE_2'}),
                        },
                      },
                    ],
                  },
                },
              ],
            }),
            200,
          ),
        ),
      );
      expect(reply.actions, isEmpty);
      expect(camilla.entries, [other]);
    });

    test(
      'editing a pending add cannot delete a previously saved record',
      () async {
        turns.add(
          AssistantExchange(
            'Registra peso a Camilla',
            AssistantReply('', [
              ProposedAction(
                [camilla],
                Entry(
                  id: 'pending-weight',
                  type: EntryType.weight,
                  date: DateTime(2026, 12, 12),
                  value: 15,
                ),
              ),
            ]),
          ),
        );
        final reply = await http.runWithClient(
          () => GeminiService.ask(
            AiProvider.groq,
            'fake',
            'No, invece 16 kg',
            [remi, camilla],
            () => 'new',
            customModels: ['test'],
            conversation: turns,
          ),
          () => MockClient(
            (_) async => http.Response(
              jsonEncode({
                'choices': [
                  {
                    'message': {
                      'tool_calls': [
                        {
                          'function': {
                            'name': 'delete_entry',
                            'arguments': jsonEncode({'entry_id': 'VOCE_2'}),
                          },
                        },
                      ],
                    },
                  },
                ],
              }),
              200,
            ),
          ),
        );
        expect(reply.actions, isEmpty);
        expect(camilla.entries, [other]);
      },
    );
  });
}

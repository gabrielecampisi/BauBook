import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart';
import 'utils.dart';

enum ActionKind { add, update, delete }

class ProposedAction {
  final ActionKind kind;
  final List<Dog> dogs;

  /// Voce nuova (add) oppure voce da modificare/eliminare.
  final Entry template;
  final Entry? target;
  final Map<String, dynamic> patch;

  ProposedAction(
    this.dogs,
    this.template, {
    this.kind = ActionKind.add,
    this.target,
    this.patch = const {},
  });

  String get summary {
    final names = dogs.map((d) => d.name).join(', ');
    if (kind == ActionKind.delete) {
      final t = target!;
      return '$names — Elimina ${t.type.singular}'
          '${t.title.isEmpty ? '' : ' ${t.title}'} del ${fmtDate(t.date)}';
    }
    if (kind == ActionKind.update) {
      final t = target!;
      final changes = <String>[
        if (patch['date'] != null) 'data ${fmtDate(patch['date'] as DateTime)}',
        if (patch['nextDate'] != null)
          'prossima ${fmtDate(patch['nextDate'] as DateTime)}',
        if (patch['endDate'] != null)
          'fine ${fmtDate(patch['endDate'] as DateTime)}',
        if (patch['title'] != null) 'titolo "${patch['title']}"',
        if (patch['dosage'] != null) 'posologia "${patch['dosage']}"',
        if (patch['notes'] != null) 'note aggiornate',
        if (patch['value'] != null) 'valore ${patch['value']}',
      ];
      return '$names — Modifica ${t.type.singular}'
          '${t.title.isEmpty ? '' : ' ${t.title}'}: ${changes.join(', ')}';
    }
    final t = template;
    final parts = <String>[
      t.type.singular,
      if (t.type == EntryType.weight)
        '${t.value} kg'
      else if (t.title.isNotEmpty)
        t.title,
      fmtDate(t.date),
      if (t.endDate != null) 'fino al ${fmtDate(t.endDate!)}',
      if (t.kind.isNotEmpty) t.kind,
      if (t.dosage.isNotEmpty) 'posologia: ${t.dosage}',
      if (t.nextDate != null) 'prossima: ${fmtDate(t.nextDate!)}',
    ];
    return '$names — ${parts.join(' · ')}';
  }
}

class AssistantReply {
  final String text;
  final List<ProposedAction> actions;
  AssistantReply(this.text, this.actions);
}

enum AiProvider {
  gemini('Gemini', 'aistudio.google.com/apikey'),
  groq('Groq', 'console.groq.com/keys'),
  openrouter('OpenRouter', 'openrouter.ai/settings/keys'),
  zai('Z.ai (GLM)', 'z.ai/manage-apikey/apikey-list'),
  nvidia('NVIDIA NIM', 'build.nvidia.com/settings/api-keys'),
  tokenharbor('TokenHarbor', 'tokenharbor.ai/dashboard'),
  custom('Altro provider OpenAI', '');

  final String label;
  final String keyUrl;
  const AiProvider(this.label, this.keyUrl);
}

class GeminiService {
  static const model = 'gemini-3.8-flash';
  static const geminiModels = <String>[
    model,
    'gemini-3.5-flash',
    'gemini-2.5-flash',
    'gemini-2.0-flash',
  ];

  static dynamic _lower(dynamic v) {
    if (v is Map) {
      return {
        for (final e in v.entries)
          e.key: e.key == 'type' && e.value is String
              ? (e.value as String).toLowerCase()
              : _lower(e.value),
      };
    }
    if (v is List) return v.map(_lower).toList();
    return v;
  }

  static List<Map<String, dynamic>> get _openAiTools => [
    for (final d in (_tool['functionDeclarations'] as List))
      {
        'type': 'function',
        'function': Map<String, dynamic>.from(_lower(d as Map)),
      },
  ];

  static Map<String, dynamic> get _tool => {
    'functionDeclarations': [
      {
        'name': 'add_entry',
        'description': 'Aggiunge un record al libretto di uno o più animali (cani e gatti): vaccinazione, antiparassitario, sverminazione, peso, analisi, terapia, visita, intervento o test FIV/FeLV.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {
            'dogs': {
              'type': 'ARRAY',
              'items': {'type': 'STRING'},
              'description': 'Nomi degli animali. Usa ["*"] per applicare a tutti gli animali.',
            },
            'type': {
              'type': 'STRING',
              'enum': [
                'vaccine',
                'parasite',
                'deworming',
                'weight',
                'analysis',
                'therapy',
                'visit',
                'surgery',
                'fivfelv',
              ],
            },
            'date': {
              'type': 'STRING',
              'description':
                  'Data in formato YYYY-MM-DD (data di inizio per le terapie).',
            },
            'title': {
              'type': 'STRING',
              'description': 'Nome del vaccino, prodotto, farmaco, analisi o motivo della visita. Per type=deworming indica il tipo di sverminazione (es. Vermifugo).',
            },
            'weight_kg': {'type': 'NUMBER'},
            'next_date': {
              'type': 'STRING',
              'description': 'Prossima scadenza YYYY-MM-DD (opzionale).',
            },
            'end_date': {
              'type': 'STRING',
              'description': 'Data di fine terapia YYYY-MM-DD.',
            },
            'dosage': {
              'type': 'STRING',
              'description': 'Posologia della terapia.',
            },
            'parasite_kind': {
              'type': 'STRING',
              'enum': [
                'Spot-On',
                'Collare',
                'Pasticca',
                'Spray',
                'Shampoo',
                'Iniezione',
                'Altro',
              ],
              'description':
                  'Tipo di antiparassitario (solo per type=parasite).',
            },
            'notes': {'type': 'STRING'},
          },
          'required': ['dogs', 'type', 'date'],
        },
      },
      {
        'name': 'update_entry',
        'description':
            'Modifica una voce già registrata (cambia data, richiamo, posologia, note). '
            'Usa entry_id preso dallo storico.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {
            'entry_id': {
              'type': 'STRING',
              'description':
                  'Id della voce, indicato tra parentesi quadre nello storico.',
            },
            'date': {'type': 'STRING', 'description': 'Nuova data YYYY-MM-DD.'},
            'next_date': {
              'type': 'STRING',
              'description': 'Nuovo richiamo YYYY-MM-DD.',
            },
            'end_date': {
              'type': 'STRING',
              'description': 'Nuova fine terapia YYYY-MM-DD.',
            },
            'title': {'type': 'STRING'},
            'dosage': {'type': 'STRING'},
            'notes': {'type': 'STRING'},
            'weight_kg': {'type': 'NUMBER'},
          },
          'required': ['entry_id'],
        },
      },
      {
        'name': 'delete_entry',
        'description': 'Elimina una voce dal libretto, per esempio un doppione. Usa entry_id dallo storico.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {
            'entry_id': {'type': 'STRING'},
          },
          'required': ['entry_id'],
        },
      },
    ],
  };

  /// Cerca una voce per id (accetta anche la coda dell'id mostrata allo storico).
  static ({Dog dog, Entry entry})? _findEntry(List<Dog> dogs, String id) {
    final needle = id.trim();
    if (needle.isEmpty) return null;
    for (final d in dogs) {
      for (final e in d.entries) {
        if (e.id == needle || e.id.endsWith(needle)) return (dog: d, entry: e);
      }
    }
    return null;
  }

  static DateTime? _d(dynamic v) => v is String ? DateTime.tryParse(v) : null;

  /// Tipo di voce: accetta il nome dell'enum e qualche sinonimo (i modelli a volte
  /// restituiscono "sverminazione" invece del valore esatto "deworming").
  static EntryType? _parseType(dynamic v) {
    final s = (v ?? '').toString().toLowerCase().trim();
    return switch (s) {
      'sverminazione' ||
      'sverminare' ||
      'vermifugo' ||
      'deworm' => EntryType.deworming,
      'antiparassitario' => EntryType.parasite,
      'vaccino' || 'vaccinazione' => EntryType.vaccine,
      'peso' => EntryType.weight,
      'analisi' => EntryType.analysis,
      'terapia' => EntryType.therapy,
      'visita' => EntryType.visit,
      'intervento' => EntryType.surgery,
      'fivfelv' ||
      'fiv' ||
      'felv' ||
      'test fiv' ||
      'test felv' => EntryType.fivfelv,
      _ => EntryType.values.where((t) => t.name == s).firstOrNull,
    };
  }

  /// Endpoint OpenAI-compatibili dei provider (tranne Gemini).
  static const baseUrls = <AiProvider, String>{
    AiProvider.groq: 'https://api.groq.com/openai/v1/chat/completions',
    AiProvider.openrouter: 'https://openrouter.ai/api/v1/chat/completions',
    AiProvider.zai: 'https://api.z.ai/api/paas/v4/chat/completions',
    AiProvider.nvidia: 'https://integrate.api.nvidia.com/v1/chat/completions',
    AiProvider.tokenharbor: 'https://tokenharbor.ai/v1/chat/completions',
  };

  /// Modelli gratuiti per provider, in ordine di preferenza.
  /// Se uno esaurisce i token (HTTP 429) si passa al successivo.
  static const freeModels = <AiProvider, List<String>>{
    AiProvider.gemini: geminiModels,
    AiProvider.groq: [
      'openai/gpt-oss-120b',
      'openai/gpt-oss-20b',
      'qwen/qwen3.8-27b',
      'openai/gpt-oss-safeguard-20b',
    ],
    AiProvider.openrouter: [
      'openrouter/free',
      'nvidia/nemotron-3-ultra-550b-a55b:free',
      'baidu/ernie-5.5-flash-preview:free',
      'nvidia/nemotron-3.5-lightning:free',
    ],
    AiProvider.zai: ['glm-4.7-flash', 'glm-4.5-flash', 'glm-4.6v-flash'],
    AiProvider.nvidia: [
      "minimaxai/minimax-m3.1-flash",
      "deepseek/deepseek-v4.1-flash",
      'z-ai/glm-5.3-flash',
      'openai/gpt-oss-120b',
      'nvidia/nemotron-3.5-lightning-30b-a3b',
      'meta/llama-3.3-70b-instruct',
    ],
    AiProvider.tokenharbor: [
      'deepseek-v4.1-flash:free',
      'mimo-v2.6-flash:free',
    ],
  };

  static Future<http.Response> _post(
    Uri uri,
    Map<String, String> headers,
    String body, {
    bool retryOnRateLimit = true,
  }) async {
    late http.Response res;
    for (var attempt = 0; attempt < 4; attempt++) {
      res = await http
          .post(uri, headers: headers, body: body)
          .timeout(const Duration(seconds: 40));
      final retry =
          res.statusCode == 503 || (retryOnRateLimit && res.statusCode == 429);
      if (!retry) break;
      await Future.delayed(Duration(seconds: 2 << attempt));
    }
    return res;
  }

  /// Normalizza l'URL inserito: accetta sia la base (`.../v1`) sia l'endpoint
  /// completo delle chat completion.
  static String _endpoint(String base) {
    var u = base.trim();
    while (u.endsWith('/')) {
      u = u.substring(0, u.length - 1);
    }
    if (u.endsWith('/chat/completions')) return u;
    return '$u/chat/completions';
  }

  static String _errorDetail(http.Response res) {
    try {
      final e = jsonDecode(utf8.decode(res.bodyBytes))['error'];
      final msg = e is Map ? e['message'] : e;
      return '${res.statusCode} ${msg ?? ''}'.trim();
    } catch (_) {
      return '${res.statusCode}';
    }
  }

  static String _fmtDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  /// Riepilogo compatto di tutti i cani con le voci più recenti, da passare
  /// al modello nel system prompt: così l'assistente può rispondere alle
  /// domande sullo storico, non solo aggiungere voci.
  static String historyDigest(List<Dog> dogs) {
    final b = StringBuffer();
    for (final d in dogs) {
      final bits = <String>[
        if (d.breed.isNotEmpty) d.breed,
        'nato il ${_fmtDate(d.birthDate)}',
      ];
      if (d.sex.isNotEmpty) bits.add(d.sex);
      b.write('\n## ${d.name} (${bits.join(', ')})\n');
      if (d.allergies.isNotEmpty) b.write('- allergie: ${d.allergies}\n');
      if (d.conditions.isNotEmpty) b.write('- patologie: ${d.conditions}\n');
      final entries = List<Entry>.from(d.entries)
        ..sort((a, b2) => b2.date.compareTo(a.date));
      if (entries.isEmpty) {
        b.write('- nessuna voce registrata\n');
        continue;
      }
      for (final e in entries.take(40)) {
        final shortId = e.id.length > 8
            ? e.id.substring(e.id.length - 8)
            : e.id;
        final parts = <String>[
          '[$shortId] ${_fmtDate(e.date)} — ${e.type.singular}',
        ];
        if (e.title.isNotEmpty) parts.add(e.title);
        if (e.value != null) {
          parts.add(
            e.type == EntryType.weight ? '${e.value} kg' : '${e.value}',
          );
        }
        if (e.dosage.isNotEmpty) parts.add(e.dosage);
        if (e.endDate != null) parts.add('fino al ${_fmtDate(e.endDate!)}');
        if (e.nextDate != null) parts.add('richiamo ${_fmtDate(e.nextDate!)}');
        if (e.notes.isNotEmpty) {
          parts.add(
            e.notes.length > 90 ? '${e.notes.substring(0, 90)}…' : e.notes,
          );
        }
        b.write('- ${parts.join(' · ')}\n');
      }
    }
    return b.toString().trim();
  }

  static Future<AssistantReply> ask(
    AiProvider provider,
    String apiKey,
    String message,
    List<Dog> dogs,
    String Function() newId, {
    List<String>? customModels,
    String customBaseUrl = '',
    String history = '',
  }) async {
    final now = DateTime.now();
    final today =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final system =
        'Sei l\'assistente di un libretto sanitario per cani e gatti. Oggi è $today. '
        'Animali disponibili: ${dogs.map((d) => d.name).join(', ')}. '
        'Quando l\'utente chiede di registrare qualcosa, chiama add_entry. '
        'Sverminazione (sverminare, vermifugo, sverminazione) va registrata con type="deworming": '
        'NON usare type="parasite", che è riservato ad antiparassitari esterni (spot-on, collari, spray). '
        'Risolvi date relative (oggi, ieri, domani) rispetto a oggi. '
        'Se mancano informazioni essenziali (quale animale, quale dato) chiedile con una breve domanda. '
        'Puoi anche CONSULTARE lo storico riportato in fondo e rispondere a domande su date, vaccinazioni, '
        'richiami, pesi, terapie e interventi (es. "quando è stata l\'ultima vaccinazione di Remì"). '
        'Per correggere o eliminare una voce esistente usa update_entry o delete_entry con l\'id '
        'indicato tra parentesi quadre nello storico; non aggiungere una voce nuova per correggerne una. '
        'Usa solo i dati dello storico, non inventare; se un dato non c\'è, dillo chiaramente. '
        'Rispondi sempre in italiano, in modo breve.';
    final fullSystem = history.trim().isEmpty
        ? system
        : '$system\n\nSTORICO DEL LIBRETTO (dal più recente):\n$history';

    final texts = <String>[];
    final calls = <({String name, Map<String, dynamic> args})>[];

    if (provider != AiProvider.gemini) {
      final models = (customModels != null && customModels.isNotEmpty)
          ? customModels
          : freeModels[provider] ?? const <String>[];
      if (models.isEmpty) {
        throw Exception(
          'Nessun modello impostato per ${provider.label}: '
          'aggiungilo da "Modelli AI" (icona memoria nella home).',
        );
      }
      final rawBase = provider == AiProvider.custom
          ? customBaseUrl
          : (baseUrls[provider] ?? '');
      if (rawBase.trim().isEmpty) {
        throw Exception(
          'Imposta l\'URL del provider OpenAI compatibile nel dialog del provider AI.',
        );
      }
      final uri = Uri.parse(_endpoint(rawBase));
      final headers = {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $apiKey',
        if (provider == AiProvider.openrouter) ...{
          'HTTP-Referer': 'https://baubook.app',
          'X-Title': 'BauBook',
        },
      };
      String bodyFor(String model) => jsonEncode({
        'model': model,
        'messages': [
          {'role': 'system', 'content': fullSystem},
          {'role': 'user', 'content': message},
        ],
        'tools': _openAiTools,
        'tool_choice': 'auto',
      });

      // Prova i modelli gratuiti in ordine: al primo che risponde ci si ferma.
      // Se uno ha i token esauriti (429) si passa al successivo.
      http.Response? ok;
      var quotaExhausted = true;
      var lastError = '';
      for (final model in models) {
        final res = await _post(
          uri,
          headers,
          bodyFor(model),
          retryOnRateLimit: false,
        );
        if (res.statusCode == 200) {
          ok = res;
          break;
        }
        lastError = '$model: ${_errorDetail(res)}';
        if (res.statusCode != 429) quotaExhausted = false;
        // Chiave non valida o permessi: inutile provare gli altri modelli.
        if (res.statusCode == 401 || res.statusCode == 403) break;
      }
      if (ok == null) {
        throw Exception(
          quotaExhausted
              ? 'Token gratuiti ${provider.label} terminati su tutti i modelli '
                    '(${models.join(', ')}). Riprova quando il limite si azzera o cambia provider nelle impostazioni.'
              : 'Errore ${provider.label} — $lastError',
        );
      }
      final res = ok;
      final msg =
          jsonDecode(utf8.decode(res.bodyBytes))['choices']?[0]?['message'] ??
          {};
      if (msg['content'] is String) texts.add(msg['content']);
      for (final tc in (msg['tool_calls'] as List? ?? [])) {
        try {
          final args = jsonDecode(tc['function']['arguments'] ?? '{}');
          final name = (tc['function']['name'] ?? '').toString();
          if (name.isNotEmpty) {
            calls.add((name: name, args: Map<String, dynamic>.from(args)));
          }
        } catch (_) {}
      }
    } else {
      final models = (customModels != null && customModels.isNotEmpty)
          ? customModels
          : freeModels[AiProvider.gemini] ?? const <String>[];

      // Stesso fallback degli altri provider: si prova un modello alla volta.
      http.Response? ok;
      var quotaExhausted = true;
      var lastError = '';
      for (final m in models) {
        final res = await _post(
          Uri.parse(
            'https://generativelanguage.googleapis.com/v1beta/models/$m:generateContent',
          ),
          {'Content-Type': 'application/json', 'x-goog-api-key': apiKey},
          jsonEncode({
            'systemInstruction': {
              'parts': [
                {'text': fullSystem},
              ],
            },
            'contents': [
              {
                'role': 'user',
                'parts': [
                  {'text': message},
                ],
              },
            ],
            'tools': [_tool],
          }),
          retryOnRateLimit: false,
        );
        if (res.statusCode == 200) {
          ok = res;
          break;
        }
        lastError = '$m: ${_errorDetail(res)}';
        if (res.statusCode != 429) quotaExhausted = false;
        if (res.statusCode == 401 || res.statusCode == 403) break;
      }
      if (ok == null) {
        throw Exception(
          quotaExhausted
              ? 'Quota gratuita Gemini terminata su tutti i modelli (${models.join(', ')}). '
                    'Riprova quando si azzera o cambia provider nelle impostazioni.'
              : 'Errore Gemini — $lastError',
        );
      }
      final parts =
          (jsonDecode(
                utf8.decode(ok.bodyBytes),
              )['candidates']?[0]?['content']?['parts']
              as List?) ??
          [];
      for (final p in parts) {
        if (p['text'] != null) texts.add(p['text']);
        final fc = p['functionCall'];
        if (fc != null && (fc['name'] ?? '').toString().isNotEmpty) {
          calls.add((
            name: fc['name'].toString(),
            args: Map<String, dynamic>.from(fc['args'] ?? {}),
          ));
        }
      }
    }

    final actions = <ProposedAction>[];
    final misses = <String>[];

    final notFound = <String>[];
    for (final call in calls) {
      final a = call.args;

      // Modifica / eliminazione di una voce esistente, indicata per id.
      if (call.name == 'update_entry' || call.name == 'delete_entry') {
        final hit = _findEntry(dogs, (a['entry_id'] ?? '').toString());
        if (hit == null) {
          notFound.add((a['entry_id'] ?? '?').toString());
          continue;
        }
        if (call.name == 'delete_entry') {
          actions.add(
            ProposedAction(
              [hit.dog],
              hit.entry,
              kind: ActionKind.delete,
              target: hit.entry,
            ),
          );
          continue;
        }
        final patch = <String, dynamic>{
          if (_d(a['date']) != null) 'date': _d(a['date']),
          if (_d(a['next_date']) != null) 'nextDate': _d(a['next_date']),
          if (_d(a['end_date']) != null) 'endDate': _d(a['end_date']),
          if ((a['title'] ?? '').toString().trim().isNotEmpty)
            'title': a['title'].toString().trim(),
          if ((a['dosage'] ?? '').toString().trim().isNotEmpty)
            'dosage': a['dosage'].toString().trim(),
          if ((a['notes'] ?? '').toString().trim().isNotEmpty)
            'notes': a['notes'].toString().trim(),
          if (a['weight_kg'] is num)
            'value': (a['weight_kg'] as num).toDouble(),
        };
        if (patch.isEmpty) continue;
        actions.add(
          ProposedAction(
            [hit.dog],
            hit.entry,
            kind: ActionKind.update,
            target: hit.entry,
            patch: patch,
          ),
        );
        continue;
      }

      final names = ((a['dogs'] as List?) ?? [])
          .map((e) => e.toString().toLowerCase().trim())
          .toList();
      final all =
          names.isEmpty || names.contains('*') || names.contains('tutti');
      final selected = all
          ? List<Dog>.from(dogs)
          : dogs.where((d) => names.contains(d.name.toLowerCase())).toList();
      for (final n in names) {
        if (!all && !dogs.any((d) => d.name.toLowerCase() == n)) misses.add(n);
      }
      final type = _parseType(a['type']);
      final date = _d(a['date']);
      if (selected.isEmpty || type == null || date == null) continue;
      var next = _d(a['next_date']);
      if (type == EntryType.vaccine && next == null) next = addOneYear(date);
      final now = DateTime.now();
      if (type == EntryType.visit &&
          !date.isBefore(DateTime(now.year, now.month, now.day)))
        next = date;
      actions.add(
        ProposedAction(
          selected,
          Entry(
            id: newId(),
            type: type,
            date: date,
            title: (a['title'] ?? '').toString(),
            value: num.tryParse('${a['weight_kg'] ?? ''}')?.toDouble(),
            nextDate: next,
            endDate: _d(a['end_date']),
            dosage: (a['dosage'] ?? '').toString(),
            kind:
                type == EntryType.parasite &&
                    parasiteKinds.contains(a['parasite_kind'])
                ? a['parasite_kind'] as String
                : '',
            notes: (a['notes'] ?? '').toString(),
          ),
        ),
      );
    }

    var text = texts.join('\n').trim();
    if (misses.isNotEmpty) {
      text =
          '${text.isEmpty ? '' : '$text\n'}Non trovo questi animali: ${misses.join(', ')}.';
    }
    if (notFound.isNotEmpty) {
      text =
          '${text.isEmpty ? '' : '$text\n'}Non trovo queste voci: ${notFound.join(', ')}.';
    }
    if (text.isEmpty && actions.isEmpty)
      text = 'Non ho capito la richiesta, puoi riformularla?';
    return AssistantReply(text, actions);
  }
}

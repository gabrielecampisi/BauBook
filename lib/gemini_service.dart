import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'l10n.dart';
import 'models.dart';
import 'ai_privacy.dart';
import 'utils.dart';

enum ActionKind { add, update, delete }

class AssistantException implements Exception {
  final String message;
  const AssistantException(this.message);
  @override
  String toString() => message;
}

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
      return trp('{names} — Elimina {type}{title} del {date}', {
        'names': names,
        'type': t.type.singular,
        'title': t.title.isEmpty ? '' : ' ${t.displayTitle}',
        'date': fmtDate(t.date),
      });
    }
    if (kind == ActionKind.update) {
      final t = target!;
      final changes = <String>[
        if (patch['date'] != null)
          trp('data {v}', {'v': fmtDate(patch['date'] as DateTime)}),
        if (patch['nextDate'] != null)
          trp('prossima {v}', {'v': fmtDate(patch['nextDate'] as DateTime)}),
        if (patch['endDate'] != null)
          trp('fine {v}', {'v': fmtDate(patch['endDate'] as DateTime)}),
        if (patch['title'] != null)
          trp('titolo "{v}"', {'v': '${patch['title']}'}),
        if (patch['dosage'] != null)
          trp('posologia "{v}"', {'v': '${patch['dosage']}'}),
        if (patch['notes'] != null) tr('note aggiornate'),
        if (patch['value'] != null)
          trp('valore {v}', {'v': '${patch['value']}'}),
      ];
      return trp('{names} — Modifica {type}{title}: {changes}', {
        'names': names,
        'type': t.type.singular,
        'title': t.title.isEmpty ? '' : ' ${t.displayTitle}',
        'changes': changes.join(', '),
      });
    }
    final t = template;
    final parts = <String>[
      t.type.singular,
      if (t.type == EntryType.weight)
        '${t.value} kg'
      else if (t.title.isNotEmpty)
        t.displayTitle,
      fmtDate(t.date),
      if (t.endDate != null) trp('fino al {v}', {'v': fmtDate(t.endDate!)}),
      if (t.kind.isNotEmpty)
        t.type == EntryType.parasite
            ? displayKnownValue(t.kind, parasiteKinds)
            : t.kind,
      if (t.dosage.isNotEmpty) trp('posologia: {v}', {'v': t.dosage}),
      if (t.nextDate != null) trp('prossima: {v}', {'v': fmtDate(t.nextDate!)}),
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

  static DateTime? _d(dynamic v) {
    if (v is! String) return null;
    final parsed = DateTime.tryParse(v);
    if (parsed == null) return null;
    final match = RegExp(r'^\d{4}-\d{2}-\d{2}').firstMatch(v);
    if (match != null && Entry.dayKey(parsed) != match[0]) return null;
    return parsed;
  }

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

  static String get supportedCapabilities => [
    tr('Ecco cosa posso fare con il libretto di BauBook:'),
    [
      tr('Registrare vaccinazioni, richiami e date di scadenza.'),
      tr(
        'Registrare antiparassitari (tipo, data e scadenza) e sverminazioni con richiamo.',
      ),
      tr(
        'Registrare pesi, analisi, terapie (farmaco, posologia, inizio e fine), visite, farmaci, appuntamenti, sterilizzazioni, interventi chirurgici e test FIV/FeLV.',
      ),
      tr(
        'Consultare lo storico di ogni categoria: ultime registrazioni, date, scadenze, richiami, andamento dei pesi, terapie e relativi periodi, allergie e patologie registrate.',
      ),
      tr(
        "Proporre la modifica o l'eliminazione di una voce esistente (data, titolo, peso, scadenza, fine, posologia, note).",
      ),
      tr(
        'Registrare per un solo animale, per più animali o per tutti, usando anche date relative come oggi, ieri e domani.',
      ),
      tr(
        "Rispondere a domande come «Quando scade l'ultima vaccinazione?» o «Mostrami le terapie in corso».",
      ),
    ].map((line) => '• $line').join('\n'),
    tr(
      'Puoi scrivere «Cosa posso fare?» in qualsiasi momento per rivedere questo elenco.',
    ),
    tr(
      'Le modifiche richiedono sempre la tua conferma. Non posso modificare i dati anagrafici, telefonare, gestire allegati o sostituire il veterinario.',
    ),
  ].join('\n\n');

  /// Riconosce la richiesta esplicita dell'elenco delle capacità.
  static bool asksCapabilities(String message) {
    final m = message.toLowerCase();
    return RegExp(
      r'cosa posso fare|che cosa (posso|puoi) fare|what can (i|you) do|que (puis-je|peux-tu) faire|qu[eé] puedes hacer|was (kann ich|kannst du) tun',
      caseSensitive: false,
    ).hasMatch(m);
  }

  static bool recognisesPrompt(String message, List<Dog> dogs) {
    final m = message.toLowerCase();
    return RegExp(
          r'vaccin|antiparass|svermin|vermifug|pes[oaie]|terap|farmac|medic|visita|appuntament|analisi|esam|intervent|steril|castr|fiv|felv|scadenz|scadut|richiam|storico|riepilog|riassunt|allerg|patolog|promemori|somministr|libretto|registr|aggiung|inserisc|elimin|modific|corregg|cancell|sposta|aggiorn|vaccine|weight|therapy|visit|deworm|parasite|surgery|analysis|record|delete|update',
          caseSensitive: false,
        ).hasMatch(m) ||
        dogs.any((d) => d.name.isNotEmpty && m.contains(d.name.toLowerCase()));
  }

  /// Risposte brevi a una domanda di chiarimento, non prompt generici.
  static bool canClarify(String message, List<Dog> dogs) {
    final answer = message.trim().toLowerCase();
    if (answer.length > 100) return false;
    if (dogs.any((d) => d.name.trim().toLowerCase() == answer)) return true;
    return RegExp(
      r'^(oggi|ieri|domani|tutti|tutte|all|today|yesterday|tomorrow|sì|si|no|yes|\d{1,2}/\d{1,2}/\d{2,4}|\d{4}-\d{2}-\d{2}|\d+(?:[.,]\d+)?(?:\s*(?:mg|kg|ml|g))?)$',
    ).hasMatch(answer);
  }

  // Compatibilità con eventuali chiamanti: il riepilogo è già pseudonimizzato.
  static String historyDigest(List<Dog> dogs) => AiPrivacy(dogs, []).history();

  static Future<AssistantReply> ask(
    AiProvider provider,
    String apiKey,
    String message,
    List<Dog> dogs,
    String Function() newId, {
    List<String>? customModels,
    String customBaseUrl = '',
    String history = '',
    String previousRequest = '',
    Iterable<String> privateValues = const [],
  }) async {
    try {
      return await _ask(
        provider,
        apiKey,
        message,
        dogs,
        newId,
        customModels: customModels,
        customBaseUrl: customBaseUrl,
        history: history,
        previousRequest: previousRequest,
        privateValues: privateValues,
      ).timeout(const Duration(seconds: 60));
    } on TimeoutException {
      throw AssistantException(
        tr("L'assistente non ha risposto in tempo. Riprova tra poco."),
      );
    }
  }

  static Future<AssistantReply> _ask(
    AiProvider provider,
    String apiKey,
    String message,
    List<Dog> dogs,
    String Function() newId, {
    List<String>? customModels,
    String customBaseUrl = '',
    String history = '',
    String previousRequest = '',
    Iterable<String> privateValues = const [],
  }) async {
    final clarifying =
        previousRequest.isNotEmpty &&
        recognisesPrompt(previousRequest, dogs) &&
        canClarify(message, dogs);
    if (!recognisesPrompt(message, dogs) && !clarifying) {
      return AssistantReply(supportedCapabilities, []);
    }
    final privacy = AiPrivacy(dogs, privateValues);
    final safeMessage = privacy.encode(message);
    final safePrevious = clarifying ? privacy.encode(previousRequest) : '';
    final combined = '$safePrevious $safeMessage';
    final selected = privacy.animals.keys
        .where((alias) => RegExp('\\b$alias\\b').hasMatch(combined))
        .toSet();
    // Per un inserimento esplicito limita lo storico agli animali richiesti;
    // per consultazioni e richieste generali mantieni il contesto completo.
    final onlySelected =
        selected.isNotEmpty &&
        RegExp(
          r'\b(registra|aggiungi|inserisci|add|record)\b',
          caseSensitive: false,
        ).hasMatch(combined) &&
        !RegExp(
          r'\b(tutti|tutte|all|altri|altre)\b',
          caseSensitive: false,
        ).hasMatch(combined);
    final safeHistory = privacy.history(
      onlyAnimals: onlySelected ? selected : null,
    );
    final now = DateTime.now();
    final today =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final system =
        'Sei l\'assistente di un libretto sanitario per cani e gatti. Oggi è $today. '
        'Animali disponibili: ${privacy.animals.keys.join(', ')}. '
        'Quando l\'utente chiede di registrare qualcosa, chiama add_entry. '
        'Sverminazione (sverminare, vermifugo, sverminazione) va registrata con type="deworming": '
        'NON usare type="parasite", che è riservato ad antiparassitari esterni (spot-on, collari, spray). '
        'Risolvi date relative (oggi, ieri, domani) rispetto a oggi. '
        'Se mancano informazioni essenziali (quale animale, quale dato) chiedile con una breve domanda. '
        'Puoi anche CONSULTARE lo storico riportato in fondo e rispondere a domande su date, vaccinazioni, '
        'richiami, pesi, terapie e interventi (es. "quando è stata l\'ultima vaccinazione"). '
        'Per correggere o eliminare una voce esistente usa update_entry o delete_entry con l\'id '
        'indicato tra parentesi quadre nello storico; non aggiungere una voce nuova per correggerne una. '
        'Usa solo i dati dello storico, non inventare; se un dato non c\'è, dillo chiaramente. '
        'I nomi ANIMALE_n, VOCE_n e TESTO_n sono alias locali: restituiscili esattamente come appaiono, senza interpretarli o cambiarli. '
        'Se il comando non è pertinente o non riconoscibile rispondi soltanto BAUBOOK_UNSUPPORTED. '
        'Rispondi sempre in italiano, in modo breve.';
    final fullSystem =
        '$system${safeHistory.trim().isEmpty ? '' : '\n\nSTORICO DEL LIBRETTO (dal più recente):\n$safeHistory'}${safePrevious.isEmpty ? '' : '\n\nRICHIESTA PRECEDENTE DA CHIARIRE (pseudonimizzata):\n$safePrevious'}';

    final texts = <String>[];
    final calls = <({String name, Map<String, dynamic> args})>[];

    if (provider != AiProvider.gemini) {
      final models = (customModels != null && customModels.isNotEmpty)
          ? customModels
          : freeModels[provider] ?? const <String>[];
      if (models.isEmpty) {
        throw AssistantException(
          trp(
            'Nessun modello impostato per {provider}: aggiungilo da "Modelli AI" (icona memoria nella home).',
            {'provider': provider.label},
          ),
        );
      }
      final rawBase = provider == AiProvider.custom
          ? customBaseUrl
          : (baseUrls[provider] ?? '');
      if (rawBase.trim().isEmpty) {
        throw AssistantException(
          tr(
            'Imposta l\'URL del provider OpenAI compatibile nel dialog del provider AI.',
          ),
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
          {'role': 'user', 'content': safeMessage},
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
        lastError = '${res.statusCode}';
        if (res.statusCode != 429) quotaExhausted = false;
        // Chiave non valida o permessi: inutile provare gli altri modelli.
        if (res.statusCode == 401 || res.statusCode == 403) break;
      }
      if (ok == null) {
        throw AssistantException(
          quotaExhausted
              ? trp(
                  'Token gratuiti {provider} terminati su tutti i modelli ({models}). Riprova quando il limite si azzera o cambia provider nelle impostazioni.',
                  {'provider': provider.label, 'models': models.join(', ')},
                )
              : trp('Errore {provider} — codice HTTP {code}', {
                  'provider': provider.label,
                  'code': lastError,
                }),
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
                  {'text': safeMessage},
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
        lastError = '${res.statusCode}';
        if (res.statusCode != 429) quotaExhausted = false;
        if (res.statusCode == 401 || res.statusCode == 403) break;
      }
      if (ok == null) {
        throw AssistantException(
          quotaExhausted
              ? trp(
                  'Token gratuiti {provider} terminati su tutti i modelli ({models}). Riprova quando il limite si azzera o cambia provider nelle impostazioni.',
                  {'provider': 'Gemini', 'models': models.join(', ')},
                )
              : trp('Errore {provider} — codice HTTP {code}', {
                  'provider': 'Gemini',
                  'code': lastError,
                }),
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
        final target =
            privacy.entries[(a['entry_id'] ?? '').toString().toUpperCase()];
        final owner = dogs
            .where((dog) => dog.entries.any((e) => identical(e, target)))
            .firstOrNull;
        final hit = target == null || owner == null
            ? null
            : (dog: owner, entry: target);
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
            'title': privacy.decode(a['title'].toString().trim()),
          if ((a['dosage'] ?? '').toString().trim().isNotEmpty)
            'dosage': privacy.decode(a['dosage'].toString().trim()),
          if ((a['notes'] ?? '').toString().trim().isNotEmpty)
            'notes': privacy.decode(a['notes'].toString().trim()),
          if (a['weight_kg'] is num)
            'value': (a['weight_kg'] as num).toDouble(),
        };
        final proposedWeight = patch['value'];
        if (proposedWeight is double &&
            (!proposedWeight.isFinite || proposedWeight <= 0)) {
          continue;
        }
        final proposedStart = patch['date'] as DateTime? ?? hit.entry.date;
        final proposedEnd = patch['endDate'] as DateTime? ?? hit.entry.endDate;
        if (hit.entry.type == EntryType.therapy &&
            proposedEnd != null &&
            calendarDaysBetween(proposedStart, proposedEnd) < 0) {
          continue;
        }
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

      if (call.name != 'add_entry') continue;
      final names = (a['dogs'] is List ? a['dogs'] as List : const [])
          .map((e) => e.toString().toLowerCase().trim())
          .toList();
      if (names.isEmpty && dogs.length != 1) continue;
      final all =
          names.contains('*') ||
          names.contains('tutti') ||
          (names.isEmpty && dogs.length == 1);
      final selected = all
          ? List<Dog>.from(dogs)
          : privacy.animals.entries
                .where((a) => names.contains(a.key.toLowerCase()))
                .map((a) => a.value)
                .toList();
      for (final n in names) {
        if (!all &&
            !privacy.animals.keys.any((key) => key.toLowerCase() == n)) {
          misses.add(n);
        }
      }
      final type = _parseType(a['type']);
      final date = _d(a['date']);
      if (selected.isEmpty || type == null || date == null) continue;
      final weight = finiteNumber(a['weight_kg']);
      final title = privacy.decode((a['title'] ?? '').toString());
      final end = _d(a['end_date']);
      if (type == EntryType.weight && (weight == null || weight <= 0)) continue;
      if (type == EntryType.therapy &&
          (title.trim().isEmpty ||
              (end != null && calendarDaysBetween(date, end) < 0))) {
        continue;
      }
      var next = _d(a['next_date']);
      if (type == EntryType.vaccine && next == null) next = addOneYear(date);
      final now = DateTime.now();
      if (type == EntryType.visit &&
          !date.isBefore(DateTime(now.year, now.month, now.day))) {
        next = date;
      }
      actions.add(
        ProposedAction(
          selected,
          Entry(
            id: newId(),
            type: type,
            date: date,
            title: title,
            value: weight,
            nextDate: next,
            endDate: end,
            dosage: privacy.decode((a['dosage'] ?? '').toString()),
            kind:
                type == EntryType.parasite &&
                    parasiteKinds.contains(a['parasite_kind'])
                ? a['parasite_kind'] as String
                : '',
            notes: privacy.decode((a['notes'] ?? '').toString()),
          ),
        ),
      );
    }

    var text = privacy.decode(texts.join('\n').trim());
    if (misses.isNotEmpty) {
      text =
          '${text.isEmpty ? '' : '$text\n'}Non trovo questi animali: ${misses.join(', ')}.';
    }
    if (notFound.isNotEmpty) {
      text =
          '${text.isEmpty ? '' : '$text\n'}Non trovo queste voci: ${notFound.join(', ')}.';
    }
    if (actions.isEmpty &&
        (text.isEmpty ||
            text.contains('BAUBOOK_UNSUPPORTED') ||
            RegExp(
              r'non (ho capito|posso aiutarti|riconosco|è pertinente)',
              caseSensitive: false,
            ).hasMatch(text))) {
      text = supportedCapabilities;
    }
    return AssistantReply(text, actions);
  }
}

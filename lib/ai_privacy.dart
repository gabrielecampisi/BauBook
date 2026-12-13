import 'models.dart';
import 'regional_formats.dart';

/// Confine dei dati in uscita: solo vocabolario funzionale, date, misure e
/// identificativi temporanei. Qualsiasi altro testo resta in una mappa locale
/// per la durata della richiesta; non viene inviato al provider.
class AiPrivacy {
  final Map<String, String> _aliases = {};
  final Map<String, String> _local = {};
  final Map<String, String> _private = {};
  final Set<String> _privateNumbers = {};
  final Map<String, Dog> animals = {};
  final Map<String, Entry> entries = {};

  AiPrivacy(List<Dog> dogs, Iterable<String> additionalPrivate) {
    final values = <String>[
      ...additionalPrivate,
      for (final d in dogs) ...[
        d.ownerName,
        d.ownerPhone,
        d.vetName,
        d.vetPhone,
        d.vetMobile,
        d.vetAddress,
        d.microchip,
        d.tattoo,
        d.photoPath ?? '',
        d.id,
      ],
    ];
    for (final value in values) {
      final clean = value.trim();
      if (clean.isEmpty) continue;
      _private[clean.toLowerCase()] = clean;
      if (RegExp(r'^\+?[\d\s()./‐-―-]+$').hasMatch(clean)) {
        final digits = clean.replaceAll(RegExp(r'\D'), '');
        if (digits.length >= 5) _privateNumbers.add(digits);
      }
      for (final word in clean.split(RegExp(r'\s+'))) {
        if (word.length >= 2 &&
            RegExp(r'^[\p{L}]+$', unicode: true).hasMatch(word)) {
          _private[word.toLowerCase()] = word;
        }
      }
    }
    for (final dog in dogs) {
      final alias = 'ANIMALE_${animals.length + 1}';
      animals[alias] = dog;
      _aliases[dog.name.toLowerCase()] = alias;
      _local[alias] = dog.displayName;
      for (final entry in dog.entries) {
        entries['VOCE_${entries.length + 1}'] = entry;
      }
    }
  }

  static final _words =
      '''
a al alla alle allo agli ad anche ancora anno anni aprile agosto aggiungi aggiungere
aggiunto applica appuntamento appuntamenti assurdo antiparassitario antiparassitari
analisi animale animali cane cani gatto gatti cat dog castrazione cerca che chi
chiedere ci come completa compressa compresse consultare consulta correggi
correggere costo da dal dalla dalle dei del della delle di dicembre dimmi
dimenticato dose dosi dosaggio dosage dovuta due durata e ed elimina eliminare
eliminato elenco esame esami eseguito è era fa fatto fai febbraio farmaco farmaci
felv fiv fiv/felv fine fino fra giorno giorni giornaliero gennaio giovedì giugno
gli goccia gocce grammi ha ho i il in indica inserisci inserire intervento interventi
ieri kg lb lbs libbra libbre pound pounds livres pfund libras g mg ml mcg ui l la le li lo loro luglio lunedì ma maggio marzo martedì
mercoledì mese mesi metti modifica modificare mostra NEL nel nella nelle no non
note novembre nuovo nuova ogni oggi ottobre ora ore orario passato dal per
peso pesi pesava pesato pillola pillole posologia precedente prenota prima prossimo
prossima quali quale quando quanto quanti record registra registrare registrato
richiamo richiami rinnova ripeti ripetere risulta sabato scadenza scadenze scaduto
scaduta settembre settimana settimane si sì sono somministra somministrare
somministrato spot on spot-on collare pasticca spray shampoo iniezione altro
sverminare sverminazione vermifugo sterilizzazione storico storia subito sul
sulla terapia terapie termine test tra tutti tutte ultima ultimo ultime ultimi un
una uno vaccina vaccino vaccini vaccinazione vaccinazioni valore valori venerdì
visita visite voglio vorrei puoi posso puoi avuto rispetto dopo prima senza
rispondi sposta cambia sostituisci cancella cancellare cancellalo cancellala annulla annullare annullalo annullala elimina eliminalo eliminala rimuovi rimuovere togli toglilo togliere disfa appena inserito inserita registrata quello quella risultato positivo negativo esito data date
inizio iniziata finita terminata manca mancano quale quali quanti quante conoscere
informazioni salute controllo controlli elenco ricordami ricorda promemoria riepilogo riassunto età razza sesso nato nata nascita
quello quella questo questa mio mia miei tuo tua suoi suo sua
allergia allergie condizioni patologia patologie maschio femmina specie
the a an add update delete last next today yesterday tomorrow all weight
vaccine vaccination visit surgery therapy parasite deworming analysis date
when what show list medication dose every day days week months start end
and for of to in on is was has have with from until please
zero uno due tre quattro cinque sei sette otto nove dieci undici dodici
tredici quattordici quindici sedici diciassette diciotto diciannove venti
domenica mattina sera mezzogiorno notte minuti
ed invece anzi volevo dire intendevo stessa stesso stessi stesse relativo relativa appena anche
lui lei loro entrambi entrambe esatto confermato annullato proposta salvato
same instead actually correct change also that about yes no which which one it remove undo cancel deleted added entry entries just
how much many again previous both other others earlier later done saved
und auch stattdessen gleich vorher letzte letzten letztes nächste nächsten
wie viel wann welche welcher welches heute gestern morgen ja nein
eintrag gewicht impfung impfungen entwurmung behandlung besuch untersuchung
hinzufügen ändern löschen lösche entferne entfernen rückgängig stornieren datum dosierung medikament tage tag woche wochen
et aussi plutôt même pareil avant après autre autres quand combien quelle quel
oui non aujourd’hui aujourd hui hier demain vaccin vaccination poids vermifuge
traitement médicament dose visite rappel ajouter modifier supprimer supprime efface effacer annule annuler celui celle dernier dernière jour jours
y también tambien mismo misma antes después despues otro otra cuánto cuanto
cuándo cuando cuál cual hoy ayer mañana sí si no vacuna vacunación peso
tratamiento desparasitación medicamento dosis visita cita añadir agregar
modificar borrar borra elimina eliminar quita quitar cancela cancelar deshaz último última ese esa eso fecha día dias días semana semanas
'''
          .toLowerCase()
          .split(RegExp(r'\s+'))
          .where((w) => w.isNotEmpty)
          .toSet();
  static final _phone = RegExp(
    r'(?<!\d)(?:\d{4}-\d{2}-\d{2}|\d{1,2}/\d{1,2}/\d{2,4})(?!\d)|(?<!\d)(?:\+|00)?\d(?:[\s().,/;‐-―-]*\d){5,}(?!\d)',
  );
  static final _date = RegExp(r'^\d{4}-\d{2}-\d{2}$|^\d{1,2}/\d{1,2}/\d{2,4}$');
  static final _tokens = RegExp(
    r'\d{4}-\d{2}-\d{2}|\d{1,2}/\d{1,2}/\d{2,4}|[\p{L}\p{M}\d_]+(?:[.,]\d+)?|[^\s]',
    unicode: true,
  );
  static final _number = RegExp(r'^\d{1,4}(?:[.,]\d{1,3})?$');

  bool _isDate(String value) {
    if (!_date.hasMatch(value)) return false;
    final parts = value.split(RegExp('[-/]')).map(int.parse).toList();
    final y = value.contains('-') ? parts[0] : parts[2];
    final m = parts[1];
    final d = value.contains('-') ? parts[2] : parts[0];
    return y >= 0 && y <= 2100 && m >= 1 && m <= 12 && d >= 1 && d <= 31;
  }

  String _opaque(String value) {
    final k = value.toLowerCase();
    return _aliases.putIfAbsent(k, () {
      final token = 'TESTO_${_local.length + 1}';
      _local[token] = value;
      return token;
    });
  }

  String encode(String original) {
    var text = original;
    // Numeri noti possono essere digitati con spazi, parentesi o trattini diversi.
    for (final digits in _privateNumbers) {
      final pattern = digits.split('').join(r'[\s()./‐-―-]*');
      text = text.replaceAll(RegExp('(?<!\\d)$pattern(?!\\d)'), ' RISERVATO ');
    }
    // Prima i dati noti, anche se contengono parole del vocabolario.
    final secrets = _private.values.toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    for (final secret in secrets) {
      text = text.replaceAll(
        RegExp(
          '(?<![\\p{L}\\d])${RegExp.escape(secret)}(?![\\p{L}\\d])',
          caseSensitive: false,
          unicode: true,
        ),
        ' RISERVATO ',
      );
    }
    text = text.replaceAll(
      RegExp(r'[\w.+%-]+@[\w.-]+\.[\p{L}]{2,}', unicode: true),
      ' RISERVATO ',
    );
    text = text.replaceAllMapped(
      _phone,
      (m) => _isDate(m[0]!) ? m[0]! : ' RISERVATO ',
    );
    // Nomi animali e nomi composti: alias, mai il nome reale.
    for (final a in animals.entries) {
      if (a.value.name.trim().isEmpty) continue;
      text = text.replaceAll(
        RegExp(
          '(?<![\\p{L}\\d])${RegExp.escape(a.value.name)}(?![\\p{L}\\d])',
          caseSensitive: false,
          unicode: true,
        ),
        ' ${a.key} ',
      );
    }
    return text.replaceAllMapped(_tokens, (m) {
      final v = m[0]!;
      if (animals.containsKey(v) || v == 'RISERVATO') return v;
      // Anche una parola uguale ad un alias immesso dall'utente non può
      // trasportare dati: gli alias sono risolti soltanto localmente.
      if (_isDate(v) ||
          _number.hasMatch(v) ||
          _words.contains(v.toLowerCase())) {
        return v.toLowerCase();
      }
      if (RegExp(r'^[.,!?;:()/-]$').hasMatch(v)) return v;
      return _opaque(v);
    });
  }

  String decode(String value) => value.replaceAllMapped(
    RegExp(r'\b(?:ANIMALE|TESTO)_\d+\b', caseSensitive: false),
    (m) => _local[m[0]!.toUpperCase()] ?? m[0]!,
  );

  static const historyLimit = 40;

  // Match only locally. The original query is never appended to the outgoing
  // history. Type stems cover the five supported interface languages.
  static final _historyTypes = <EntryType, RegExp>{
    EntryType.vaccine: RegExp(r'^(vaccin|vacun|impf)'),
    EntryType.parasite: RegExp(
      r'^(antiparass|antiparas|parasite|parasiten|pulc|zecc|flea|tick|puce|tique|garrapat|flo[hö]|zeck|spot|collar)',
    ),
    EntryType.deworming: RegExp(
      r'^(svermin|vermif|entwurm|deworm|desparasit|vermifug)',
    ),
    EntryType.weight: RegExp(r'^(pes[oaé]|weight|poids|gewicht|weigh)'),
    EntryType.analysis: RegExp(
      r'^(analis|analy|esam|untersuch|labor|refert|rapport|report|result|risultat|befund)',
    ),
    EntryType.therapy: RegExp(
      r'^(terap|therap|traitement|tratamiento|behandlung|farmac|medic|dose|dosag|posolog|medikament)',
    ),
    EntryType.visit: RegExp(
      r'^(visit|appuntament|appointment|cita|besuch|farmac)',
    ),
    EntryType.surgery: RegExp(
      r'^(intervent|surg|operat|chirurg|cirug|sterili|castr|kastr|neuter|spay)',
    ),
    EntryType.fivfelv: RegExp(r'^(fiv|felv)'),
  };
  static final _historyTokens = RegExp(r'[\p{L}\p{N}]+', unicode: true);
  static Set<String> _historyWords(String value) =>
      _historyTokens.allMatches(value.toLowerCase()).map((m) => m[0]!).toSet();

  List<Entry> _historySelection(
    Dog dog,
    String query,
    Set<String> referencedEntries,
    Map<Entry, String> aliases,
    bool focused,
  ) {
    final list = List<Entry>.of(dog.entries)
      ..sort((a, b) => b.date.compareTo(a.date));
    if (!focused && list.length <= historyLimit) return list;

    final words = _historyWords(query);
    final requestedTypes = _historyTypes.entries
        .where((t) => words.any(t.value.hasMatch))
        .map((t) => t.key)
        .toSet();
    final specific = words
        .where(
          (w) =>
              w.length >= 3 &&
              !_words.contains(w) &&
              !_number.hasMatch(w) &&
              !_historyTypes.values.any((pattern) => pattern.hasMatch(w)) &&
              !animals.values.any((d) => _historyWords(d.name).contains(w)),
        )
        .toSet();
    final years = RegExp(r'\b(?:19|20|21)\d{2}\b')
        .allMatches(query)
        .map((m) => int.parse(m[0]!))
        .toSet();
    final dates = <String>{};
    for (final m in RegExp(
      r'\b(\d{4})-(\d{1,2})-(\d{1,2})\b',
    ).allMatches(query)) {
      dates.add('${m[1]}-${m[2]!.padLeft(2, '0')}-${m[3]!.padLeft(2, '0')}');
    }
    for (final m in RegExp(
      r'\b(\d{1,2})[/.](\d{1,2})[/.](\d{4})\b',
    ).allMatches(query)) {
      dates.add('${m[3]}-${m[2]!.padLeft(2, '0')}-${m[1]!.padLeft(2, '0')}');
    }
    final oldest = RegExp(
      r'\b(?:prim[oa]|first|oldest|premi[eè]r[e]?|primero|primera|erst[eern]*|ältest[eern]*)\b',
      caseSensitive: false,
    ).hasMatch(query);
    final activeTherapy = RegExp(
      r'\b(?:in corso|attiv[aeo]|ongoing|active|en cours|activ[ae]|laufend|aktuell|en curso)\b',
      caseSensitive: false,
    ).hasMatch(query);
    final now = DateTime.now();

    int score(Entry e) {
      var value = referencedEntries.contains(aliases[e]) ? 1000 : 0;
      if (requestedTypes.contains(e.type)) value += 40;
      final titleWords = _historyWords('${e.title} ${e.kind}');
      final matching = specific.where(titleWords.contains).length;
      value += matching * 100;
      final title = e.title.trim().toLowerCase();
      if (matching > 0 &&
          title.isNotEmpty &&
          query.toLowerCase().contains(title)) {
        value += 100;
      }
      for (final date in [
        e.date,
        if (e.nextDate != null) e.nextDate!,
        if (e.endDate != null) e.endDate!,
      ]) {
        if (dates.contains(Entry.dayKey(date))) value += 250;
        if (years.contains(date.year)) value += 20;
      }
      if (activeTherapy &&
          e.type == EntryType.therapy &&
          calendarDaysBetween(e.date, now) >= 0 &&
          (e.endDate == null || calendarDaysBetween(now, e.endDate!) >= 0)) {
        value += 100;
      }
      return value;
    }

    final scores = {for (final e in list) e: score(e)};
    final relevant = list.where((e) => scores[e]! > 0).toList()
      ..sort((a, b) {
        final byScore = scores[b]!.compareTo(scores[a]!);
        if (byScore != 0) return byScore;
        return oldest ? a.date.compareTo(b.date) : b.date.compareTo(a.date);
      });
    final selected = <Entry>{...relevant.take(historyLimit)};
    if (focused && selected.isNotEmpty) {
      return list.where(selected.contains).toList();
    }
    if (selected.length < historyLimit) {
      // Always keep a recent example of each category when there's room, so
      // a long series of weights cannot hide the last vaccination or exam.
      final categories = selected.map((e) => e.type).toSet();
      for (final e in list) {
        if (selected.length == historyLimit) break;
        if (categories.add(e.type)) selected.add(e);
      }
      for (final e in list) {
        if (selected.length == historyLimit) break;
        selected.add(e);
      }
    }
    return list.where(selected.contains).toList();
  }

  String history({
    Set<String>? onlyAnimals,
    String query = '',
    Set<String> referencedEntries = const {},
    bool focused = false,
  }) {
    final b = StringBuffer();
    final aliases = {for (final e in entries.entries) e.value: e.key};
    for (final a in animals.entries) {
      if (onlyAnimals != null && !onlyAnimals.contains(a.key)) continue;
      final d = a.value;
      b.writeln(
        '${a.key} (${d.isCat ? 'gatto' : 'cane'}'
        '${d.breed.isEmpty ? '' : ', razza: ${encode(d.breed)}'}'
        '${d.sex.isEmpty ? '' : ', sesso: ${encode(d.sex)}'}'
        ')',
      );
      if (d.allergies.isNotEmpty) b.writeln('allergie: ${encode(d.allergies)}');
      if (d.conditions.isNotEmpty) {
        b.writeln('patologie: ${encode(d.conditions)}');
      }
      final selected = _historySelection(
        d,
        query,
        referencedEntries,
        aliases,
        focused,
      );
      if (selected.length < d.entries.length) {
        b.writeln(
          'STORICO PARZIALE: ${selected.length} voci mostrate su ${d.entries.length}. Le altre non sono incluse.',
        );
      }
      for (final e in selected) {
        final id = aliases[e]!;
        b.writeln(
          '[$id] ${Entry.dayKey(e.date)} — ${e.type.name}'
          ' · ${encode(e.title)}'
          '${e.type == EntryType.weight && e.value != null && e.value!.isFinite && e.value! > 0 && e.value! <= 5000 ? ' · ${e.value} ${RegionalFormats.current.weight.symbol}' : ''}'
          '${e.dosage.isNotEmpty ? ' · ${encode(e.dosage)}' : ''}'
          '${e.endDate != null ? ' · fino al ${Entry.dayKey(e.endDate!)}' : ''}'
          '${e.nextDate != null ? ' · richiamo ${Entry.dayKey(e.nextDate!)}' : ''}'
          '${e.notes.isNotEmpty ? ' · note: ${_opaque(e.notes)}' : ''}',
        );
      }
    }
    return b.toString();
  }
}

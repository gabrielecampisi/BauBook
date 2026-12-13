import 'l10n.dart';
import 'regional_formats.dart';
import 'record_id.dart';
import 'pet_journal.dart';
import 'pet_sitter_plan.dart';

String displayKnownValue(String value, Iterable<String> knownValues) =>
    knownValues.contains(value) ? tr(value) : value;

/// Numeri serializzabili in JSON: NaN e infinito non sono dati validi.
double? finiteNumber(Object? value) {
  final number = double.tryParse('${value ?? ''}');
  return number != null && number.isFinite ? number : null;
}

int calendarDaysBetween(DateTime start, DateTime end) => DateTime.utc(
  end.year,
  end.month,
  end.day,
).difference(DateTime.utc(start.year, start.month, start.day)).inDays;

enum EntryType {
  vaccine,
  parasite,
  deworming,
  weight,
  analysis,
  therapy,
  visit,
  surgery,
  fivfelv,
}

extension EntryTypeX on EntryType {
  String get label => switch (this) {
    EntryType.vaccine => l10n.msgVaccini,
    EntryType.parasite => l10n.msgAntiparassitari,
    EntryType.deworming => l10n.msgSverminazione,
    EntryType.weight => l10n.msgPeso,
    EntryType.analysis => l10n.msgAnalisi,
    EntryType.therapy => l10n.msgTerapie,
    EntryType.visit => l10n.msgVisiteEFarmaci,
    EntryType.surgery => l10n.msgSterilizzazioneEInterventi,
    EntryType.fivfelv => l10n.msgTestFIVFeLV,
  };
  String get singular => switch (this) {
    EntryType.vaccine => l10n.msgVaccinazione,
    EntryType.parasite => l10n.msgAntiparassitario,
    EntryType.deworming => l10n.msgSverminazione,
    EntryType.weight => l10n.msgPeso,
    EntryType.analysis => l10n.msgAnalisi,
    EntryType.therapy => l10n.msgTerapia,
    EntryType.visit => l10n.msgVisitaFarmaco,
    EntryType.surgery => l10n.msgIntervento,
    EntryType.fivfelv => l10n.msgTestFIVFeLV,
  };
}

enum AnimalType { dog, cat }

extension AnimalTypeX on AnimalType {
  /// Etichetta della specie: Cane / Gatto.
  String get label => switch (this) {
    AnimalType.dog => l10n.msgCane,
    AnimalType.cat => l10n.msgGatto,
  };

  /// Parola dopo l'articolo già presente (del, al, un): cane / gatto.
  String get one => switch (this) {
    AnimalType.dog => l10n.msgCane_df392201,
    AnimalType.cat => l10n.msgGatto_aef5629b,
  };

  /// Plurale: cani / gatti.
  String get many => switch (this) {
    AnimalType.dog => l10n.msgCani,
    AnimalType.cat => l10n.msgGatti,
  };
}

/// Gruppi sanguigni riconosciuti per specie.
const dogBloodTypes = ['DEA 1 positivo', 'DEA 1 negativo', 'Non noto'];
const catBloodTypes = ['A', 'B', 'AB', 'Mik', 'Non noto'];

List<String> bloodTypesFor(AnimalType t) =>
    t == AnimalType.cat ? catBloodTypes : dogBloodTypes;

class TherapyReminder {
  final int everyDays, hour, minute;
  const TherapyReminder({this.everyDays = 1, this.hour = 9, this.minute = 0});
  Map<String, dynamic> toJson() => {
    'everyDays': everyDays,
    'hour': hour,
    'minute': minute,
  };
  factory TherapyReminder.fromJson(Map j) => TherapyReminder(
    everyDays: (int.tryParse('${j['everyDays']}') ?? 1).clamp(1, 3650),
    hour: (int.tryParse('${j['hour']}') ?? 9).clamp(0, 23),
    minute: (int.tryParse('${j['minute']}') ?? 0).clamp(0, 59),
  );
}

/// Prossime occorrenze, ancorate al giorno d'inizio e all'ora locale.
List<DateTime> therapyOccurrences(Entry e, DateTime now, {int limit = 48}) {
  if (e.type != EntryType.therapy || limit <= 0) return [];
  final start = DateTime(e.date.year, e.date.month, e.date.day);
  final today = DateTime(now.year, now.month, now.day);
  final end = e.endDate;
  final last = end == null ? null : DateTime(end.year, end.month, end.day);
  final elapsed = DateTime.utc(
    today.year,
    today.month,
    today.day,
  ).difference(DateTime.utc(start.year, start.month, start.day)).inDays;
  final times = <DateTime>{};
  for (final r in e.reminders) {
    final period = r.everyDays.clamp(1, 3650);
    var offset = elapsed <= 0 ? 0 : (elapsed ~/ period) * period;
    for (var i = 0; i <= limit; i++, offset += period) {
      final day = DateTime(start.year, start.month, start.day + offset);
      if (last != null && day.isAfter(last)) break;
      final at = DateTime(day.year, day.month, day.day, r.hour, r.minute);
      if (at.isAfter(now)) times.add(at);
    }
  }
  return (times.toList()..sort()).take(limit).toList();
}

class Entry {
  final String id;
  final EntryType type;
  DateTime date;
  String title;

  /// Null for legacy records where the original title source is unknown.
  /// False marks a personal title; true marks an explicitly selected preset.
  bool? titleIsPreset;
  double? value;
  DateTime? nextDate;
  bool nextDateExplicit;
  int? repeatMonths;

  /// Identificativo della successiva somministrazione: il record resta storico.
  String? renewedById;
  DateTime? previousNextDate;
  bool get renewed => renewedById != null;
  DateTime? endDate;
  String dosage;
  String kind;
  String notes;
  String? path;
  List<String> extraPaths;
  bool excludeFromPdf;
  List<TherapyReminder> reminders;
  List<String> get attachments => [?path, ...extraPaths];

  /// Titoli predefiniti che l'app (o versioni precedenti) salvava in italiano.
  static const defaultTitles = {
    'Vaccini',
    'Vaccinazione',
    'Antiparassitari',
    'Antiparassitario',
    'Sverminazione',
    'Peso',
    'Analisi',
    'Terapie',
    'Terapia',
    'Visite e farmaci',
    'Visita / farmaco',
    'Visita veterinaria',
    'Sterilizzazione e interventi',
    'Intervento',
    'Sterilizzazione',
    'Castrazione',
    'Test FIV/FeLV',
    'Somministrato',
  };

  /// Titolo da mostrare: vuoto → etichetta del tipo; uguale a un predefinito
  /// italiano → tradotto; qualunque altro testo resta com'è. Il dato salvato
  /// non cambia mai.
  String get displayTitle {
    if (title.isEmpty) return type.singular;
    return titleIsPreset != false && defaultTitles.contains(title)
        ? tr(title)
        : title;
  }

  double? cost;
  String costCurrency;
  List<String> doneDays;

  Entry({
    required this.id,
    required this.type,
    required this.date,
    this.title = '',
    this.titleIsPreset,
    this.value,
    this.nextDate,
    this.nextDateExplicit = false,
    this.repeatMonths,
    this.renewedById,
    this.previousNextDate,
    this.endDate,
    this.dosage = '',
    this.kind = '',
    this.notes = '',
    this.path,
    List<String>? extraPaths,
    this.excludeFromPdf = false,
    List<TherapyReminder>? reminders,
    this.cost,
    this.costCurrency = 'EUR',
    List<String>? doneDays,
  }) : doneDays = doneDays ?? [],
       extraPaths = List.of(extraPaths ?? []),
       reminders = List.of(
         reminders ??
             (type == EntryType.therapy ? [const TherapyReminder()] : []),
       );

  void restoreFrom(Entry saved) {
    date = saved.date;
    title = saved.title;
    titleIsPreset = saved.titleIsPreset;
    value = saved.value;
    nextDate = saved.nextDate;
    nextDateExplicit = saved.nextDateExplicit;
    repeatMonths = saved.repeatMonths;
    renewedById = saved.renewedById;
    previousNextDate = saved.previousNextDate;
    endDate = saved.endDate;
    dosage = saved.dosage;
    kind = saved.kind;
    notes = saved.notes;
    path = saved.path;
    extraPaths = List.of(saved.extraPaths);
    excludeFromPdf = saved.excludeFromPdf;
    reminders = List.of(saved.reminders);
    cost = saved.cost;
    costCurrency = saved.costCurrency;
    doneDays = List.of(saved.doneDays);
  }

  static String dayKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Visita futura messa a calendario: la scadenza coincide con la data della visita.
  bool get isAppointment =>
      type == EntryType.visit &&
      nextDate != null &&
      dayKey(nextDate!) == dayKey(date);

  bool doneOn(DateTime d) => doneDays.contains(dayKey(d));

  /// Giorni totali della terapia, se ha una data di fine.
  int? get totalDays =>
      endDate == null ? null : calendarDaysBetween(date, endDate!) + 1;

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type.name,
    'date': date.toIso8601String(),
    'title': title,
    if (titleIsPreset != null) 'titleIsPreset': titleIsPreset,
    'value': value,
    'nextDate': nextDate?.toIso8601String(),
    if (nextDateExplicit) 'nextDateExplicit': true,
    if (repeatMonths != null) 'repeatMonths': repeatMonths,
    if (renewedById != null) 'renewedById': renewedById,
    if (previousNextDate != null)
      'previousNextDate': previousNextDate!.toIso8601String(),
    'endDate': endDate?.toIso8601String(),
    'dosage': dosage,
    'kind': kind,
    'notes': notes,
    'path': path,
    'extraPaths': extraPaths,
    'excludeFromPdf': excludeFromPdf,
    'reminders': reminders.map((r) => r.toJson()).toList(),
    'cost': cost,
    if (cost != null) 'costCurrency': costCurrency,
    'doneDays': doneDays,
  };

  /// Lettura tollerante: un tipo sconosciuto (backup di altre versioni) diventa
  /// una visita, i campi assenti prendono un valore di default.
  factory Entry.fromJson(Map<String, dynamic> j) {
    DateTime? d(dynamic v) =>
        v == null ? null : DateTime.tryParse(v.toString());
    final id = j['id'];
    final path = j['path'];
    return Entry(
      id: id is String && id.isNotEmpty ? id : newRecordId(),
      type:
          EntryType.values.where((t) => t.name == j['type']).firstOrNull ??
          EntryType.visit,
      date: d(j['date']) ?? DateTime.now(),
      title: (j['title'] ?? '').toString(),
      titleIsPreset: j['titleIsPreset'] is bool
          ? j['titleIsPreset'] as bool
          : null,
      value: finiteNumber(j['value']),
      nextDate: d(j['nextDate']),
      nextDateExplicit: j['nextDateExplicit'] == true,
      repeatMonths: int.tryParse('${j['repeatMonths']}'),
      renewedById: j['renewedById'] is String
          ? j['renewedById'] as String
          : null,
      previousNextDate: d(j['previousNextDate']),
      endDate: d(j['endDate']),
      dosage: (j['dosage'] ?? '').toString(),
      kind: (j['kind'] ?? '').toString(),
      notes: (j['notes'] ?? '').toString(),
      path: path is String && path.isNotEmpty ? path : null,
      extraPaths: (j['extraPaths'] as List? ?? []).whereType<String>().toList(),
      excludeFromPdf: j['excludeFromPdf'] == true,
      reminders: j['reminders'] is List
          ? (j['reminders'] as List)
                .whereType<Map>()
                .map(TherapyReminder.fromJson)
                .toList()
          : null,
      cost: finiteNumber(j['cost']),
      costCurrency: RegionalFormats.validCurrency(j['costCurrency']),
      doneDays: (j['doneDays'] as List? ?? const [])
          .whereType<String>()
          .toList(),
    );
  }
}

/// Contatto utile (veterinario di fiducia, toelettatore, pensione, emergenza…)
/// salvato tra i "Contatti Utili" e incluso nel backup.
class UsefulContact {
  final String id;
  String name;
  String role;
  String phone;
  String email;
  String notes;
  UsefulContact({
    required this.id,
    this.name = '',
    this.role = '',
    this.phone = '',
    this.email = '',
    this.notes = '',
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'role': role,
    'phone': phone,
    'email': email,
    'notes': notes,
  };

  factory UsefulContact.fromJson(Map<String, dynamic> j) {
    final id = j['id'];
    return UsefulContact(
      id: id is String && id.isNotEmpty ? id : newRecordId(),
      name: (j['name'] ?? '').toString(),
      role: (j['role'] ?? '').toString(),
      phone: (j['phone'] ?? '').toString(),
      email: (j['email'] ?? '').toString(),
      notes: (j['notes'] ?? '').toString(),
    );
  }
}

class Dog {
  final String id;
  String name;
  String get displayName => name.trim().isEmpty ? l10n.msgSenzaNome : name;
  String breed;

  /// Specie: cane (predefinito anche per i backup vecchi) o gatto.
  AnimalType type;
  String microchip;
  DateTime birthDate;
  String? photoPath;
  String vetName;
  String vetPhone;
  String vetMobile;
  String vetAddress;
  String sex;
  bool neutered;
  String coat;
  String tattoo;
  String bloodType;
  String allergies;
  String conditions;
  DateTime? chipDate;
  DateTime? registryDate;
  String ownerName;
  String ownerPhone;
  List<Entry> entries;
  List<JournalRecord> journal;
  PetSitterPlan petSitter;

  Dog({
    required this.id,
    required this.name,
    required this.breed,
    this.type = AnimalType.dog,
    required this.microchip,
    required this.birthDate,
    this.photoPath,
    this.vetName = '',
    this.vetPhone = '',
    this.vetMobile = '',
    this.vetAddress = '',
    this.sex = '',
    this.neutered = false,
    this.coat = '',
    this.tattoo = '',
    this.bloodType = '',
    this.allergies = '',
    this.conditions = '',
    this.chipDate,
    this.registryDate,
    this.ownerName = '',
    this.ownerPhone = '',
    List<Entry>? entries,
    List<JournalRecord>? journal,
    this.petSitter = const PetSitterPlan(),
  }) : entries = entries ?? [],
       journal = List.of(journal ?? []);

  void restoreFrom(Dog saved) {
    name = saved.name;
    breed = saved.breed;
    type = saved.type;
    microchip = saved.microchip;
    birthDate = saved.birthDate;
    photoPath = saved.photoPath;
    vetName = saved.vetName;
    vetPhone = saved.vetPhone;
    vetMobile = saved.vetMobile;
    vetAddress = saved.vetAddress;
    sex = saved.sex;
    neutered = saved.neutered;
    coat = saved.coat;
    tattoo = saved.tattoo;
    bloodType = saved.bloodType;
    allergies = saved.allergies;
    conditions = saved.conditions;
    chipDate = saved.chipDate;
    registryDate = saved.registryDate;
    ownerName = saved.ownerName;
    ownerPhone = saved.ownerPhone;
    journal = List.of(saved.journal);
    petSitter = saved.petSitter;
    final existing = {for (final e in entries) e.id: e};
    entries = [
      for (final e in saved.entries)
        existing[e.id] == null ? e : (existing[e.id]!..restoreFrom(e)),
    ];
  }

  List<Entry> of(EntryType t) =>
      entries.where((e) => e.type == t).toList()
        ..sort((a, b) => b.date.compareTo(a.date));

  bool get isCat => type == AnimalType.cat;

  Entry? latest(EntryType t) {
    final l = of(t);
    return l.isEmpty ? null : l.first;
  }

  /// Scadenze future (prossime vaccinazioni / antiparassitari).
  /// Scadenze passate non ancora rinnovate da un inserimento successivo dello stesso tipo e nome.
  List<Entry> get overdue {
    final today = DateTime.now();
    final start = DateTime(today.year, today.month, today.day);
    return entries
        .where(
          (e) =>
              e.nextDate != null &&
              e.nextDate!.isBefore(start) &&
              !e.isAppointment &&
              !entries.any(
                (o) =>
                    o.id != e.id &&
                    o.type == e.type &&
                    o.title.toLowerCase() == e.title.toLowerCase() &&
                    o.date.isAfter(e.date),
              ),
        )
        .toList()
      ..sort((a, b) => a.nextDate!.compareTo(b.nextDate!));
  }

  List<Entry> get upcoming {
    final today = DateTime.now();
    final start = DateTime(today.year, today.month, today.day);
    return entries
        .where((e) => e.nextDate != null && !e.nextDate!.isBefore(start))
        .toList()
      ..sort((a, b) => a.nextDate!.compareTo(b.nextDate!));
  }

  String get age {
    final now = DateTime.now();
    var months = (now.year - birthDate.year) * 12 + now.month - birthDate.month;
    if (now.day < birthDate.day) months--;
    if (months < 0) months = 0;
    final y = months ~/ 12, m = months % 12;
    final ys = l10n.ageYears(y);
    final ms = l10n.ageMonths(m);
    if (y == 0) return ms;
    if (m == 0) return ys;
    return '$ys ${l10n.msgE} $ms';
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'breed': breed,
    'type': type.name,
    'microchip': microchip,
    'birthDate': birthDate.toIso8601String(),
    'photoPath': photoPath,
    'vetName': vetName,
    'vetPhone': vetPhone,
    'vetMobile': vetMobile,
    'vetAddress': vetAddress,
    'sex': sex,
    'neutered': neutered,
    'coat': coat,
    'tattoo': tattoo,
    'bloodType': bloodType,
    'allergies': allergies,
    'conditions': conditions,
    'chipDate': chipDate?.toIso8601String(),
    'registryDate': registryDate?.toIso8601String(),
    'ownerName': ownerName,
    'ownerPhone': ownerPhone,
    'entries': entries.map((e) => e.toJson()).toList(),
    if (journal.isNotEmpty) 'journal': journal.map((e) => e.toJson()).toList(),
    if (!petSitter.isEmpty) 'petSitter': petSitter.toJson(),
  };

  /// Lettura tollerante: le voci illeggibili vengono saltate invece di far
  /// fallire tutto il ripristino.
  factory Dog.fromJson(Map<String, dynamic> j) {
    DateTime? d(dynamic v) =>
        v == null ? null : DateTime.tryParse(v.toString());
    final rawEntries = j['entries'] is List ? j['entries'] as List : const [];
    final entries = <Entry>[];
    for (final raw in rawEntries) {
      if (raw is! Map) continue;
      try {
        entries.add(Entry.fromJson(Map<String, dynamic>.from(raw)));
      } catch (_) {}
    }
    final id = j['id'];
    final name = j['name'];
    final microchip = j['microchip'];
    return Dog(
      id: id is String && id.isNotEmpty ? id : newRecordId(),
      name: name is String ? name : '',
      breed: (j['breed'] ?? '').toString(),
      type:
          AnimalType.values.where((t) => t.name == j['type']).firstOrNull ??
          AnimalType.dog,
      microchip: (microchip ?? '').toString(),
      birthDate: d(j['birthDate']) ?? DateTime.now(),
      photoPath:
          j['photoPath'] is String && (j['photoPath'] as String).isNotEmpty
          ? j['photoPath'] as String
          : null,
      vetName: (j['vetName'] ?? '').toString(),
      vetPhone: (j['vetPhone'] ?? '').toString(),
      vetMobile: (j['vetMobile'] ?? '').toString(),
      vetAddress: (j['vetAddress'] ?? '').toString(),
      sex: (j['sex'] ?? '').toString(),
      neutered: j['neutered'] == true,
      coat: (j['coat'] ?? '').toString(),
      tattoo: (j['tattoo'] ?? '').toString(),
      bloodType: (j['bloodType'] ?? '').toString(),
      allergies: (j['allergies'] ?? '').toString(),
      conditions: (j['conditions'] ?? '').toString(),
      chipDate: d(j['chipDate']),
      registryDate: d(j['registryDate']),
      ownerName: (j['ownerName'] ?? '').toString(),
      ownerPhone: (j['ownerPhone'] ?? '').toString(),
      entries: entries,
      journal: JournalRecord.readList(j['journal']),
      petSitter:
          PetSitterPlan.fromJson(j['petSitter']) ?? const PetSitterPlan(),
    );
  }
}

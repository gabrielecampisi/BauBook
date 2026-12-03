import 'l10n.dart';

enum EntryType { vaccine, parasite, deworming, weight, analysis, therapy, visit, surgery }

extension EntryTypeX on EntryType {
  String get label => tr(switch (this) {
        EntryType.vaccine => 'Vaccini',
        EntryType.parasite => 'Antiparassitari',
        EntryType.deworming => 'Sverminazione',
        EntryType.weight => 'Peso',
        EntryType.analysis => 'Analisi',
        EntryType.therapy => 'Terapie',
        EntryType.visit => 'Visite e farmaci',
        EntryType.surgery => 'Sterilizzazione e interventi',
      });
  String get singular => tr(switch (this) {
        EntryType.vaccine => 'Vaccinazione',
        EntryType.parasite => 'Antiparassitario',
        EntryType.deworming => 'Sverminazione',
        EntryType.weight => 'Peso',
        EntryType.analysis => 'Analisi',
        EntryType.therapy => 'Terapia',
        EntryType.visit => 'Visita / farmaco',
        EntryType.surgery => 'Intervento',
      });
}

class Entry {
  final String id;
  final EntryType type;
  DateTime date;
  String title;
  double? value;
  DateTime? nextDate;
  DateTime? endDate;
  String dosage;
  String kind;
  String notes;
  String? path;
  double? cost;
  List<String> doneDays;

  Entry({
    required this.id,
    required this.type,
    required this.date,
    this.title = '',
    this.value,
    this.nextDate,
    this.endDate,
    this.dosage = '',
    this.kind = '',
    this.notes = '',
    this.path,
    this.cost,
    List<String>? doneDays,
  }) : doneDays = doneDays ?? [];

  static String dayKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Visita futura messa a calendario: la scadenza coincide con la data della visita.
  bool get isAppointment => type == EntryType.visit && nextDate != null && dayKey(nextDate!) == dayKey(date);

  bool doneOn(DateTime d) => doneDays.contains(dayKey(d));

  /// Giorni totali della terapia, se ha una data di fine.
  int? get totalDays => endDate == null ? null : endDate!.difference(date).inDays + 1;

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'date': date.toIso8601String(),
        'title': title,
        'value': value,
        'nextDate': nextDate?.toIso8601String(),
        'endDate': endDate?.toIso8601String(),
        'dosage': dosage,
        'kind': kind,
        'notes': notes,
        'path': path,
        'cost': cost,
        'doneDays': doneDays,
      };

  /// Lettura tollerante: un tipo sconosciuto (backup di altre versioni) diventa
  /// una visita, i campi assenti prendono un valore di default.
  factory Entry.fromJson(Map<String, dynamic> j) {
    DateTime? d(dynamic v) => v == null ? null : DateTime.tryParse(v.toString());
    final id = j['id'];
    final path = j['path'];
    return Entry(
      id: id is String && id.isNotEmpty ? id : '${DateTime.now().microsecondsSinceEpoch}',
      type: EntryType.values.where((t) => t.name == j['type']).firstOrNull ?? EntryType.visit,
      date: d(j['date']) ?? DateTime.now(),
      title: (j['title'] ?? '').toString(),
      value: num.tryParse('${j['value'] ?? ''}')?.toDouble(),
      nextDate: d(j['nextDate']),
      endDate: d(j['endDate']),
      dosage: (j['dosage'] ?? '').toString(),
      kind: (j['kind'] ?? '').toString(),
      notes: (j['notes'] ?? '').toString(),
      path: path is String && path.isNotEmpty ? path : null,
      cost: num.tryParse('${j['cost'] ?? ''}')?.toDouble(),
      doneDays: (j['doneDays'] as List? ?? const []).whereType<String>().toList(),
    );
  }
}

class Dog {
  final String id;
  String name;
  String breed;
  String microchip;
  DateTime birthDate;
  String? photoPath;
  String vetName;
  String vetPhone;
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

  Dog({
    required this.id,
    required this.name,
    required this.breed,
    required this.microchip,
    required this.birthDate,
    this.photoPath,
    this.vetName = '',
    this.vetPhone = '',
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
  }) : entries = entries ?? [];

  List<Entry> of(EntryType t) =>
      entries.where((e) => e.type == t).toList()..sort((a, b) => b.date.compareTo(a.date));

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
        .where((e) =>
            e.nextDate != null &&
            e.nextDate!.isBefore(start) &&
            !e.isAppointment &&
            !entries.any((o) =>
                o.id != e.id &&
                o.type == e.type &&
                o.title.toLowerCase() == e.title.toLowerCase() &&
                o.date.isAfter(e.date)))
        .toList()
      ..sort((a, b) => a.nextDate!.compareTo(b.nextDate!));
  }

  List<Entry> get upcoming {
    final today = DateTime.now();
    final start = DateTime(today.year, today.month, today.day);
    return entries.where((e) => e.nextDate != null && !e.nextDate!.isBefore(start)).toList()
      ..sort((a, b) => a.nextDate!.compareTo(b.nextDate!));
  }

  String get age {
    final now = DateTime.now();
    var months = (now.year - birthDate.year) * 12 + now.month - birthDate.month;
    if (now.day < birthDate.day) months--;
    if (months < 0) months = 0;
    final y = months ~/ 12, m = months % 12;
    if (y == 0) return '$m ${m == 1 ? 'mese' : 'mesi'}';
    if (m == 0) return '$y ${y == 1 ? 'anno' : 'anni'}';
    return '$y ${y == 1 ? 'anno' : 'anni'} e $m ${m == 1 ? 'mese' : 'mesi'}';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'breed': breed,
        'microchip': microchip,
        'birthDate': birthDate.toIso8601String(),
        'photoPath': photoPath,
        'vetName': vetName,
        'vetPhone': vetPhone,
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
      };

  /// Lettura tollerante: le voci illeggibili vengono saltate invece di far
  /// fallire tutto il ripristino.
  factory Dog.fromJson(Map<String, dynamic> j) {
    DateTime? d(dynamic v) => v == null ? null : DateTime.tryParse(v.toString());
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
      id: id is String && id.isNotEmpty ? id : '${DateTime.now().microsecondsSinceEpoch}',
      name: name is String && name.isNotEmpty ? name : 'Senza nome',
      breed: (j['breed'] ?? '').toString(),
      microchip: (microchip ?? '').toString(),
      birthDate: d(j['birthDate']) ?? DateTime.now(),
      photoPath: j['photoPath'] is String && (j['photoPath'] as String).isNotEmpty ? j['photoPath'] as String : null,
      vetName: (j['vetName'] ?? '').toString(),
      vetPhone: (j['vetPhone'] ?? '').toString(),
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
    );
  }
}

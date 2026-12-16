import 'dart:convert';

import 'package:cryptography/cryptography.dart';

import '../models.dart';

typedef FamilyJson = Map<String, dynamic>;

FamilyJson familyMap(Object? value) => Map<String, dynamic>.from(value as Map);
Object? _ordered(Object? v) {
  if (v is double &&
      v.isFinite &&
      v.abs() <= 9007199254740991 &&
      v == v.truncateToDouble()) {
    return v.toInt();
  }
  if (v is Map) {
    final keys = v.keys.cast<String>().toList()..sort();
    return {for (final k in keys) k: _ordered(v[k])};
  }
  if (v is List) return v.map(_ordered).toList();
  return v;
}

String familyCanonical(Object? value) => jsonEncode(_ordered(value));
bool familyEqual(Object? a, Object? b) =>
    familyCanonical(a) == familyCanonical(b);
FamilyJson familyCopy(FamilyJson value) =>
    familyMap(jsonDecode(jsonEncode(value)));
Future<String> familyRecordKey(String kind, String id, [String? day]) async {
  final digest = await Sha256().hash(
    utf8.encode(jsonEncode([kind, id, if (kind == 'dose_day') day])),
  );
  return digest.bytes.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
}

const _profile = [
  'name',
  'breed',
  'type',
  'microchip',
  'birthDate',
  'sex',
  'neutered',
  'coat',
  'tattoo',
  'bloodType',
  'allergies',
  'conditions',
  'chipDate',
  'registryDate',
];
const _entry = [
  'type',
  'date',
  'title',
  'titleIsPreset',
  'value',
  'nextDate',
  'nextDateExplicit',
  'repeatMonths',
  'renewedById',
  'previousNextDate',
  'endDate',
  'dosage',
  'kind',
  'notes',
  'cost',
  'costCurrency',
  'reminders',
];
const _journal = ['kind', 'date', 'text', 'grams', 'notes'];
const _care = ['feeding', 'routine', 'care', 'emergency'];
FamilyJson _pick(FamilyJson data, List<String> allow) => {
  for (final k in allow)
    if (data.containsKey(k)) k: data[k],
};
List<FamilyJson> _list(Object? data) =>
    (data as List? ?? []).map(familyMap).toList();

/// Explicit allowlist: never use the backup serialization as a wire payload.
Future<FamilyJson> familyProject(FamilyJson dog) async {
  final out = <String, dynamic>{};
  Future<void> add(
    String kind,
    String id,
    FamilyJson data, [
    String? day,
  ]) async {
    if (id.isEmpty || id.trim() != id || id.length > 256) {
      throw const FormatException('Invalid Family record id');
    }
    final key = '$kind:${await familyRecordKey(kind, id, day)}';
    if (out.containsKey(key)) {
      throw const FormatException('Duplicate Family record id');
    }
    out[key] = {'kind': kind, 'recordId': id, 'day': ?day, 'data': data};
  }

  await add('profile', 'profile', _pick(dog, _profile));
  for (final e in _list(dog['entries'])) {
    final id = e['id'] as String;
    await add('entry', id, _pick(e, _entry));
    if (e['type'] == 'therapy') {
      for (final d in (e['doneDays'] as List? ?? [])) {
        if (d is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(d)) {
          throw const FormatException('Invalid Family day');
        }
        await add('dose_day', id, {'done': true}, d);
      }
    }
  }
  for (final e in _list(dog['journal'])) {
    await add('journal', e['id'] as String, _pick(e, _journal));
  }
  final care = familyMap(dog['petSitter'] ?? {});
  await add('care_plan', 'care_plan', _pick(care, _care));
  return out;
}

/// A remote version contains only an allowlisted record. Attachments are metadata
/// in the separate cache; the binary integration is a subsequent phase.
Future<void> familyValidateVersion(FamilyJson v) async {
  final kind = v['kind'];
  if (![
        'profile',
        'entry',
        'journal',
        'care_plan',
        'dose_day',
        'attachment',
      ].contains(kind) ||
      v['revision'] is! int ||
      (v['revision'] as int) <= 0 ||
      v['schemaVersion'] != 1 ||
      v['deleted'] is! bool ||
      v['recordKey'] is! String ||
      !RegExp(r'^[0-9a-f]{64}$').hasMatch(v['recordKey'] as String)) {
    throw const FormatException('Invalid Family version');
  }
  if (v['deleted'] == true) return;
  final value = familyMap(v['value']);
  final id = value['recordId'] as String;
  final data = familyMap(value['data']);
  final allow = switch (kind) {
    'profile' => _profile,
    'entry' => _entry,
    'journal' => _journal,
    'care_plan' => _care,
    'dose_day' => ['done'],
    _ => ['parentKind', 'parentId', 'sha', 'bytes', 'mime', 'order'],
  };
  if (data.keys.any((k) => !allow.contains(k))) {
    throw const FormatException('Unexpected Family field');
  }
  if (await familyRecordKey(kind as String, id, value['day'] as String?) !=
      v['recordKey']) {
    throw const FormatException('Invalid Family key');
  }
  if (kind == 'profile' && id != 'profile' ||
      kind == 'care_plan' && id != 'care_plan') {
    throw const FormatException('Invalid singleton');
  }
  if (kind == 'attachment') {
    if (!['profile', 'entry'].contains(data['parentKind']) ||
        data['parentId'] is! String ||
        (data['parentId'] as String).isEmpty ||
        (data['parentKind'] == 'profile' && data['parentId'] != 'profile') ||
        data['sha'] is! String ||
        !RegExp(r'^[0-9a-f]{64}$').hasMatch(data['sha'] as String) ||
        data['bytes'] is! int ||
        (data['bytes'] as int) < 1 ||
        (data['bytes'] as int) > 20000000 ||
        data['mime'] is! String ||
        !RegExp(r'^[a-z0-9.+-]{1,64}/[a-z0-9.+-]{1,64}$')
            .hasMatch(data['mime'] as String) ||
        data['order'] is! int ||
        (data['order'] as int) < 0 ||
        (data['order'] as int) > 999) {
      throw const FormatException('Invalid Family attachment');
    }
  }
  if (kind == 'dose_day' &&
      (value['day'] is! String || data['done'] is! bool)) {
    throw const FormatException('Invalid Family dose');
  }
}

/// Merge an authorized complete materialized view into one explicitly bound pet.
/// Preserve local-only fields and file paths. Never attach a remote file path.
FamilyJson familyMaterialize(
  String localId,
  FamilyJson? local,
  FamilyJson versions,
) {
  final live = versions.values
      .map(familyMap)
      .where((v) => v['deleted'] == false)
      .toList();
  final profiles = live.where((v) => v['kind'] == 'profile').toList();
  if (profiles.length != 1) {
    throw const FormatException('Missing Family profile');
  }
  final profile = familyMap(familyMap(profiles.single['value'])['data']);
  if (profile['name'] is! String ||
      !['dog', 'cat'].contains(profile['type']) ||
      DateTime.tryParse('${profile['birthDate']}') == null) {
    throw const FormatException('Invalid Family profile');
  }
  final target = local == null
      ? <String, dynamic>{'id': localId}
      : familyCopy(local);
  for (final k in _profile) {
    target.remove(k);
  }
  target.addAll(profile);
  target['id'] = localId;
  final oldEntries = {for (final e in _list(local?['entries'])) e['id']: e};
  final entries = <FamilyJson>[];
  final days = <String, List<String>>{};
  for (final v in live.where((v) => v['kind'] == 'dose_day')) {
    final value = familyMap(v['value']);
    if (familyMap(value['data'])['done'] == true) {
      days
          .putIfAbsent(value['recordId'] as String, () => [])
          .add(value['day'] as String);
    }
  }
  final ids = <String>{};
  for (final v in live.where((v) => v['kind'] == 'entry')) {
    final value = familyMap(v['value']), data = familyMap(value['data']);
    final id = value['recordId'] as String;
    if (!ids.add(id) ||
        !EntryType.values.any((t) => t.name == data['type']) ||
        DateTime.tryParse('${data['date']}') == null ||
        data['title'] is! String) {
      throw const FormatException('Invalid Family entry');
    }
    final prior = oldEntries[id];
    final row = <String, dynamic>{
      'id': id,
      ...data,
      'doneDays': data['type'] == 'therapy'
          ? ((days[id] ?? [])..sort())
          : (prior?['doneDays'] ?? []),
    };
    if (prior != null) {
      for (final k in ['path', 'extraPaths', 'excludeFromPdf']) {
        if (prior.containsKey(k)) row[k] = prior[k];
      }
    }
    entries.add(row);
  }
  // A deletion must not silently drop the only local references to files.
  for (final e in oldEntries.entries) {
    if (!ids.contains(e.key) &&
        (e.value['path'] != null ||
            (e.value['extraPaths'] as List? ?? []).isNotEmpty)) {
      throw StateError('family_local_attachment_review');
    }
  }
  target['entries'] = entries;
  target['journal'] = [
    for (final v in live.where((v) => v['kind'] == 'journal'))
      {
        'id': familyMap(v['value'])['recordId'],
        ...familyMap(familyMap(v['value'])['data']),
      },
  ];
  final care = familyMap(target['petSitter'] ?? {});
  for (final k in _care) {
    care.remove(k);
  }
  for (final v in live.where((v) => v['kind'] == 'care_plan')) {
    care.addAll(familyMap(familyMap(v['value'])['data']));
  }
  target['petSitter'] = care;
  final parsed = Dog.fromJson(target);
  if (parsed.entries.length != entries.length ||
      parsed.journal.length != (target['journal'] as List).length) {
    throw const FormatException('Incomplete Family projection');
  }
  return parsed.toJson();
}

/// Diff from the last acknowledged *local projection*, not an entire backup.
/// Archived children are retained on the server and not marked as undone.
List<FamilyJson> familyChanges(
  FamilyJson baseline,
  FamilyJson current,
  FamilyJson versions,
) {
  final result = <FamilyJson>[];
  final keys = {...baseline.keys, ...current.keys};
  final entryIds = current.values
      .map(familyMap)
      .where((v) => v['kind'] == 'entry')
      .map((v) => v['recordId'])
      .toSet();
  for (final key in keys) {
    final old = baseline[key], now = current[key];
    if (familyEqual(old, now)) continue;
    final row = familyMap(now ?? old);
    final kind = row['kind'], id = row['recordId'];
    if (kind == 'dose_day' && !entryIds.contains(id)) continue;
    final version = versions[key] == null ? null : familyMap(versions[key]);
    final base = version?['revision'] ?? 0;
    if (version?['deleted'] == true && now != null) {
      throw StateError('family_deleted_record_review');
    }
    final deleted = now == null && kind != 'dose_day';
    if (deleted && base == 0) throw StateError('family_untracked_delete');
    final data = now == null
        ? (kind == 'dose_day' ? {'done': false} : null)
        : familyMap(now)['data'];
    final change = {
      'kind': kind,
      'recordId': id,
      if (row.containsKey('day')) 'day': row['day'],
      'baseRevision': base,
      'deleted': deleted,
      'data': data,
    };
    if (kind == 'entry' &&
        old != null &&
        now != null &&
        familyMap(familyMap(old)['data'])['renewedById'] != null &&
        familyMap(familyMap(now)['data'])['renewedById'] == null) {
      change['intent'] = 'reopen_renewal';
      final d = familyMap(data);
      d['nextDateExplicit'] = true;
      d.putIfAbsent('nextDate', () => null);
      change['data'] = d;
    }
    result.add(change);
  }
  if (result.length > 12) throw StateError('family_group_review');
  return result;
}

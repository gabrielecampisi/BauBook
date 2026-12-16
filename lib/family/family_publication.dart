import 'dart:convert';

import 'family_records.dart';

/// Local-only plan. Contains the same allowlisted records that the initial
/// publication would send. Never log or persist an unconfirmed preview.
class FamilyPublicationPlan {
  FamilyPublicationPlan(this.target, this.batches);
  final FamilyJson target;
  final List<List<FamilyJson>> batches;

  Map<String, int> get counts {
    final counts = <String, int>{};
    for (final raw in target.values) {
      final kind = familyMap(raw)['kind'] as String;
      counts[kind] = (counts[kind] ?? 0) + 1;
    }
    return counts;
  }

  int get payloadBytes => batches.fold(
    0,
    (total, batch) => total + utf8.encode(jsonEncode(batch)).length,
  );
}

Future<FamilyPublicationPlan> prepareFamilyPublication(FamilyJson local) async {
  final target = await familyProject(local);
  // Build a dependency-safe order: successor before closed renewal,
  // entry before dose. Reject damaged histories before the first write.
  final ordered = <FamilyJson>[];
  final entries = <String, FamilyJson>{};
  for (final raw in target.values) {
    final r = familyMap(raw);
    if (r['kind'] == 'entry') entries[r['recordId'] as String] = r;
    if (r['kind'] == 'profile' || r['kind'] == 'care_plan') ordered.add(r);
  }
  final seen = <String>{}, visiting = <String>{};
  void visit(String id) {
    if (seen.contains(id)) return;
    final r = entries[id];
    if (r == null || !visiting.add(id)) {
      throw StateError('family_invalid_renewal_graph');
    }
    final next = familyMap(r['data'])['renewedById'];
    if (next != null) visit(next as String);
    visiting.remove(id);
    seen.add(id);
    ordered.add(r);
  }

  for (final id in entries.keys) {
    visit(id);
  }
  for (final raw in target.values) {
    final r = familyMap(raw);
    if (r['kind'] == 'dose_day' || r['kind'] == 'journal') ordered.add(r);
  }
  final batches = <List<FamilyJson>>[];
  var batch = <FamilyJson>[];
  for (final r in ordered) {
    final change = {...r, 'baseRevision': 0, 'deleted': false};
    if (utf8.encode(jsonEncode(change)).length > 66000) {
      throw StateError('family_publication_record_too_large');
    }
    if (batch.length == 12 ||
        utf8.encode(jsonEncode([...batch, change])).length > 120000) {
      batches.add(batch);
      batch = [];
    }
    batch.add(change);
  }
  if (batch.isNotEmpty) batches.add(batch);
  if (ordered.length != target.length) {
    throw StateError('family_publication_incomplete');
  }
  return FamilyPublicationPlan(target, batches);
}

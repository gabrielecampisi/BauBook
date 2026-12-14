import 'family_records.dart';

/// One durable atomically replaced document per binding; cursor/cache/outbox and
/// pending local apply are never written to independent preference keys.
abstract interface class FamilyJournal {
  Future<FamilyJson?> read();
  Future<void> replace(FamilyJson state);
  Future<void> close();
}

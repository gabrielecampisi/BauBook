import 'family_journal.dart';
import 'family_journal_native.dart';

Future<FamilyJournal> openFamilyJournal(String key) =>
    NativeFamilyJournal.open(key);

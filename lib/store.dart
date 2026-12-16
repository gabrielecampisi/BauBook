import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show MethodChannel;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ai_backup.dart';
import 'app_files.dart';
import 'appearance.dart';
import 'home_layout.dart';
import 'pdf_sections.dart';
import 'gemini_service.dart' show AiProvider, GeminiService;
import 'l10n.dart';
import 'models.dart';
import 'pet_journal.dart';
import 'pet_sitter_plan.dart';
import 'muffin_content.dart';
import 'regional_formats.dart';
import 'record_id.dart';
import 'review_prompt.dart' show reviewPromptAfterUses;
import 'utils.dart';
import 'notifications.dart';
import 'family/family_sync.dart';
import 'family/family_records.dart';
import 'family/family_api.dart';
import 'family/family_journal.dart';

/// Errore di backup/ripristino con un messaggio pensato per l'utente.
class BackupException implements Exception {
  final String message;
  BackupException(this.message);
  @override
  String toString() => message;
}

/// Esito di un ripristino.
class RestoreResult {
  final int dogs;
  final int skippedEntries;
  final int skippedFiles;
  final int restoredKeys;
  final bool preservedCustomProvider;
  final bool settingsRestoreFailed;
  const RestoreResult(
    this.dogs, {
    this.skippedEntries = 0,
    this.skippedFiles = 0,
    this.restoredKeys = 0,
    this.preservedCustomProvider = false,
    this.settingsRestoreFailed = false,
  });

  String get message {
    final b = StringBuffer(
      '${l10n.msgRipristinoCompletato}: ${l10n.restoredAnimalCount(dogs)}',
    );
    if (skippedEntries > 0) {
      b.write(', ${l10n.skippedEntryCount(skippedEntries)}');
    }
    if (skippedFiles > 0) {
      b.write(', ${l10n.skippedFileCount(skippedFiles)}');
    }
    if (restoredKeys > 0) {
      b.write(', ${l10n.restoredKeyCount(restoredKeys)}');
    }
    if (preservedCustomProvider) {
      b.write('. ${l10n.msgProviderAIPersonalizzatoMantenutoVerificaURLE}');
    }
    if (settingsRestoreFailed) {
      b.write('. ${l10n.msgAlcuneImpostazioniNonSonoStateRipristinate}');
    }
    return '$b.';
  }
}

/// Il backup è protetto da password: il ripristino deve chiederla.
class BackupPasswordRequired extends BackupException {
  BackupPasswordRequired() : super(l10n.msgIlBackupEProtettoDaPassword);
}

class AppStore extends ChangeNotifier implements FamilyArchive {
  final List<FamilySyncController> _familySync = [];
  final Set<FamilySyncController> _familyDrafts = {};
  bool _familyInForeground = true;

  /// Only the explicitly enabled experimental Family flow may attach bindings.
  /// Normal Free/Plus startup never opens a journal or calls the network.
  FamilySyncController attachFamilySync(
    FamilyBinding binding,
    FamilyApi api,
    FamilyJournal journal, {
    String? installationId,
    bool startAutomatically = true,
  }) {
    if (!familyClientEnabled) throw StateError('Family client disabled');
    if (_familySync.any(
      (s) =>
          s.binding.localId == binding.localId ||
          s.binding.familyId == binding.familyId &&
              s.binding.scopeId == binding.scopeId,
    )) {
      throw StateError('Family binding already attached');
    }
    final sync = FamilySyncController(
      binding: binding,
      api: api,
      journal: journal,
      archive: this,
      installationId: installationId,
    );
    _familySync.add(sync);
    if (startAutomatically) {
      sync.setForeground(_familyInForeground);
    } else {
      _familyDrafts.add(sync);
    }
    return sync;
  }

  /// Explicitly enable a successfully initialized binding. Drafts must not
  /// start merely because Android resumes after an authorization dialog.
  void activateFamilySync(FamilySyncController sync) {
    if (!_familySync.contains(sync) ||
        sync.status != FamilySyncStatus.upToDate) {
      throw StateError('Family binding not initialized');
    }
    _familyDrafts.remove(sync);
    sync.setForeground(_familyInForeground);
  }

  Future<void> detachFamilySync(FamilySyncController sync) async {
    if (!_familySync.remove(sync)) return;
    _familyDrafts.remove(sync);
    await sync.close();
  }

  void familyForeground(bool active) {
    _familyInForeground = active;
    for (final sync in _familySync) {
      if (!_familyDrafts.contains(sync)) sync.setForeground(active);
    }
  }

  void pauseFamilySync() {
    for (final sync in _familySync) {
      sync.pause();
    }
  }

  Future<void> closeFamilySync() async {
    final list = List<FamilySyncController>.of(_familySync);
    _familySync.clear();
    _familyDrafts.clear();
    Object? failure;
    StackTrace? trace;
    for (final sync in list) {
      try {
        await sync.close();
      } catch (error, stack) {
        failure ??= error;
        trace ??= stack;
      }
    }
    if (failure != null) Error.throwWithStackTrace(failure, trace!);
  }

  List<FamilyJson> _familyPersistedAnimals() {
    if (_unreadableArchive) throw StateError('family_archive_unreadable');
    return (jsonDecode(_lastGoodDogs ?? '[]') as List).map(familyMap).toList();
  }

  @override
  Future<FamilyJson?> readAnimal(String id) => _serialWrite(
    () async =>
        _familyPersistedAnimals().where((d) => d['id'] == id).firstOrNull,
  );

  @override
  Future<bool> compareAndApply(
    String id,
    FamilyJson? before,
    FamilyJson? after,
  ) async {
    if (after != null && after['id'] != id) return false;
    bool changed = false;
    final applied = await _serialWrite(() async {
      final persisted = _familyPersistedAnimals();
      final old = persisted.where((d) => d['id'] == id).firstOrNull;
      final live = dogs.where((d) => d.id == id).firstOrNull;
      if (!familyEqual(old, before) || !familyEqual(live?.toJson(), before)) {
        return false;
      }
      if (familyEqual(before, after)) return true;
      final next = after == null ? null : Dog.fromJson(after);
      if (next != null && !familyEqual(next.toJson(), after)) return false;
      // Entry IDs also identify local notification schedules. A newly
      // received ID must not collide with another animal's records.
      if (next != null) {
        final nextIds = next.entries.map((e) => e.id).toSet();
        if (nextIds.length != next.entries.length) return false;
        final priorIds = (before?['entries'] as List? ?? [])
            .map((e) => familyMap(e)['id'] as String)
            .toSet();
        final added = nextIds.difference(priorIds);
        if (dogs.any(
              (d) => d.id != id && d.entries.any((e) => added.contains(e.id)),
            ) ||
            persisted.any(
              (d) =>
                  d['id'] != id &&
                  (d['entries'] as List? ?? []).any(
                    (e) => added.contains(familyMap(e)['id']),
                  ),
            )) {
          return false;
        }
      }
      final saveRevision = _saveRevision;
      final index = persisted.indexWhere((d) => d['id'] == id);
      if (index >= 0) {
        if (after == null) {
          persisted.removeAt(index);
        } else {
          persisted[index] = after;
        }
      } else if (after != null) {
        persisted.add(after);
      }
      await _persistDogs(jsonEncode(persisted));
      // A save may have been queued during the async disk write. Do not
      // overwrite an edited live object; the pending WAL will require review.
      if (_saveRevision != saveRevision ||
          !familyEqual(live?.toJson(), before)) {
        return false;
      }
      if (next == null) {
        dogs.removeWhere((d) => d.id == id);
      } else if (live == null) {
        dogs.add(next);
      } else {
        live.restoreFrom(next);
      }
      changed = true;
      notifyListeners();
      return true;
    });
    if (!applied) return false;
    // Check again after any local saves queued while persistence was in progress.
    final verified = await _serialWrite(
      () async =>
          familyEqual(
            _familyPersistedAnimals().where((d) => d['id'] == id).firstOrNull,
            after,
          ) &&
          familyEqual(
            dogs.where((d) => d.id == id).firstOrNull?.toJson(),
            after,
          ),
    );
    if (verified && changed) {
      final oldIds = (before?['entries'] as List? ?? [])
          .map((e) => familyMap(e)['id'] as String)
          .toSet();
      final nextIds = (after?['entries'] as List? ?? [])
          .map((e) => familyMap(e)['id'] as String)
          .toSet();
      unawaited(
        _queueNotification(() async {
          for (final removed in oldIds.difference(nextIds)) {
            await Notifications.cancel(removed);
          }
        }).then((_) => refreshNotifications()),
      );
      unawaited(autoBackupIfDue());
    }
    return verified;
  }

  static const _key = 'dogs_v1';
  static const _pdfSectionsKey = 'pdf_sections_v1';
  static const _providerKey = 'ai_provider';
  static const _aiModelsKey = 'ai_models';
  static const _aiBaseUrlKey = 'ai_custom_base_url';
  static const _lastBackupKey = 'last_backup';
  static const _autoBackupKey = 'last_auto_backup';
  static const _autoBackupEnabledKey = 'auto_backup_enabled';
  static const _autoBackupDirKey = 'auto_backup_dir';
  static const _autoBackupDaysKey = 'auto_backup_days';
  static const _muffinEnabledKey = 'muffin_curiosities_enabled_v1';
  static const _muffinLastKey = 'muffin_last_fact_v1';
  static const _muffinTopicsKey = 'muffin_topics_v1';
  static const _regionalKey = 'regional_formats_v1';
  static const _languageKey = 'app_language_v1';
  static const _confirmExitKey = 'confirm_exit_v1';
  static const _reviewLaunchesKey = 'review_launches_v1';
  static const _reviewPromptDoneKey = 'review_prompt_done_v1';
  static const _appearanceKey = 'bau_appearance_v1';
  static const _homeLayoutKey = 'bau_home_layout_v1';
  static const _autoBackupKeepKey = 'auto_backup_keep';
  static const _contactsKey = 'useful_contacts_v1';
  static const _wizardDoneKey = 'wizard_done';
  static const _defaultOwnerNameKey = 'default_owner_name';
  static const _defaultOwnerPhoneKey = 'default_owner_phone';
  static const _defaultVetNameKey = 'default_vet_name';
  static const _defaultVetPhoneKey = 'default_vet_phone';
  static const _defaultVetMobileKey = 'default_vet_mobile';
  static const _defaultVetAddressKey = 'default_vet_address';

  /// Canale nativo (Android) che scrive in una cartella scelta dall'utente.
  static const _iosBackupChannel = MethodChannel(
    'it.baubook.app/backup_folder',
  );
  static const _safChannel = MethodChannel('it.baubook.app/saf');
  List<Dog> dogs = [];
  List<UsefulContact> usefulContacts = [];

  bool wizardCompleted = false;
  // Vero mentre il wizard e' aperto: evita che aggiungere il primo animale lo chiuda.
  bool wizardInProgress = false;
  String defaultOwnerName = '';
  String defaultOwnerPhone = '';
  String defaultVetName = '';
  String defaultVetPhone = '';
  String defaultVetMobile = '';
  String defaultVetAddress = '';

  /// Chiavi API per provider (salvate nello storage cifrato).
  final Map<AiProvider, String> apiKeys = {};
  AiProvider provider = AiProvider.gemini;
  Set<PdfSection> pdfSections = PdfSection.all;
  DateTime? lastBackup;
  DateTime? lastAutoBackup;

  /// Copia automatica attiva in background.
  bool autoBackupEnabled = true;

  /// Cartella delle copie automatiche: `content://` (Android) o `file://`.
  /// Vuota = cartella privata dell'app.
  String autoBackupDir = '';

  /// 'system' (predefinita) o un codice lingua supportato.
  String languagePreference = L10n.system;

  /// Chiede conferma prima di uscire con il tasto Indietro dalla Home.
  bool confirmExit = true;

  /// Avvii dell'app e stato della richiesta di recensione Play Store.
  int reviewLaunches = 0;
  bool reviewPromptDone = false;
  RegionalFormats regionalFormats = const RegionalFormats();
  BauAppearance appearance = const BauAppearance();
  HomeLayout homeLayout = const HomeLayout();
  bool muffinCuriositiesEnabled = true;
  int muffinTopics = MuffinTopics.all;
  String? muffinLastContentId;

  /// Giorni tra due copie automatiche.
  int autoBackupDays = 1;

  /// Quante copie automatiche conservare.
  int autoBackupKeep = 7;

  late SharedPreferences _prefs;
  Future<void> _writeQueue = Future.value();
  String? _lastGoodDogs;
  int _saveRevision = 0;
  bool _unreadableArchive = false;
  int _contactRevision = 0;
  Future<void> _notificationQueue = Future.value();
  Future<bool>? _autoBackupWork;

  Future<T> _serialWrite<T>(Future<T> Function() action) {
    final result = _writeQueue.then((_) => action());
    _writeQueue = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return result;
  }

  Future<void> _writeString(String key, String value) async {
    if (!await _prefs.setString(key, value)) {
      throw StateError(l10n.msgImpossibileCompletareIlSalvataggioRiprova);
    }
  }

  Future<void> _writePreference(String key, Object? value) async {
    final ok = switch (value) {
      null => await _prefs.remove(key),
      String v => await _prefs.setString(key, v),
      bool v => await _prefs.setBool(key, v),
      int v => await _prefs.setInt(key, v),
      _ => throw ArgumentError('Unsupported preference type'),
    };
    if (!ok) {
      throw StateError(l10n.msgImpossibileCompletareIlSalvataggioRiprova);
    }
  }

  Future<void> _persistSettings(Map<String, Object> values) =>
      _serialWrite(() async {
        final previous = {for (final key in values.keys) key: _prefs.get(key)};
        try {
          for (final e in values.entries) {
            await _writePreference(e.key, e.value);
          }
        } catch (_) {
          for (final e in previous.entries) {
            try {
              await _writePreference(e.key, e.value);
            } catch (_) {}
          }
          rethrow;
        }
      });

  static const _secure = FlutterSecureStorage();

  static String _keyName(AiProvider p) => '${p.name}_api_key';

  String keyFor(AiProvider p) => apiKeys[p] ?? '';

  String get activeKey => keyFor(provider);

  /// Modelli personalizzati per provider; vuoto = elenco predefinito.
  final Map<AiProvider, List<String>> aiModels = {};

  /// Endpoint del provider "Altro provider OpenAI" (es. https://host/v1).
  String customBaseUrl = '';

  Future<void> setCustomBaseUrl(String url) async {
    final value = url.trim();
    if (_loadedPrefs) await _persistSettings({_aiBaseUrlKey: value});
    customBaseUrl = value;
    notifyListeners();
  }

  List<String> modelsFor(AiProvider p) {
    final custom = aiModels[p];
    if (custom != null && custom.isNotEmpty) return custom;
    return GeminiService.freeModels[p] ?? const [];
  }

  Future<void> setAiModels(AiProvider p, List<String> list) async {
    final clean = <String>[
      for (final m in list)
        if (m.trim().isNotEmpty) m.trim(),
    ];
    final old = aiModels[p];
    if (clean.isEmpty) {
      aiModels.remove(p);
    } else {
      aiModels[p] = clean;
    }
    try {
      await _persistAiModels();
    } catch (_) {
      if (old == null) {
        aiModels.remove(p);
      } else {
        aiModels[p] = old;
      }
      rethrow;
    }
    notifyListeners();
  }

  bool _loadedPrefs = false;

  Future<void> _persistAiModels() async {
    if (!_loadedPrefs) return;
    await _persistSettings({
      _aiModelsKey: jsonEncode({
        for (final e in aiModels.entries) e.key.name: e.value,
      }),
    });
  }

  Future<void> setProvider(AiProvider p) async {
    await _persistSettings({_providerKey: p.name});
    provider = p;
    notifyListeners();
  }

  Future<void> setApiKey(AiProvider p, String k) async {
    final v = k.trim();
    await _secure.write(key: _keyName(p), value: v);
    if (v.isEmpty) {
      apiKeys.remove(p);
    } else {
      apiKeys[p] = v;
    }
    notifyListeners();
  }

  /// Legge la chiave dallo storage cifrato; migra eventuali chiavi salvate in chiaro.
  Future<String> _readKey(String name) async {
    try {
      final v = await _secure.read(key: name);
      if (v != null && v.isNotEmpty) return v;
      final old = _prefs.getString(name);
      if (old != null && old.isNotEmpty) {
        await _secure.write(key: name, value: old);
        await _prefs.remove(name);
        return old;
      }
    } catch (_) {
      return _prefs.getString(name) ?? '';
    }
    return '';
  }

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    _loadedPrefs = true;
    final keys = await Future.wait([
      for (final p in AiProvider.values) _readKey(_keyName(p)),
    ]);
    for (var i = 0; i < AiProvider.values.length; i++) {
      apiKeys[AiProvider.values[i]] = keys[i];
    }
    customBaseUrl = _prefs.getString(_aiBaseUrlKey) ?? '';
    aiModels.clear();
    try {
      final rawModels = _prefs.getString(_aiModelsKey);
      if (rawModels != null) {
        for (final e in (jsonDecode(rawModels) as Map).entries) {
          final p = AiProvider.values.where((x) => x.name == e.key).firstOrNull;
          if (p == null || e.value is! List) continue;
          final list = (e.value as List)
              .map((x) => x.toString())
              .where((x) => x.trim().isNotEmpty)
              .toList();
          if (list.isNotEmpty) aiModels[p] = list;
        }
      }
    } catch (_) {}
    provider =
        AiProvider.values
            .where((p) => p.name == _prefs.getString(_providerKey))
            .firstOrNull ??
        AiProvider.gemini;
    try {
      pdfSections =
          PdfSection.fromNames(
            jsonDecode(_prefs.getString(_pdfSectionsKey) ?? 'null'),
          ) ??
          PdfSection.all;
    } catch (_) {
      pdfSections = PdfSection.all;
    }
    final raw = _prefs.getString(_key);
    final bak = _prefs.getString('${_key}_bak');
    List<Dog>? partial;
    for (final src in [raw, bak]) {
      if (src == null) continue;
      try {
        final decoded = jsonDecode(src) as List;
        final parsed = decoded.map((e) => Dog.fromJson(e)).toList();
        partial ??= parsed;
        // Non promuovere una copia nella quale il parser tollerante ha perso voci.
        for (var i = 0; i < decoded.length; i++) {
          final entries = decoded[i]['entries'];
          final journal = decoded[i]['journal'];
          final sitter = decoded[i]['petSitter'];
          if ((entries is List && entries.length != parsed[i].entries.length) ||
              (journal != null &&
                  (journal is! List ||
                      journal.length != parsed[i].journal.length)) ||
              (sitter != null && PetSitterPlan.fromJson(sitter) == null)) {
            throw const FormatException('Incomplete archive');
          }
        }
        dogs = parsed;
        _lastGoodDogs = src;
        break;
      } catch (_) {}
    }
    _unreadableArchive = (raw != null || bak != null) && _lastGoodDogs == null;
    if (_unreadableArchive && partial != null) dogs = partial;
    lastBackup = DateTime.tryParse(_prefs.getString(_lastBackupKey) ?? '');
    try {
      final rawC = _prefs.getString(_contactsKey);
      if (rawC != null) {
        usefulContacts = (jsonDecode(rawC) as List)
            .whereType<Map>()
            .map((e) => UsefulContact.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
    } catch (_) {}
    lastAutoBackup = DateTime.tryParse(_prefs.getString(_autoBackupKey) ?? '');
    autoBackupEnabled = _prefs.getBool(_autoBackupEnabledKey) ?? true;
    autoBackupDir = _prefs.getString(_autoBackupDirKey) ?? '';
    autoBackupDays = _prefs.getInt(_autoBackupDaysKey) ?? 1;
    try {
      regionalFormats = RegionalFormats.fromJson(
        jsonDecode(_prefs.getString(_regionalKey) ?? '{}') as Map,
      );
    } catch (_) {
      regionalFormats = const RegionalFormats();
    }
    muffinLastContentId = _prefs.getString(_muffinLastKey);
    muffinCuriositiesEnabled = _prefs.getBool(_muffinEnabledKey) ?? true;
    muffinTopics =
        (_prefs.getInt(_muffinTopicsKey) ?? MuffinTopics.all) &
        MuffinTopics.all;
    RegionalFormats.current = regionalFormats;
    try {
      appearance = BauAppearance.fromJson(
        jsonDecode(_prefs.getString(_appearanceKey) ?? '{}'),
      );
    } catch (_) {
      appearance = const BauAppearance();
    }
    try {
      homeLayout = HomeLayout.fromJson(
        jsonDecode(_prefs.getString(_homeLayoutKey) ?? '{}'),
      );
    } catch (_) {
      homeLayout = const HomeLayout();
    }
    final savedLanguage = _prefs.getString(_languageKey);
    if (L10n.supported.contains(savedLanguage)) {
      languagePreference = savedLanguage!;
      L10n.apply(languagePreference);
    }
    autoBackupKeep = _prefs.getInt(_autoBackupKeepKey) ?? 7;
    confirmExit = _prefs.getBool(_confirmExitKey) ?? true;
    reviewPromptDone = _prefs.getBool(_reviewPromptDoneKey) ?? false;
    reviewLaunches = (_prefs.getInt(_reviewLaunchesKey) ?? 0) + 1;
    unawaited(
      _prefs.setInt(_reviewLaunchesKey, reviewLaunches).catchError((_) => false),
    );
    wizardCompleted = _prefs.getBool(_wizardDoneKey) ?? false;
    defaultOwnerName = _prefs.getString(_defaultOwnerNameKey) ?? '';
    defaultOwnerPhone = _prefs.getString(_defaultOwnerPhoneKey) ?? '';
    defaultVetName = _prefs.getString(_defaultVetNameKey) ?? '';
    defaultVetPhone = _prefs.getString(_defaultVetPhoneKey) ?? '';
    defaultVetMobile = _prefs.getString(_defaultVetMobileKey) ?? '';
    defaultVetAddress = _prefs.getString(_defaultVetAddressKey) ?? '';
    // Il servizio notifiche viene inizializzato dopo load(), da main().
    // Copia di sicurezza giornaliera in background, non blocca l'avvio.
    unawaited(autoBackupIfDue());
  }

  /// iOS non ha il selettore di cartelle né il canale SAF: le copie
  /// automatiche restano nei Documenti dell'app, visibili in File.
  bool get _isIOS => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  /// Cartella privata dell'app per le copie automatiche.
  Future<Directory> _privateAutoDir() async {
    final dir = await getApplicationDocumentsDirectory();
    final auto = Directory(p.join(dir.path, 'baubook_auto'));
    if (!await auto.exists()) await auto.create(recursive: true);
    return auto;
  }

  /// Cartella in cui finiscono le copie automatiche, in forma leggibile.
  String get autoBackupDirLabel {
    if (_isIOS && autoBackupDir.startsWith('ios-bookmark:')) {
      final split = autoBackupDir.indexOf('|');
      return split < 0 ? l10n.cloudFolder : autoBackupDir.substring(split + 1);
    }
    if (_isIOS) return l10n.msgFileSulMioIPhoneBauBookBaubookAuto;
    final dir = autoBackupDir;
    if (dir.isEmpty) return l10n.msgCartellaPrivataDellApp;
    if (dir.startsWith('content://') || dir.startsWith('file://')) {
      try {
        final segments = Uri.parse(dir).pathSegments;
        var name = segments.isEmpty ? '' : Uri.decodeComponent(segments.last);
        name = name
            .replaceFirst('primary:', '')
            .replaceFirst(RegExp(r'^/+'), '');
        if (name.isNotEmpty) return name;
      } catch (_) {}
    }
    return l10n.msgCartellaScelta;
  }

  /// "Ogni settimana · 7 copie".
  String get autoBackupSummary {
    final days = autoBackupDays;
    final every = switch (days) {
      1 => l10n.msgOgniGiorno,
      7 => l10n.msgOgniSettimana,
      14 => l10n.msgOgni2Settimane,
      30 => l10n.msgOgniMese,
      _ => l10n.repeatEveryDays(days),
    };
    return '$every · ${l10n.backupCopies(autoBackupKeep)}';
  }

  /// Salva e applica subito la lingua; [L10n.system] segue il dispositivo.
  Future<void> setLanguage(String pref) async {
    final value = L10n.supported.contains(pref) ? pref : L10n.system;
    await _persistSettings({_languageKey: value});
    languagePreference = value;
    L10n.apply(value);
    notifyListeners();
    unawaited(refreshNotifications());
  }

  Future<void> setConfirmExit(bool enabled) async {
    await _persistSettings({_confirmExitKey: enabled});
    confirmExit = enabled;
    notifyListeners();
  }

  /// Vero quando l'app è stata usata abbastanza volte per chiedere una recensione.
  bool get reviewPromptDue =>
      !reviewPromptDone &&
      reviewLaunches >= reviewPromptAfterUses &&
      wizardCompleted &&
      !wizardInProgress &&
      dogs.isNotEmpty;

  Future<void> markReviewPromptDone() async {
    reviewPromptDone = true;
    notifyListeners();
    try {
      await _persistSettings({_reviewPromptDoneKey: true});
    } catch (_) {}
  }

  /// Best effort: a failed educational-history write must not affect the Home.
  void rememberMuffinContent(String id) {
    if (muffinLastContentId == id) return;
    muffinLastContentId = id;
    if (_loadedPrefs) {
      unawaited(
        _serialWrite(() async {
          try {
            await _prefs.setString(_muffinLastKey, id);
          } catch (_) {}
        }),
      );
    }
  }

  Future<void> setMuffinPreferences(bool enabled, int topics) async {
    final mask = topics & MuffinTopics.all;
    await _persistSettings({
      _muffinEnabledKey: enabled,
      _muffinTopicsKey: mask,
    });
    muffinCuriositiesEnabled = enabled;
    muffinTopics = mask;
    notifyListeners();
  }

  Future<void> setRegionalFormats(RegionalFormats value) async {
    await _persistSettings({_regionalKey: jsonEncode(value.toJson())});
    regionalFormats = value;
    RegionalFormats.current = value;
    notifyListeners();
  }

  Future<void> setAppearance(BauAppearance value) async {
    if (!value.withinWallpaperBudget) {
      throw StateError(l10n.appearanceWallpaperLimit);
    }
    final verified = BauAppearance.fromJson(value.toJson());
    await _persistSettings({_appearanceKey: jsonEncode(verified.toJson())});
    appearance = verified;
    notifyListeners();
  }

  Future<void> setHomeLayout(HomeLayout value) async {
    final verified = HomeLayout.fromJson(value.toJson());
    await _persistSettings({_homeLayoutKey: jsonEncode(verified.toJson())});
    homeLayout = verified;
    notifyListeners();
  }

  void updateSystemLanguage() {
    if (languagePreference != L10n.system) return;
    final oldCode = L10n.code;
    L10n.apply(L10n.system);
    if (oldCode == L10n.code) return;
    notifyListeners();
    unawaited(refreshNotifications());
  }

  Future<void> setPdfSections(Set<PdfSection> sections) async {
    final selection = Set<PdfSection>.unmodifiable(sections);
    await _persistSettings({
      _pdfSectionsKey: jsonEncode(selection.map((s) => s.name).toList()),
    });
    pdfSections = selection;
    notifyListeners();
  }

  /// Salva le preferenze della copia automatica.
  Future<void> setAutoBackup({
    bool? enabled,
    String? dir,
    int? days,
    int? keep,
  }) async {
    await _persistSettings({
      _autoBackupEnabledKey: ?enabled,
      _autoBackupDirKey: ?dir,
      _autoBackupDaysKey: ?days,
      _autoBackupKeepKey: ?keep,
    });
    autoBackupEnabled = enabled ?? autoBackupEnabled;
    autoBackupDir = dir ?? autoBackupDir;
    autoBackupDays = days ?? autoBackupDays;
    autoBackupKeep = keep ?? autoBackupKeep;
    notifyListeners();
  }

  /// Copia automatica del libretto nella cartella scelta, ogni
  /// [autoBackupDays] giorni e con le ultime [autoBackupKeep] conservate.
  /// Restituisce true se la copia è stata scritta.
  Future<bool> autoBackupIfDue({bool force = false}) {
    final active = _autoBackupWork;
    if (active != null) {
      return force ? active.then((_) => autoBackupIfDue(force: true)) : active;
    }
    final work = _autoBackupIfDue(force: force);
    _autoBackupWork = work;
    unawaited(work.whenComplete(() => _autoBackupWork = null));
    return work;
  }

  Future<bool> _autoBackupIfDue({required bool force}) async {
    if (!_loadedPrefs || _unreadableArchive || kIsWeb || dogs.isEmpty) {
      return false;
    }
    if (!force && !autoBackupEnabled) return false;
    final every = autoBackupDays < 1 ? 1 : autoBackupDays;
    final last = lastAutoBackup;
    if (!force &&
        last != null &&
        DateTime.now().difference(last) < Duration(days: every)) {
      return false;
    }
    try {
      final bytes = await createBackupBytes();
      final n = DateTime.now();
      String two(int v) => v.toString().padLeft(2, '0');
      final name =
          'baubook_auto_${n.year}${two(n.month)}${two(n.day)}_${two(n.hour)}${two(n.minute)}${two(n.second)}_${n.microsecondsSinceEpoch}.json';
      if (_isIOS && autoBackupDir.startsWith('ios-bookmark:')) {
        await _iosBackupChannel.invokeMethod<void>('write', {
          'bookmark': autoBackupDir
              .substring('ios-bookmark:'.length)
              .split('|')
              .first,
          'name': name,
          'bytes': bytes,
          'keep': autoBackupKeep,
        });
      } else if (!_isIOS && autoBackupDir.startsWith('content://')) {
        // Canale nativo Android (Storage Access Framework).
        await _safChannel.invokeMethod<void>('write', {
          'treeUri': autoBackupDir,
          'name': name,
          'bytes': bytes,
          'keep': autoBackupKeep,
        });
      } else {
        final Directory target;
        if (autoBackupDir.isEmpty || _isIOS) {
          // Su iOS qualunque percorso scelto su un altro telefono viene
          // ignorato: i Documenti dell'app sono l'unica destinazione valida.
          target = await _privateAutoDir();
        } else if (autoBackupDir.startsWith('file://')) {
          target = Directory(Uri.parse(autoBackupDir).toFilePath());
          if (!await target.exists()) await target.create(recursive: true);
        } else {
          target = Directory(autoBackupDir);
          if (!await target.exists()) await target.create(recursive: true);
        }
        final destination = p.join(target.path, name);
        final temporary = File('$destination.tmp');
        try {
          await temporary.writeAsBytes(bytes, flush: true);
          await temporary.rename(destination);
        } finally {
          if (await temporary.exists()) await temporary.delete();
        }
        await _pruneAutoBackups(target);
      }
      await _persistSettings({_autoBackupKey: n.toIso8601String()});
      lastAutoBackup = n;
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _pruneAutoBackups(Directory dir) async {
    try {
      final files =
          (await dir.list().toList())
              .whereType<File>()
              .where(
                (f) =>
                    RegExp(r'^baubook_auto_\d{8}_(?:\d{4}|\d{6}_\d+)\.json$')
                        .hasMatch(p.basename(f.path)),
              )
              .toList()
            ..sort((a, b) => b.path.compareTo(a.path));
      for (final f in files.skip(autoBackupKeep < 1 ? 1 : autoBackupKeep)) {
        await f.delete();
      }
    } catch (_) {}
  }

  Future<void> markBackup() async {
    final now = DateTime.now();
    await _persistSettings({_lastBackupKey: now.toIso8601String()});
    lastBackup = now;
    notifyListeners();
  }

  Future<void> completeWizard() async {
    await _persistSettings({_wizardDoneKey: true});
    wizardInProgress = false;
    wizardCompleted = true;
    notifyListeners();
  }

  Future<void> setDefaults({
    String? ownerName,
    String? ownerPhone,
    String? vetName,
    String? vetPhone,
    String? vetMobile,
    String? vetAddress,
  }) async {
    await _persistSettings({
      _defaultOwnerNameKey: ?ownerName,
      _defaultOwnerPhoneKey: ?ownerPhone,
      _defaultVetNameKey: ?vetName,
      _defaultVetPhoneKey: ?vetPhone,
      _defaultVetMobileKey: ?vetMobile,
      _defaultVetAddressKey: ?vetAddress,
    });
    defaultOwnerName = ownerName ?? defaultOwnerName;
    defaultOwnerPhone = ownerPhone ?? defaultOwnerPhone;
    defaultVetName = vetName ?? defaultVetName;
    defaultVetPhone = vetPhone ?? defaultVetPhone;
    defaultVetMobile = vetMobile ?? defaultVetMobile;
    defaultVetAddress = vetAddress ?? defaultVetAddress;
    notifyListeners();
  }

  /// Promemoria se non c'è mai stato un backup o l'ultimo è vecchio di più di 14 giorni.
  bool get backupDue =>
      dogs.isNotEmpty &&
      (lastBackup == null ||
          calendarDaysBetween(lastBackup!, DateTime.now()) >= 14);

  Future<void> _persistDogs(String data, {bool restoring = false}) async {
    if (_unreadableArchive && !restoring) {
      throw BackupException(l10n.msgIlFileEDanneggiatoOIncompletoJSON);
    }
    final previous = _lastGoodDogs;
    if (previous != null) await _writeString('${_key}_bak', previous);
    // SharedPreferences aggiorna anche la cache in caso di esito false.
    try {
      await _writeString(_key, data);
    } catch (_) {
      try {
        if (previous != null) {
          await _writeString(_key, previous);
        } else if (!_unreadableArchive) {
          await _prefs.remove(_key);
        }
      } catch (_) {}
      rethrow;
    }
    _lastGoodDogs = data;
    _unreadableArchive = false;
  }

  Future<void> _save() async {
    final revision = ++_saveRevision;
    try {
      final data = jsonEncode(dogs.map((d) => d.toJson()).toList());
      await _serialWrite(() => _persistDogs(data));
      for (final sync in _familySync) {
        sync.localSaved();
      }
      notifyListeners();
      unawaited(autoBackupIfDue());
    } catch (_) {
      await _writeQueue;
      if (revision == _saveRevision && !_unreadableArchive) {
        final raw = _lastGoodDogs;
        final saved = raw == null
            ? <Dog>[]
            : (jsonDecode(raw) as List).map((e) => Dog.fromJson(e)).toList();
        // Mantieni l'identità di animali e voci già aperti nelle schermate.
        for (final d in saved) {
          final live = dogs.where((x) => x.id == d.id).firstOrNull;
          if (live != null) live.restoreFrom(d);
        }
        dogs = [
          for (final d in saved)
            dogs.where((x) => x.id == d.id).firstOrNull ?? d,
        ];
        notifyListeners();
      }
      rethrow;
    }
  }

  Future<void> _saveContacts() async {
    final revision = ++_contactRevision;
    final data = jsonEncode(usefulContacts.map((c) => c.toJson()).toList());
    await _serialWrite(() async {
      final previous = _prefs.getString(_contactsKey);
      try {
        await _writeString(_contactsKey, data);
      } catch (_) {
        if (previous != null) {
          try {
            await _writeString(_contactsKey, previous);
          } catch (_) {}
        }
        if (revision == _contactRevision) {
          usefulContacts = previous == null
              ? []
              : (jsonDecode(previous) as List)
                    .map(
                      (e) =>
                          UsefulContact.fromJson(Map<String, dynamic>.from(e)),
                    )
                    .toList();
          notifyListeners();
        }
        rethrow;
      }
    });
    notifyListeners();
  }

  Future<void> addContact(UsefulContact c) async {
    final i = usefulContacts.indexWhere((old) => old.id == c.id);
    if (i < 0) {
      usefulContacts.add(c);
    } else {
      usefulContacts[i] = c;
    }
    await _saveContacts();
  }

  Future<void> updateContact(UsefulContact c) async {
    final i = usefulContacts.indexWhere((x) => x.id == c.id);
    if (i >= 0) usefulContacts[i] = c;
    await _saveContacts();
  }

  Future<void> deleteContact(String id) async {
    usefulContacts.removeWhere((x) => x.id == id);
    await _saveContacts();
  }

  String newId() => newRecordId();

  /// Nome del file di backup, con la data di oggi.
  String get backupFileName {
    final n = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return 'baubook_${n.year}${two(n.month)}${two(n.day)}.json';
  }

  /// Contenuto del backup: dati + foto e allegati (anche quelli nel browser).
  Future<Map<String, dynamic>> _backupData({
    required bool includeApiKeys,
  }) async {
    final snapshot = dogs.map((d) => Dog.fromJson(d.toJson())).toList();
    final contacts = usefulContacts.map((c) => c.toJson()).toList();
    final files = <String, String>{};
    // Keep v1 compatibility: each embedded file must have a distinct basename.
    // Rewrite references only in the snapshot, never in the live archive.
    final names = <String, String>{};
    final used = <String>{};
    Future<String?> add(String? path) async {
      if (path == null || path.isEmpty) return path;
      if (names.containsKey(path)) return names[path];
      final basename = appFileDisplayName(path);
      var name = basename;
      while (!used.add(name.toLowerCase())) {
        name = '${newId()}${p.extension(basename)}';
      }
      // I percorsi virtuali del web non esistono su Android: usa il basename.
      final reference = !isWebFilePath(path) && name == basename ? path : name;
      names[path] = reference;
      try {
        final bytes = await readAppFileBytes(path);
        if (bytes != null) files[name] = base64Encode(bytes);
      } catch (_) {}
      return reference;
    }

    for (final d in snapshot) {
      d.photoPath = await add(d.photoPath);
      for (final e in d.entries) {
        final attachments = [
          for (final path in e.attachments) (await add(path))!,
        ];
        e.path = attachments.firstOrNull;
        e.extraPaths = attachments.skip(1).toList();
      }
    }
    // Le chiavi API viaggiano cifrate (AES-GCM); i modelli personalizzati
    // sono semplici elenchi di ID e vanno in chiaro.
    final keys = {
      for (final e in apiKeys.entries)
        if (includeApiKeys && e.value.isNotEmpty) e.key.name: e.value,
    };
    return {
      'app': 'baubook',
      'version': 1,
      'dogs': snapshot.map((d) => d.toJson()).toList(),
      'contacts': contacts,
      'preferences': {
        'provider': provider.name,
        'pdfSections': pdfSections.map((s) => s.name).toList(),
        'autoBackupEnabled': autoBackupEnabled,
        'autoBackupDays': autoBackupDays,
        'autoBackupKeep': autoBackupKeep,
        'regionalFormats': regionalFormats.toJson(),
        'appearance': appearance.toJson(),
        'homeLayout': homeLayout.toJson(),
      },
      'defaults': {
        'ownerName': defaultOwnerName,
        'ownerPhone': defaultOwnerPhone,
        'vetName': defaultVetName,
        'vetPhone': defaultVetPhone,
        'vetMobile': defaultVetMobile,
        'vetAddress': defaultVetAddress,
      },
      'files': files,
      'ai': {
        if (customBaseUrl.isNotEmpty) 'baseUrl': customBaseUrl,
        if (keys.isNotEmpty) 'keys': await AiBackupCrypto.encrypt(keys),
        if (aiModels.isNotEmpty)
          'models': {for (final e in aiModels.entries) e.key.name: e.value},
      },
    };
  }

  /// Backup in memoria: funziona su tutte le piattaforme, browser incluso.
  /// Con [password] l'intero file viene cifrato (AES-GCM + PBKDF2).
  Future<Uint8List> createBackupBytes({
    String? password,
    bool includeApiKeys = true,
  }) async {
    final protected = password != null && password.isNotEmpty;
    final data = await _backupData(includeApiKeys: protected && includeApiKeys);
    if (protected) {
      final box = await BackupCrypto.encrypt(password, data);
      return Uint8List.fromList(utf8.encode(jsonEncode(box)));
    }
    return Uint8List.fromList(utf8.encode(jsonEncode(data)));
  }

  /// Crea un file di backup pronto da condividere.
  Future<String> createBackupFile() async {
    final name = backupFileName;
    final bytes = await createBackupBytes();
    final dir = await getTemporaryDirectory();
    final out = File(p.join(dir.path, name));
    await out.writeAsBytes(bytes, flush: true);
    return out.path;
  }

  /// Ripristina da un file su disco (piattaforme con file system).
  Future<RestoreResult> restoreBackup(String path) async {
    final bytes = await File(path).readAsBytes();
    return restoreBackupBytes(bytes);
  }

  /// Ripristina da un backup in memoria; sostituisce i dati attuali.
  /// Valida tutto prima di toccare i dati esistenti.
  Future<RestoreResult> restoreBackupBytes(
    Uint8List bytes, {
    String? password,
  }) async {
    // A restored archive is not a delta; require explicit reconciliation.
    pauseFamilySync();
    var data = _decodeBackup(bytes);
    if (data['encrypted'] == true) {
      if (password == null || password.isEmpty) throw BackupPasswordRequired();
      final clear = await BackupCrypto.decrypt(password, data);
      if (clear == null) {
        throw BackupException(l10n.msgPasswordErrataOFileDanneggiato);
      }
      if (clear['app'] != 'baubook' && clear['app'] != 'libretto_digitale') {
        throw BackupException(l10n.msgQuestoFileNonEUnBackupDi);
      }
      data = clear;
    }
    final rawDogs = data['dogs'];
    if (rawDogs is! List) {
      throw BackupException(l10n.msgIlBackupNonContieneNessunAnimaleDa);
    }

    var declaredEntries = 0;
    var skippedSitterPlans = 0;
    final restored = <Dog>[];
    for (final raw in rawDogs) {
      if (raw is! Map) continue;
      final map = Map<String, dynamic>.from(raw);
      declaredEntries += map['entries'] is List
          ? (map['entries'] as List).length
          : 0;
      if (map['journal'] is List) {
        declaredEntries += (map['journal'] as List).length;
      } else if (map['journal'] != null) {
        declaredEntries++;
      }
      if (map['petSitter'] != null &&
          PetSitterPlan.fromJson(map['petSitter']) == null) {
        skippedSitterPlans++;
      }
      try {
        restored.add(Dog.fromJson(map));
      } catch (_) {}
    }
    if (restored.isEmpty && rawDogs.isNotEmpty) {
      throw BackupException(l10n.msgIlBackupNonContieneAnimaliLeggibiliFile);
    }
    final skippedEntries =
        declaredEntries +
        skippedSitterPlans -
        restored.fold<int>(
          0,
          (s, d) => s + d.entries.length + d.journal.length,
        );

    final rawContacts = data['contacts'];
    final restoredContacts = rawContacts is List
        ? rawContacts
              .whereType<Map>()
              .map((e) => UsefulContact.fromJson(Map<String, dynamic>.from(e)))
              .toList()
        : null;
    final defaults = data['defaults'];
    final restoredDefaults = <String, String>{
      if (defaults is Map) ...{
        for (final (source, key) in [
          ('ownerName', _defaultOwnerNameKey),
          ('ownerPhone', _defaultOwnerPhoneKey),
          ('vetName', _defaultVetNameKey),
          ('vetPhone', _defaultVetPhoneKey),
          ('vetMobile', _defaultVetMobileKey),
          ('vetAddress', _defaultVetAddressKey),
        ])
          if (defaults[source] is String) key: defaults[source] as String,
      },
    };
    var skippedFiles = 0;
    Directory? staging;
    // Reject invalid names before writing anything, including unused files.
    final rawFiles = data['files'];
    if (rawFiles != null && rawFiles is! Map) {
      throw BackupException(l10n.msgIlFileNonELeggibileNonSembra);
    }
    final files = (rawFiles as Map?) ?? {};
    for (final key in files.keys) {
      if (key is! String ||
          key.isEmpty ||
          key == '.' ||
          key == '..' ||
          key.contains('/') ||
          key.contains(r'\') ||
          key.contains(':') ||
          key.contains('\u0000')) {
        throw BackupException(l10n.msgIlFileNonELeggibileNonSembra);
      }
    }
    if (kIsWeb) {
      // Nel browser foto e allegati vivono in IndexedDB (percorsi webfile:).
      final stored = <String, String>{};
      for (final entry in files.entries) {
        try {
          final name = entry.key as String;
          final bytes = base64Decode(entry.value as String);
          stored[name] = await saveAppFileBytes(bytes, name);
        } catch (_) {
          skippedFiles++;
        }
      }
      String? fix(String? old) {
        if (old == null) return null;
        final found = stored[appFileDisplayName(old)];
        if (found != null) return found;
        skippedFiles++;
        return null;
      }

      for (final d in restored) {
        d.photoPath = fix(d.photoPath);
        for (final e in d.entries) {
          final attachments = e.attachments
              .map(fix)
              .whereType<String>()
              .toList();
          e.path = attachments.firstOrNull;
          e.extraPaths = attachments.skip(1).toList();
        }
      }
    } else {
      final dir = await getApplicationDocumentsDirectory();
      staging = await dir.createTemp('baubook_restore_');
      final stored = <String, String>{};
      for (final entry in files.entries) {
        try {
          final target = File(p.join(staging.path, entry.key as String));
          await target.writeAsBytes(
            base64Decode(entry.value as String),
            flush: true,
          );
          stored[entry.key] = target.path;
        } catch (_) {
          // Il riferimento mancante viene contato sotto, senza toccare file esistenti.
        }
      }
      final knownPaths = <String>{
        for (final dog in dogs) ...[
          if (dog.photoPath != null) dog.photoPath!,
          for (final e in dog.entries) ...e.attachments,
        ],
      };
      String? fix(String? old) {
        if (old == null) return null;
        final name = p.basename(old.replaceAll(r'\', '/'));
        final found = stored[name];
        if (found != null) return found;
        if (knownPaths.contains(old) && File(old).existsSync()) return old;
        skippedFiles++;
        return null;
      }

      for (final d in restored) {
        d.photoPath = fix(d.photoPath);
        for (final e in d.entries) {
          final attachments = e.attachments
              .map(fix)
              .whereType<String>()
              .toList();
          e.path = attachments.firstOrNull;
          e.extraPaths = attachments.skip(1).toList();
        }
      }
    }

    late List<Dog> previousDogs;
    try {
      final encoded = jsonEncode(restored.map((d) => d.toJson()).toList());
      await _serialWrite(() async {
        previousDogs = List<Dog>.of(dogs);
        final before = <String, String?>{
          for (final key in [
            _key,
            '${_key}_bak',
            if (restoredContacts != null) _contactsKey,
            ...restoredDefaults.keys,
          ])
            key: _prefs.getString(key),
        };
        final lastGood = _lastGoodDogs;
        final wasUnreadable = _unreadableArchive;
        try {
          await _persistDogs(encoded, restoring: true);
          if (restoredContacts != null) {
            await _writeString(
              _contactsKey,
              jsonEncode(restoredContacts.map((c) => c.toJson()).toList()),
            );
          }
          for (final e in restoredDefaults.entries) {
            await _writeString(e.key, e.value);
          }
        } catch (_) {
          // Nessun riferimento agli allegati nuovi viene pubblicato se la scrittura fallisce.
          for (final old in before.entries) {
            try {
              if (old.value == null) {
                await _prefs.remove(old.key);
              } else {
                await _writeString(old.key, old.value!);
              }
            } catch (_) {}
          }
          _lastGoodDogs = lastGood;
          _unreadableArchive = wasUnreadable;
          rethrow;
        }
        dogs = restored;
        if (restoredContacts != null) usefulContacts = restoredContacts;
        defaultOwnerName =
            restoredDefaults[_defaultOwnerNameKey] ?? defaultOwnerName;
        defaultOwnerPhone =
            restoredDefaults[_defaultOwnerPhoneKey] ?? defaultOwnerPhone;
        defaultVetName = restoredDefaults[_defaultVetNameKey] ?? defaultVetName;
        defaultVetPhone =
            restoredDefaults[_defaultVetPhoneKey] ?? defaultVetPhone;
        defaultVetMobile =
            restoredDefaults[_defaultVetMobileKey] ?? defaultVetMobile;
        defaultVetAddress =
            restoredDefaults[_defaultVetAddressKey] ?? defaultVetAddress;
        notifyListeners();
      });
    } catch (_) {
      if (staging != null) {
        try {
          await staging.delete(recursive: true);
        } catch (_) {}
      }
      rethrow;
    }
    // Annulla le vecchie notifiche solo dopo la persistenza riuscita.
    unawaited(
      _queueNotification(() async {
        for (final d in previousDogs) {
          for (final e in d.entries) {
            await Notifications.cancel(e.id);
          }
        }
        for (final d in dogs) {
          for (final e in d.entries) {
            await _schedule(d, e, refresh: false);
          }
        }
        await refreshTherapyNotifications();
      }),
    );
    var restoredKeys = 0;
    var preservedCustomProvider = false;
    var settingsRestoreFailed = false;
    try {
      final result = await _restoreAi(data['ai']);
      restoredKeys = result.$1;
      preservedCustomProvider = result.$2;
      final preferences = data['preferences'];
      if (preferences is Map) {
        final selectedSections = PdfSection.fromNames(
          preferences['pdfSections'],
        );
        if (selectedSections != null) await setPdfSections(selectedSections);
        final restoredProvider = AiProvider.values
            .where((p) => p.name == preferences['provider'])
            .firstOrNull;
        if (restoredProvider != null &&
            !(preservedCustomProvider &&
                restoredProvider == AiProvider.custom)) {
          await setProvider(restoredProvider);
        }
        if (preferences['regionalFormats'] is Map) {
          await setRegionalFormats(
            RegionalFormats.fromJson(preferences['regionalFormats'] as Map),
          );
        }
        if (preferences['appearance'] is Map) {
          await setAppearance(
            BauAppearance.fromJson(preferences['appearance']),
          );
        }
        if (preferences['homeLayout'] is Map) {
          await setHomeLayout(HomeLayout.fromJson(preferences['homeLayout']));
        }
        int? positive(dynamic n) => n is int && n > 0 ? n : null;
        await setAutoBackup(
          enabled: preferences['autoBackupEnabled'] is bool
              ? preferences['autoBackupEnabled'] as bool
              : null,
          days: positive(preferences['autoBackupDays']),
          keep: positive(preferences['autoBackupKeep']),
        );
      }
    } catch (_) {
      settingsRestoreFailed = true;
    }
    // I dati appena ripristinati vengono da un backup: niente promemoria "Fai un backup".
    try {
      await markBackup();
    } catch (_) {
      settingsRestoreFailed = true;
    }

    return RestoreResult(
      dogs.length,
      skippedEntries: skippedEntries,
      skippedFiles: skippedFiles,
      restoredKeys: restoredKeys,
      preservedCustomProvider: preservedCustomProvider,
      settingsRestoreFailed: settingsRestoreFailed,
    );
  }

  /// Ripristina i modelli personalizzati e le chiavi API cifrate del backup.
  /// Best effort: se il blocco manca o non si decifra, i dati restano validi.
  Future<(int, bool)> _restoreAi(dynamic raw) async {
    if (raw is! Map) return (0, false);
    final baseUrl = raw['baseUrl'];
    final incomingUrl = baseUrl is String ? baseUrl.trim() : '';
    final uri = Uri.tryParse(incomingUrl);
    final validUrl =
        uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty &&
        uri.userInfo.isEmpty;
    final preserveCustom =
        keyFor(AiProvider.custom).isNotEmpty && incomingUrl != customBaseUrl;
    if (validUrl && !preserveCustom) {
      await setCustomBaseUrl(incomingUrl);
    }
    final models = raw['models'];
    if (models is Map) {
      aiModels.clear();
      for (final e in models.entries) {
        final p = AiProvider.values.where((x) => x.name == e.key).firstOrNull;
        if (p == null || e.value is! List) continue;
        final list = (e.value as List)
            .map((x) => x.toString().trim())
            .where((x) => x.isNotEmpty)
            .toList();
        if (list.isNotEmpty) aiModels[p] = list;
      }
      await _persistAiModels();
    }

    var restored = 0;
    final keys = raw['keys'];
    if (keys is Map) {
      final clear = await AiBackupCrypto.decrypt(keys);
      if (clear != null) {
        for (final e in clear.entries) {
          final p = AiProvider.values.where((x) => x.name == e.key).firstOrNull;
          final v = e.value;
          if (p == null || v is! String || v.isEmpty) continue;
          if (p == AiProvider.custom && (preserveCustom || !validUrl)) continue;
          await setApiKey(p, v);
          restored++;
        }
      }
    }
    notifyListeners();
    return (restored, preserveCustom);
  }

  /// Decodifica e valida il file, con messaggi che dicono cosa non va.
  Map<String, dynamic> _decodeBackup(Uint8List bytes) {
    if (bytes.isEmpty) throw BackupException(l10n.msgIlFileEVuoto);
    String text;
    try {
      text = utf8.decode(bytes);
    } catch (_) {
      throw BackupException(l10n.msgIlFileNonELeggibileNonSembra);
    }
    dynamic data;
    try {
      data = jsonDecode(text);
    } on FormatException {
      throw BackupException(l10n.msgIlFileEDanneggiatoOIncompletoJSON);
    }
    if (data is! Map ||
        (data['app'] != 'baubook' && data['app'] != 'libretto_digitale')) {
      throw BackupException(l10n.msgQuestoFileNonEUnBackupDi);
    }
    return Map<String, dynamic>.from(data);
  }

  Future<void> saveDog(Dog dog) async {
    final existing = dogs.where((d) => d.id == dog.id).firstOrNull;
    if (existing == null) {
      dogs.add(dog);
    } else if (!identical(existing, dog)) {
      existing.restoreFrom(dog);
    }
    await _save();
  }

  Future<void> setContactsForAll({
    (String, String)? owner,
    (String, String, String)? vet,
    String? vetAddress,
  }) async {
    for (final dog in dogs) {
      if (owner != null) {
        dog.ownerName = owner.$1;
        dog.ownerPhone = owner.$2;
      }
      if (vet != null) {
        dog.vetName = vet.$1;
        dog.vetPhone = vet.$2;
        dog.vetMobile = vet.$3;
        if (vetAddress != null) dog.vetAddress = vetAddress;
      }
    }
    await _save();
  }

  Future<void> setOwnerForAll(String name, String phone) async {
    for (final d in dogs) {
      d.ownerName = name;
      d.ownerPhone = phone;
    }
    await _save();
  }

  Future<void> setVetForAll(
    String name,
    String phone,
    String mobile, {
    String? address,
  }) async {
    for (final d in dogs) {
      d.vetName = name;
      d.vetPhone = phone;
      d.vetMobile = mobile;
      if (address != null) d.vetAddress = address;
    }
    await _save();
  }

  Future<void> deleteDog(Dog dog) async {
    dogs.removeWhere((d) => d.id == dog.id);
    await _save();
    await _queueNotification(() async {
      for (final e in dog.entries) {
        await Notifications.cancel(e.id);
      }
      await refreshTherapyNotifications();
    });
  }

  Future<void> savePetSitter(String animalId, PetSitterPlan plan) async {
    final dog = dogs.where((d) => d.id == animalId).firstOrNull;
    if (dog == null || !plan.isValid) {
      throw StateError('Invalid pet sitter plan');
    }
    dog.petSitter = plan;
    await _save();
  }

  /// Journal mutations use the same serialized persistence and rollback as
  /// health records, without scheduling notifications or modifying entries.
  Future<void> saveJournal(String animalId, JournalRecord record) async {
    final dog = dogs.where((d) => d.id == animalId).firstOrNull;
    if (dog == null || !record.isValid) {
      throw StateError('Invalid journal record');
    }
    final index = dog.journal.indexWhere((entry) => entry.id == record.id);
    if (index < 0) {
      dog.journal.add(record);
    } else {
      dog.journal[index] = record;
    }
    await _save();
  }

  Future<void> deleteJournal(String animalId, String recordId) async {
    final dog = dogs.where((d) => d.id == animalId).firstOrNull;
    if (dog == null) return;
    dog.journal.removeWhere((entry) => entry.id == recordId);
    await _save();
  }

  Future<void> saveEntry(Dog dog, Entry entry) async {
    final target = dogs.where((d) => d.id == dog.id).firstOrNull ?? dog;
    final existing = target.entries.where((e) => e.id == entry.id).firstOrNull;
    if (existing == null) {
      target.entries.add(entry);
    } else if (!identical(existing, entry)) {
      existing.restoreFrom(entry);
    }
    final saved = existing ?? entry;
    if (saved.renewed) {
      saved.nextDate = null;
      saved.nextDateExplicit = true;
    } else if (!saved.nextDateExplicit) {
      _fillNextDate(saved);
    }
    await _save();
    unawaited(_queueNotification(() => _schedule(target, saved)));
  }

  /// Se la voce è ricorrente e non ha una prossima scadenza, la calcola dal
  /// tipo: vaccino 12 mesi, sverminazione 3, antiparassitario dal formato.
  void _fillNextDate(Entry e) {
    if (e.nextDate != null || e.type == EntryType.visit) return;
    final months = entryRepeatMonths(e);
    if (months != null) e.nextDate = addMonths(e.date, months);
  }

  /// Registra un nuovo evento ricorrente e chiude il richiamo precedente.
  /// Un unico salvataggio rende atomica la modifica; nessun costo, allegato
  /// o nota della singola somministrazione viene copiato nel nuovo record.
  Future<DateTime?> advanceEntry(
    Dog dog,
    Entry e, {
    DateTime? administeredOn,
  }) async {
    final owner = dogs.where((d) => d.id == dog.id).firstOrNull;
    final old = owner?.entries.where((x) => x.id == e.id).firstOrNull;
    if (owner == null || old == null || old.renewed) return null;
    if (!const [
      EntryType.vaccine,
      EntryType.parasite,
      EntryType.deworming,
    ].contains(old.type)) {
      return null;
    }
    final months = entryRepeatMonths(old);
    if (months == null) return null;
    final now = administeredOn ?? DateTime.now();
    final date = DateTime(now.year, now.month, now.day);
    if (calendarDaysBetween(old.date, date) < 0) return null;
    final next = addMonths(date, months);
    final fresh = Entry(
      id: newId(),
      type: old.type,
      date: date,
      title: old.title,
      titleIsPreset: old.titleIsPreset,
      kind: old.kind,
      dosage: old.dosage,
      repeatMonths: old.repeatMonths,
      nextDate: next,
      nextDateExplicit: true,
      costCurrency: old.costCurrency,
    );
    final snapshot = Entry.fromJson(old.toJson());
    old.previousNextDate = old.nextDate;
    old.nextDate = null;
    old.nextDateExplicit = true;
    old.renewedById = fresh.id;
    owner.entries.add(fresh);
    try {
      await _save();
    } catch (_) {
      // _save ripristina l'archivio persistito; proteggi anche il caso in cui
      // la voce non sia più la stessa istanza in memoria.
      if (old.renewedById == fresh.id) {
        old.restoreFrom(snapshot);
        owner.entries.removeWhere((x) => x.id == fresh.id);
        notifyListeners();
      }
      rethrow;
    }
    unawaited(
      _queueNotification(() async {
        await Notifications.cancel(old.id);
        await _schedule(owner, fresh);
      }),
    );
    return next;
  }

  /// Applica modifiche proposte dall'assistente a una voce esistente.
  Future<void> updateEntry(Dog dog, Entry e, Map<String, dynamic> patch) async {
    final date = patch['date'];
    if (date is DateTime) e.date = date;
    final next = patch['nextDate'];
    if (next is DateTime && !e.renewed) e.nextDate = next;
    if (patch.containsKey('nextDate') && next == null) e.nextDate = null;
    final end = patch['endDate'];
    if (end is DateTime) e.endDate = end;
    if (patch.containsKey('endDate') && end == null) e.endDate = null;
    final title = patch['title'];
    if (title is String && title.isNotEmpty && title != e.title) {
      e.title = title;
      e.titleIsPreset = false;
    }
    final dosage = patch['dosage'];
    if (dosage is String && dosage.isNotEmpty) e.dosage = dosage;
    final notes = patch['notes'];
    if (notes is String && notes.isNotEmpty) e.notes = notes;
    final value = patch['value'];
    if (value is num) e.value = value.toDouble();
    await _save();
    unawaited(_queueNotification(() => _schedule(dog, e)));
  }

  Future<void> saveEntryForAll(
    Entry template, {
    Iterable<Dog>? dogsList,
  }) async {
    final added = <(Dog, Entry)>[];
    for (final dog in dogsList ?? dogs) {
      final e = Entry(
        id: '${template.id}:${dog.id}',
        type: template.type,
        date: template.date,
        title: template.title,
        titleIsPreset: template.titleIsPreset,
        value: template.value,
        nextDate: template.nextDate,
        endDate: template.endDate,
        dosage: template.dosage,
        kind: template.kind,
        notes: template.notes,
        cost: template.cost,
        costCurrency: template.costCurrency,
        path: template.path,
        extraPaths: template.extraPaths,
        excludeFromPdf: template.excludeFromPdf,
        reminders: template.reminders,
      );
      e.nextDateExplicit = template.nextDateExplicit;
      e.repeatMonths = template.repeatMonths;
      if (!e.nextDateExplicit) _fillNextDate(e);
      final i = dog.entries.indexWhere((old) => old.id == e.id);
      if (i < 0) {
        dog.entries.add(e);
      } else {
        dog.entries[i] = e;
      }
      added.add((dog, e));
    }
    await _save();
    unawaited(
      _queueNotification(() async {
        for (final (dog, entry) in added) {
          await _schedule(dog, entry, refresh: false);
        }
        await refreshTherapyNotifications();
      }),
    );
  }

  Future<void> deleteEntry(Dog dog, Entry entry) async {
    dog.entries.removeWhere((e) => e.id == entry.id);
    await _save();
    await _queueNotification(() async {
      await Notifications.cancel(entry.id);
      await refreshTherapyNotifications();
    });
  }

  Future<void> setDone(Dog dog, Entry e, DateTime day, bool done) async {
    final k = Entry.dayKey(day);
    e.doneDays.remove(k);
    if (done) e.doneDays.add(k);
    await _save();
  }

  Future<void> refreshTherapyNotifications() async {
    await Notifications.refreshTherapies(dogs);
  }

  Future<void> _queueNotification(Future<void> Function() action) {
    final work = _notificationQueue.then((_) => action());
    _notificationQueue = work.catchError((Object error) {
      debugPrint('Notification update: ${error.runtimeType}');
    });
    return _notificationQueue;
  }

  Future<void> refreshNotifications() => _queueNotification(() async {
    for (final dog in List<Dog>.of(dogs)) {
      for (final entry in List<Entry>.of(dog.entries)) {
        if (entry.type != EntryType.therapy) {
          await _schedule(dog, entry, refresh: false);
        }
      }
    }
    await refreshTherapyNotifications();
  });

  Future<void> _schedule(Dog dog, Entry e, {bool refresh = true}) async {
    if (!dogs.any(
      (d) => identical(d, dog) && d.entries.any((x) => identical(x, e)),
    )) {
      return;
    }
    if (e.type != EntryType.therapy) await Notifications.cancel(e.id);
    if (e.type != EntryType.therapy && e.nextDate != null) {
      await Notifications.schedule(
        e.id,
        l10n.msgNT_35763ab9(dog.displayName, e.type.singular),
        e.displayTitle,
        e.nextDate!,
        appointment: e.isAppointment,
      );
    }
    if (refresh && (e.type == EntryType.therapy || e.nextDate != null)) {
      await refreshTherapyNotifications();
    }
  }

  /// Copia un file nella cartella documenti dell'app, così resta disponibile.
  Future<String> persistFile(String source) async {
    if (kIsWeb) {
      final bytes = await readAppFileBytes(source);
      if (bytes == null) throw StateError('File non trovato');
      return persistFileBytes(bytes, source);
    }
    final dir = await getApplicationDocumentsDirectory();
    final dest = p.join(dir.path, '${newId()}${p.extension(source)}');
    await File(source).copy(dest);
    return dest;
  }

  /// Salva un file scelto dall'utente (foto o allegato), anche sul web.
  Future<String> persistFileBytes(Uint8List bytes, String name) {
    final ext = p.extension(name);
    return saveAppFileBytes(bytes, '${newId()}$ext');
  }
}

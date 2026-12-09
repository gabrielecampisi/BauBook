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
import 'gemini_service.dart' show AiProvider, GeminiService;
import 'l10n.dart';
import 'models.dart';
import 'utils.dart';
import 'notifications.dart';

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
  const RestoreResult(
    this.dogs, {
    this.skippedEntries = 0,
    this.skippedFiles = 0,
    this.restoredKeys = 0,
  });

  String get message {
    final b = StringBuffer(
      '${tr('Ripristino completato')}: $dogs ${dogs == 1 ? tr('animale') : tr('animali')}',
    );
    if (skippedEntries > 0) {
      b.write(
        ', $skippedEntries '
        '${skippedEntries == 1 ? tr('voce non leggibile saltata') : tr('voci non leggibili saltate')}',
      );
    }
    if (skippedFiles > 0) {
      b.write(
        ', $skippedFiles '
        '${skippedFiles == 1 ? tr('allegato non disponibile') : tr('allegati non disponibili')}',
      );
    }
    if (restoredKeys > 0) {
      b.write(
        ', $restoredKeys ${restoredKeys == 1 ? tr('chiave API') : tr('chiavi API')} '
        '${tr('ripristinate')}',
      );
    }
    return '$b.';
  }
}

/// Il backup è protetto da password: il ripristino deve chiederla.
class BackupPasswordRequired extends BackupException {
  BackupPasswordRequired() : super(tr('Il backup è protetto da password.'));
}

class AppStore extends ChangeNotifier {
  static const _key = 'dogs_v1';
  static const _providerKey = 'ai_provider';
  static const _aiModelsKey = 'ai_models';
  static const _aiBaseUrlKey = 'ai_custom_base_url';
  static const _lastBackupKey = 'last_backup';
  static const _autoBackupKey = 'last_auto_backup';
  static const _autoBackupEnabledKey = 'auto_backup_enabled';
  static const _autoBackupDirKey = 'auto_backup_dir';
  static const _autoBackupDaysKey = 'auto_backup_days';
  static const _autoBackupKeepKey = 'auto_backup_keep';
  static const _contactsKey = 'useful_contacts_v1';
  static const _wizardDoneKey = 'wizard_done';
  static const _defaultOwnerNameKey = 'default_owner_name';
  static const _defaultOwnerPhoneKey = 'default_owner_phone';
  static const _defaultVetNameKey = 'default_vet_name';
  static const _defaultVetPhoneKey = 'default_vet_phone';
  static const _defaultVetMobileKey = 'default_vet_mobile';

  /// Canale nativo (Android) che scrive in una cartella scelta dall'utente.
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

  /// Chiavi API per provider (salvate nello storage cifrato).
  final Map<AiProvider, String> apiKeys = {};
  AiProvider provider = AiProvider.gemini;
  DateTime? lastBackup;
  DateTime? lastAutoBackup;

  /// Copia automatica attiva in background.
  bool autoBackupEnabled = true;

  /// Cartella delle copie automatiche: `content://` (Android) o `file://`.
  /// Vuota = cartella privata dell'app.
  String autoBackupDir = '';

  /// Giorni tra due copie automatiche.
  int autoBackupDays = 1;

  /// Quante copie automatiche conservare.
  int autoBackupKeep = 7;

  late SharedPreferences _prefs;
  static const _secure = FlutterSecureStorage();

  static String _keyName(AiProvider p) => '${p.name}_api_key';

  String keyFor(AiProvider p) => apiKeys[p] ?? '';

  String get activeKey => keyFor(provider);

  /// Modelli personalizzati per provider; vuoto = elenco predefinito.
  final Map<AiProvider, List<String>> aiModels = {};

  /// Endpoint del provider "Altro provider OpenAI" (es. https://host/v1).
  String customBaseUrl = '';

  Future<void> setCustomBaseUrl(String url) async {
    customBaseUrl = url.trim();
    if (_loadedPrefs) await _prefs.setString(_aiBaseUrlKey, customBaseUrl);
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
    if (clean.isEmpty) {
      aiModels.remove(p);
    } else {
      aiModels[p] = clean;
    }
    await _persistAiModels();
    notifyListeners();
  }

  bool _loadedPrefs = false;

  Future<void> _persistAiModels() async {
    if (!_loadedPrefs) return;
    await _prefs.setString(
      _aiModelsKey,
      jsonEncode({for (final e in aiModels.entries) e.key.name: e.value}),
    );
  }

  Future<void> setProvider(AiProvider p) async {
    provider = p;
    await _prefs.setString(_providerKey, p.name);
    notifyListeners();
  }

  Future<void> setApiKey(AiProvider p, String k) async {
    final v = k.trim();
    if (v.isEmpty) {
      apiKeys.remove(p);
    } else {
      apiKeys[p] = v;
    }
    try {
      await _secure.write(key: _keyName(p), value: v);
    } catch (_) {}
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
    final raw = _prefs.getString(_key);
    final bak = _prefs.getString('${_key}_bak');
    for (final src in [raw, bak]) {
      if (src == null) continue;
      try {
        dogs = (jsonDecode(src) as List).map((e) => Dog.fromJson(e)).toList();
        break;
      } catch (_) {}
    }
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
    autoBackupKeep = _prefs.getInt(_autoBackupKeepKey) ?? 7;
    wizardCompleted = _prefs.getBool(_wizardDoneKey) ?? false;
    defaultOwnerName = _prefs.getString(_defaultOwnerNameKey) ?? '';
    defaultOwnerPhone = _prefs.getString(_defaultOwnerPhoneKey) ?? '';
    defaultVetName = _prefs.getString(_defaultVetNameKey) ?? '';
    defaultVetPhone = _prefs.getString(_defaultVetPhoneKey) ?? '';
    defaultVetMobile = _prefs.getString(_defaultVetMobileKey) ?? '';
    for (final d in dogs) {
      for (final e in d.entries) {
        await _schedule(d, e, refresh: false);
      }
    }
    await refreshTherapyNotifications();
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
    if (_isIOS) return tr('File › Sul mio iPhone › BauBook › baubook_auto');
    final dir = autoBackupDir;
    if (dir.isEmpty) return tr("Cartella privata dell'app");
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
    return tr('Cartella scelta');
  }

  /// "Ogni settimana · 7 copie".
  String get autoBackupSummary {
    final days = autoBackupDays;
    final every = switch (days) {
      1 => tr('Ogni giorno'),
      7 => tr('Ogni settimana'),
      14 => tr('Ogni 2 settimane'),
      30 => tr('Ogni mese'),
      _ => trp('Ogni {n} giorni', {'n': '$days'}),
    };
    return '$every · ${trp('{n} copie', {'n': '$autoBackupKeep'})}';
  }

  /// Salva le preferenze della copia automatica.
  Future<void> setAutoBackup({
    bool? enabled,
    String? dir,
    int? days,
    int? keep,
  }) async {
    if (enabled != null) {
      autoBackupEnabled = enabled;
      await _prefs.setBool(_autoBackupEnabledKey, enabled);
    }
    if (dir != null) {
      autoBackupDir = dir;
      await _prefs.setString(_autoBackupDirKey, dir);
    }
    if (days != null) {
      autoBackupDays = days;
      await _prefs.setInt(_autoBackupDaysKey, days);
    }
    if (keep != null) {
      autoBackupKeep = keep;
      await _prefs.setInt(_autoBackupKeepKey, keep);
    }
    notifyListeners();
  }

  /// Copia automatica del libretto nella cartella scelta, ogni
  /// [autoBackupDays] giorni e con le ultime [autoBackupKeep] conservate.
  /// Restituisce true se la copia è stata scritta.
  Future<bool> autoBackupIfDue({bool force = false}) async {
    if (kIsWeb || dogs.isEmpty) return false;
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
          'baubook_auto_${n.year}${two(n.month)}${two(n.day)}_${two(n.hour)}${two(n.minute)}.json';
      if (!_isIOS && autoBackupDir.startsWith('content://')) {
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
        await File(p.join(target.path, name)).writeAsBytes(bytes, flush: true);
        await _pruneAutoBackups(target);
      }
      lastAutoBackup = n;
      await _prefs.setString(_autoBackupKey, n.toIso8601String());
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
              .where((f) => p.basename(f.path).startsWith('baubook_auto_'))
              .toList()
            ..sort((a, b) => b.path.compareTo(a.path));
      for (final f in files.skip(autoBackupKeep < 1 ? 1 : autoBackupKeep)) {
        await f.delete();
      }
    } catch (_) {}
  }

  Future<void> markBackup() async {
    lastBackup = DateTime.now();
    await _prefs.setString(_lastBackupKey, lastBackup!.toIso8601String());
    notifyListeners();
  }

  Future<void> completeWizard() async {
    wizardInProgress = false;
    wizardCompleted = true;
    await _prefs.setBool(_wizardDoneKey, true);
    notifyListeners();
  }

  Future<void> setDefaults({
    String? ownerName,
    String? ownerPhone,
    String? vetName,
    String? vetPhone,
    String? vetMobile,
  }) async {
    if (ownerName != null) {
      defaultOwnerName = ownerName;
      await _prefs.setString(_defaultOwnerNameKey, ownerName);
    }
    if (ownerPhone != null) {
      defaultOwnerPhone = ownerPhone;
      await _prefs.setString(_defaultOwnerPhoneKey, ownerPhone);
    }
    if (vetName != null) {
      defaultVetName = vetName;
      await _prefs.setString(_defaultVetNameKey, vetName);
    }
    if (vetPhone != null) {
      defaultVetPhone = vetPhone;
      await _prefs.setString(_defaultVetPhoneKey, vetPhone);
    }
    if (vetMobile != null) {
      defaultVetMobile = vetMobile;
      await _prefs.setString(_defaultVetMobileKey, vetMobile);
    }
    notifyListeners();
  }

  /// Promemoria se non c'è mai stato un backup o l'ultimo è vecchio di più di 14 giorni.
  bool get backupDue =>
      dogs.isNotEmpty &&
      (lastBackup == null ||
          DateTime.now().difference(lastBackup!).inDays >= 14);

  Future<void> _save() async {
    final data = jsonEncode(dogs.map((d) => d.toJson()).toList());
    final previous = _prefs.getString(_key);
    if (previous != null) await _prefs.setString('${_key}_bak', previous);
    await _prefs.setString(_key, data);
    notifyListeners();
  }

  Future<void> _saveContacts() async {
    await _prefs.setString(
      _contactsKey,
      jsonEncode(usefulContacts.map((c) => c.toJson()).toList()),
    );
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

  String newId() => DateTime.now().microsecondsSinceEpoch.toString();

  /// Nome del file di backup, con la data di oggi.
  String get backupFileName {
    final n = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return 'baubook_${n.year}${two(n.month)}${two(n.day)}.json';
  }

  /// Contenuto del backup: dati + foto e allegati (dove il file system esiste).
  Future<Map<String, dynamic>> _backupData() async {
    final files = <String, String>{};
    if (!kIsWeb) {
      Future<void> add(String? path) async {
        if (path == null || path.isEmpty) return;
        try {
          final f = File(path);
          if (await f.exists())
            files[p.basename(path)] = base64Encode(await f.readAsBytes());
        } catch (_) {}
      }

      for (final d in dogs) {
        await add(d.photoPath);
        for (final e in d.entries) {
          for (final path in e.attachments) {
            await add(path);
          }
        }
      }
    }
    // Le chiavi API viaggiano cifrate (AES-GCM); i modelli personalizzati
    // sono semplici elenchi di ID e vanno in chiaro.
    final keys = {
      for (final e in apiKeys.entries)
        if (e.value.isNotEmpty) e.key.name: e.value,
    };
    return {
      'app': 'baubook',
      'version': 1,
      'dogs': dogs.map((d) => d.toJson()).toList(),
      'contacts': usefulContacts.map((c) => c.toJson()).toList(),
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
  Future<Uint8List> createBackupBytes({String? password}) async {
    final data = await _backupData();
    if (password != null && password.isNotEmpty) {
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
    var data = _decodeBackup(bytes);
    if (data['encrypted'] == true) {
      if (password == null || password.isEmpty) throw BackupPasswordRequired();
      final clear = await BackupCrypto.decrypt(password, data);
      if (clear == null) {
        throw BackupException(tr('Password errata o file danneggiato.'));
      }
      if (clear['app'] != 'baubook' && clear['app'] != 'libretto_digitale') {
        throw BackupException(tr('Questo file non è un backup di BauBook.'));
      }
      data = clear;
    }
    final rawDogs = data['dogs'];
    if (rawDogs is! List || rawDogs.isEmpty) {
      throw BackupException(
        tr('Il backup non contiene nessun animale da ripristinare.'),
      );
    }

    var declaredEntries = 0;
    final restored = <Dog>[];
    for (final raw in rawDogs) {
      if (raw is! Map) continue;
      final map = Map<String, dynamic>.from(raw);
      declaredEntries += map['entries'] is List
          ? (map['entries'] as List).length
          : 0;
      try {
        restored.add(Dog.fromJson(map));
      } catch (_) {}
    }
    if (restored.isEmpty) {
      throw BackupException(
        tr(
          'Il backup non contiene animali leggibili: file danneggiato o troppo vecchio.',
        ),
      );
    }
    final skippedEntries =
        declaredEntries - restored.fold<int>(0, (s, d) => s + d.entries.length);

    var skippedFiles = 0;
    if (kIsWeb) {
      // Nel browser non esiste un file system dell'app: restano solo i dati.
      skippedFiles = restored.fold<int>(
        0,
        (s, d) =>
            s +
            (d.photoPath != null ? 1 : 0) +
            d.entries.fold<int>(0, (n, e) => n + e.attachments.length),
      );
      for (final d in restored) {
        d.photoPath = null;
        for (final e in d.entries) {
          e.path = null;
          e.extraPaths = [];
        }
      }
    } else {
      final dir = await getApplicationDocumentsDirectory();
      final stored = <String, String>{};
      final files = (data['files'] as Map? ?? {}).cast<String, String>();
      for (final entry in files.entries) {
        try {
          final target = File(p.join(dir.path, entry.key));
          await target.writeAsBytes(base64Decode(entry.value));
          stored[entry.key] = target.path;
        } catch (_) {
          skippedFiles++;
        }
      }
      String? fix(String? old) {
        if (old == null) return null;
        return stored[p.basename(old)] ?? p.join(dir.path, p.basename(old));
      }

      for (final d in restored) {
        d.photoPath = fix(d.photoPath);
        for (final e in d.entries) {
          e.path = fix(e.path);
          e.extraPaths = e.extraPaths.map((path) => fix(path)!).toList();
        }
      }
    }

    for (final d in dogs) {
      for (final e in d.entries) {
        try {
          await Notifications.cancel(e.id);
        } catch (_) {}
      }
    }
    dogs = restored;
    await _save();
    for (final d in dogs) {
      for (final e in d.entries) {
        await _schedule(d, e, refresh: false);
      }
    }
    await refreshTherapyNotifications();
    var restoredKeys = 0;
    try {
      final rawC = data['contacts'];
      if (rawC is List) {
        usefulContacts = rawC
            .whereType<Map>()
            .map((e) => UsefulContact.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        await _saveContacts();
      }
    } catch (_) {}
    try {
      restoredKeys = await _restoreAi(data['ai']);
    } catch (_) {}
    // I dati appena ripristinati vengono da un backup: niente promemoria "Fai un backup".
    await markBackup();

    return RestoreResult(
      dogs.length,
      skippedEntries: skippedEntries,
      skippedFiles: skippedFiles,
      restoredKeys: restoredKeys,
    );
  }

  /// Ripristina i modelli personalizzati e le chiavi API cifrate del backup.
  /// Best effort: se il blocco manca o non si decifra, i dati restano validi.
  Future<int> _restoreAi(dynamic raw) async {
    if (raw is! Map) return 0;
    final baseUrl = raw['baseUrl'];
    if (baseUrl is String && baseUrl.trim().isNotEmpty)
      await setCustomBaseUrl(baseUrl);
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
          await setApiKey(p, v);
          restored++;
        }
      }
    }
    notifyListeners();
    return restored;
  }

  /// Decodifica e valida il file, con messaggi che dicono cosa non va.
  Map<String, dynamic> _decodeBackup(Uint8List bytes) {
    if (bytes.isEmpty) throw BackupException(tr('Il file è vuoto.'));
    String text;
    try {
      text = utf8.decode(bytes);
    } catch (_) {
      throw BackupException(
        tr('Il file non è leggibile: non sembra un backup di BauBook.'),
      );
    }
    dynamic data;
    try {
      data = jsonDecode(text);
    } on FormatException {
      throw BackupException(
        'Il file è danneggiato o incompleto (JSON non valido). Se l\'hai scaricato dal cloud, verifica che il download sia terminato.',
      );
    }
    if (data is! Map ||
        (data['app'] != 'baubook' && data['app'] != 'libretto_digitale')) {
      throw BackupException(tr('Questo file non è un backup di BauBook.'));
    }
    return Map<String, dynamic>.from(data);
  }

  Future<void> saveDog(Dog dog) async {
    if (!dogs.any((d) => d.id == dog.id)) dogs.add(dog);
    await _save();
  }

  Future<void> setContactsForAll({
    (String, String)? owner,
    (String, String, String)? vet,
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

  Future<void> setVetForAll(String name, String phone, String mobile) async {
    for (final d in dogs) {
      d.vetName = name;
      d.vetPhone = phone;
      d.vetMobile = mobile;
    }
    await _save();
  }

  Future<void> deleteDog(Dog dog) async {
    for (final e in dog.entries) {
      await Notifications.cancel(e.id);
    }
    dogs.removeWhere((d) => d.id == dog.id);
    await _save();
    await refreshTherapyNotifications();
  }

  Future<void> saveEntry(Dog dog, Entry entry) async {
    if (!dog.entries.any((e) => e.id == entry.id)) dog.entries.add(entry);
    _fillNextDate(entry);
    await _save();
    await _schedule(dog, entry);
  }

  /// Se la voce è ricorrente e non ha una prossima scadenza, la calcola dal
  /// tipo: vaccino 12 mesi, sverminazione 3, antiparassitario dal formato.
  void _fillNextDate(Entry e) {
    if (e.nextDate != null || e.type == EntryType.visit) return;
    final months = entryRepeatMonths(e);
    if (months != null) e.nextDate = addMonths(e.date, months);
  }

  /// Dopo aver somministrato la dose: il richiamo si sposta avanti di un ciclo
  /// e il promemoria viene riprogrammato.
  Future<DateTime?> advanceEntry(Dog dog, Entry e) async {
    final months = entryRepeatMonths(e);
    if (months == null) return null;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    e.nextDate = addMonths(today, months);
    await _save();
    await _schedule(dog, e);
    return e.nextDate;
  }

  /// Applica modifiche proposte dall'assistente a una voce esistente.
  Future<void> updateEntry(Dog dog, Entry e, Map<String, dynamic> patch) async {
    final date = patch['date'];
    if (date is DateTime) e.date = date;
    final next = patch['nextDate'];
    if (next is DateTime) e.nextDate = next;
    if (patch.containsKey('nextDate') && next == null) e.nextDate = null;
    final end = patch['endDate'];
    if (end is DateTime) e.endDate = end;
    if (patch.containsKey('endDate') && end == null) e.endDate = null;
    final title = patch['title'];
    if (title is String && title.isNotEmpty) e.title = title;
    final dosage = patch['dosage'];
    if (dosage is String && dosage.isNotEmpty) e.dosage = dosage;
    final notes = patch['notes'];
    if (notes is String && notes.isNotEmpty) e.notes = notes;
    final value = patch['value'];
    if (value is num) e.value = value.toDouble();
    await _save();
    await _schedule(dog, e);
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
        value: template.value,
        nextDate: template.nextDate,
        endDate: template.endDate,
        dosage: template.dosage,
        kind: template.kind,
        notes: template.notes,
        cost: template.cost,
        path: template.path,
        extraPaths: template.extraPaths,
        excludeFromPdf: template.excludeFromPdf,
        reminders: template.reminders,
      );
      _fillNextDate(e);
      final i = dog.entries.indexWhere((old) => old.id == e.id);
      if (i < 0) {
        dog.entries.add(e);
      } else {
        dog.entries[i] = e;
      }
      added.add((dog, e));
    }
    await _save();
    for (final (dog, entry) in added) {
      await _schedule(dog, entry, refresh: false);
    }
    await refreshTherapyNotifications();
  }

  Future<void> deleteEntry(Dog dog, Entry entry) async {
    dog.entries.removeWhere((e) => e.id == entry.id);
    await Notifications.cancel(entry.id);
    await _save();
    await refreshTherapyNotifications();
  }

  Future<void> setDone(Dog dog, Entry e, DateTime day, bool done) async {
    final k = Entry.dayKey(day);
    e.doneDays.remove(k);
    if (done) e.doneDays.add(k);
    await _save();
  }

  Future<void> refreshTherapyNotifications() =>
      Notifications.refreshTherapies(dogs);

  Future<void> _schedule(Dog dog, Entry e, {bool refresh = true}) async {
    if (e.type != EntryType.therapy) await Notifications.cancel(e.id);
    if (e.type != EntryType.therapy && e.nextDate != null) {
      await Notifications.schedule(
        e.id,
        trp('{n}: {t}', {'n': dog.name, 't': e.type.singular}),
        e.title.isEmpty ? e.type.singular : e.title,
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
    final dir = await getApplicationDocumentsDirectory();
    final dest = p.join(dir.path, '${newId()}${p.extension(source)}');
    await File(source).copy(dest);
    return dest;
  }
}

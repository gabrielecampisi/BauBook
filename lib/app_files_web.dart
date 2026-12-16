import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'app_file_utils.dart';

const _dbName = 'baubook_files_v1';
const _storeName = 'files';

Future<web.IDBDatabase>? _dbFuture;
final _cache = <String, Uint8List>{};

Future<web.IDBDatabase> _db() => _dbFuture ??= _open();

Future<web.IDBDatabase> _open() {
  final completer = Completer<web.IDBDatabase>();
  final request = web.window.indexedDB.open(_dbName, 1);
  request.onupgradeneeded = ((web.Event _) {
    final db = request.result as web.IDBDatabase;
    if (!db.objectStoreNames.contains(_storeName)) {
      db.createObjectStore(_storeName);
    }
  }).toJS;
  request.onsuccess = ((web.Event _) {
    completer.complete(request.result as web.IDBDatabase);
  }).toJS;
  request.onerror = ((web.Event _) {
    completer.completeError(StateError('IndexedDB non disponibile'));
  }).toJS;
  return completer.future;
}

Future<JSAny?> _result(web.IDBRequest request) {
  final completer = Completer<JSAny?>();
  request.onsuccess = ((web.Event _) {
    completer.complete(request.result);
  }).toJS;
  request.onerror = ((web.Event _) {
    completer.completeError(StateError('Errore IndexedDB'));
  }).toJS;
  return completer.future;
}

String _keyOf(String path) =>
    isWebFilePath(path) ? path.substring(webFilePrefix.length) : path;

/// Salva [bytes] in IndexedDB sotto [fileName] e restituisce il percorso
/// virtuale usato dal resto dell'app (`webfile:<nome>`).
Future<String> saveAppFileBytes(Uint8List bytes, String fileName) async {
  final db = await _db();
  final tx = db.transaction(_storeName.toJS, 'readwrite');
  final store = tx.objectStore(_storeName);
  await _result(store.put(base64Encode(bytes).toJS, fileName.toJS));
  _cache[fileName] = bytes;
  return '$webFilePrefix$fileName';
}

Future<Uint8List?> readAppFileBytes(String path) async {
  final key = _keyOf(path);
  final cached = _cache[key];
  if (cached != null) return cached;
  try {
    final db = await _db();
    final tx = db.transaction(_storeName.toJS, 'readonly');
    final store = tx.objectStore(_storeName);
    final value = await _result(store.get(key.toJS));
    if (value == null || value.isUndefinedOrNull) return null;
    final bytes = base64Decode((value as JSString).toDart);
    _cache[key] = bytes;
    return bytes;
  } catch (_) {
    return null;
  }
}

/// Nel browser i byte si leggono in modo asincrono: il valore sincrono è
/// disponibile solo se il file è già stato letto o salvato in questa sessione.
Uint8List? readAppFileBytesSync(String path) => _cache[_keyOf(path)];

Future<void> writeAppFileBytes(String path, Uint8List bytes) async {
  await saveAppFileBytes(bytes, _keyOf(path));
}

bool appFileExists(String path) =>
    isWebFilePath(path) && _keyOf(path).isNotEmpty;

Future<void> evictAppFileImage(String path) async {}

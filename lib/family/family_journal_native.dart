import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';

import 'family_journal.dart';
import 'family_records.dart';

/// Native POSIX prototype. Separate private app support directory; no token or
/// file binary. Lock prevents two controllers opening the same binding.
class NativeFamilyJournal implements FamilyJournal {
  NativeFamilyJournal._(this._file, this._lock, this._key, this._label);
  final File _file;
  final RandomAccessFile _lock;
  final SecretKey _key;
  final String _label;
  static final _aes = AesGcm.with256bits();
  static const _secure = FlutterSecureStorage(
    aOptions: AndroidOptions(resetOnError: false),
  );
  bool _closed = false;
  static final _openPaths = <String>{};
  static Future<NativeFamilyJournal> open(
    String key, {
    Directory? directory,
    SecretKey? testKey,
  }) async {
    if (!RegExp(r'^[a-zA-Z0-9_-]{1,128}$').hasMatch(key)) {
      throw ArgumentError('Invalid Family journal key');
    }
    if (Platform.isWindows) {
      throw UnsupportedError('Family journal needs atomic POSIX rename');
    }
    final dir =
        directory ??
        Directory(
          p.join(
            (await getApplicationSupportDirectory()).path,
            'family_sync_v1',
          ),
        );
    await dir.create(recursive: true);
    final file = File(p.join(await dir.resolveSymbolicLinks(), '$key.json'));
    if (!_openPaths.add(file.path)) {
      throw StateError('Family journal already open');
    }
    RandomAccessFile? lock;
    try {
      lock = await File('${file.path}.lock').open(mode: FileMode.append);
      await lock.lock(FileLock.exclusive);
      final pathDigest = await Sha256().hash(utf8.encode(file.path));
      final label = directory == null
          ? 'baubook_family_journal_v2_$key'
          : 'baubook_family_journal_v2_${base64Url.encode(pathDigest.bytes)}';
      SecretKey secret;
      if (testKey != null) {
        if (directory == null) {
          throw ArgumentError('Test key requires explicit directory');
        }
        secret = testKey;
      } else {
        final stored = await _secure.read(key: label);
        if (stored == null) {
          if (await file.exists()) {
            throw StateError('family_journal_key_missing_or_legacy');
          }
          secret = await _aes.newSecretKey();
          final encoded = base64Encode(await secret.extractBytes());
          await _secure.write(key: label, value: encoded);
          if (await _secure.read(key: label) != encoded) {
            throw StateError('family_journal_key_not_persisted');
          }
        } else {
          final bytes = base64Decode(stored);
          if (bytes.length != 32) {
            throw StateError('family_journal_key_invalid');
          }
          secret = SecretKey(bytes);
        }
      }
      return NativeFamilyJournal._(file, lock, secret, label);
    } catch (_) {
      await lock?.close();
      _openPaths.remove(file.path);
      rethrow;
    }
  }

  @override
  Future<FamilyJson?> read() async {
    if (_closed) throw StateError('Closed Family journal');
    if (!await _file.exists()) return null;
    final envelope = familyMap(jsonDecode(await _file.readAsString()));
    if (envelope['format'] != 2) {
      throw StateError('family_journal_legacy_review');
    }
    final clear = await _aes.decrypt(
      SecretBox(
        base64Decode(envelope['ciphertext'] as String),
        nonce: base64Decode(envelope['nonce'] as String),
        mac: Mac(base64Decode(envelope['mac'] as String)),
      ),
      secretKey: _key,
      aad: utf8.encode(_label),
    );
    return familyMap(jsonDecode(utf8.decode(clear)));
  }

  @override
  Future<void> replace(FamilyJson state) async {
    if (_closed) throw StateError('Closed Family journal');
    final temp = File('${_file.path}.next');
    final box = await _aes.encrypt(
      utf8.encode(jsonEncode(state)),
      secretKey: _key,
      aad: utf8.encode(_label),
    );
    await temp.writeAsString(
      jsonEncode({
        'format': 2,
        'nonce': base64Encode(box.nonce),
        'ciphertext': base64Encode(box.cipherText),
        'mac': base64Encode(box.mac.bytes),
      }),
      flush: true,
    );
    await temp.rename(_file.path);
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    try {
      await _lock.unlock();
    } finally {
      try {
        await _lock.close();
      } finally {
        _openPaths.remove(_file.path);
      }
    }
  }
}

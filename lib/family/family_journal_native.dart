import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'family_journal.dart';
import 'family_records.dart';

/// Native POSIX prototype. Separate private app support directory; no token or
/// file binary. Lock prevents two controllers opening the same binding.
class NativeFamilyJournal implements FamilyJournal {
  NativeFamilyJournal._(this._file, this._lock);
  final File _file;
  final RandomAccessFile _lock;
  bool _closed = false;
  static final _openPaths = <String>{};
  static Future<NativeFamilyJournal> open(
    String key, {
    Directory? directory,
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
      return NativeFamilyJournal._(file, lock);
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
    return familyMap(jsonDecode(await _file.readAsString()));
  }

  @override
  Future<void> replace(FamilyJson state) async {
    if (_closed) throw StateError('Closed Family journal');
    final temp = File('${_file.path}.next');
    await temp.writeAsString(jsonEncode(state), flush: true);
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

import 'dart:io';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../record_id.dart';
import 'family_api.dart';
import 'family_journal.dart';
import 'family_journal_native.dart';
import 'family_records.dart';
import 'family_sync.dart';

/// Native experimental attachment transport. A second encrypted journal, scoped
/// to the same binding, is required. No credentials or file bytes in the journal.
/// Only explicitly selected local file paths already present on the bound pet
/// can be published. Never automatically delete user originals.
class FamilyAttachmentTransfer {
  FamilyAttachmentTransfer({
    required this.binding,
    required this.api,
    required this.journal,
    required this.archive,
    required this.view,
    required this.directory,
    this.enableDrive = false,
    this.now = DateTime.now,
  });

  /// Native application composition: private directory and encrypted journal
  /// per account/scope/epoch. Caller must explicitly enable Family and select
  /// local attachments. No network action is performed by opening storage.
  static Future<FamilyAttachmentTransfer> attachNative(
    FamilySyncController sync,
    FamilyTransferApi api,
  ) async {
    if (!familyClientEnabled || sync.attachmentSync != null) {
      throw StateError('family_attachment_not_enabled');
    }
    final digest = await Sha256().hash(
      utf8.encode(familyCanonical(sync.binding.identity)),
    );
    final key = digest.bytes
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
    final root = await getApplicationSupportDirectory();
    final journal = await NativeFamilyJournal.open('files_$key');
    final controller = FamilyAttachmentTransfer(
      binding: sync.binding,
      api: api,
      journal: journal,
      archive: sync.archive,
      view: sync.attachmentView,
      directory: Directory(p.join(root.path, 'family_files_v1', key)),
      enableDrive: const bool.fromEnvironment('FAMILY_DRIVE_EXPERIMENTAL'),
    );
    if (sync.attachmentSync != null) {
      await controller.close();
      throw StateError('family_attachment_already_attached');
    }
    sync.attachmentSync = () async {
      final result = await controller.syncSelected();
      if ((result['uploadErrors'] as int) > 0) {
        throw StateError('family_attachment_pending_review');
      }
    };
    sync.attachmentClose = controller.close;
    return controller;
  }

  final FamilyBinding binding;
  final FamilyTransferApi api;
  final FamilyJournal journal;
  final FamilyArchive archive;
  final FamilyJson? Function() view;
  final Directory directory;
  final bool enableDrive;
  final DateTime Function() now;
  // Ephemeral per-version miss cache. Never used to authorize a download.
  final Map<String, DateTime> _driveMissUntil = {};
  FamilyJson? _state;
  bool _busy = false, _closed = false;
  static const _max = 20000000;
  static const _extensions = {
    'image/jpeg': 'jpg',
    'image/png': 'png',
    'image/webp': 'webp',
    'image/gif': 'gif',
    'image/heic': 'heic',
    'application/pdf': 'pdf',
  };
  FamilyJson get _wire => {'familyId': binding.familyId};
  Future<void> _load() async {
    if (_state != null) return;
    final saved = await journal.read();
    if (saved != null) {
      if (saved['schema'] != 1 ||
          !familyEqual(saved['binding'], binding.identity)) {
        throw StateError('family_attachment_binding_mismatch');
      }
      _state = saved;
    } else {
      await _save({
        'schema': 1,
        'binding': binding.identity,
        'cursor': 0,
        'uploads': <String, dynamic>{},
        'links': <String, dynamic>{},
        'unavailable': <String, dynamic>{},
      });
    }
  }

  Future<void> _save(FamilyJson state) async {
    await journal.replace(state);
    _state = state;
  }

  Future<T> _run<T>(Future<T> Function() action) async {
    if (_busy || _closed) throw StateError('family_attachment_busy');
    _busy = true;
    try {
      await _load();
      return await action();
    } finally {
      _busy = false;
    }
  }

  FamilyJson _view() {
    final current = view();
    if (current == null) throw StateError('family_attachment_wait_for_data');
    return current;
  }

  Future<Uint8List> _bytes(File f) async {
    final result = BytesBuilder(copy: false);
    await for (final block in f.openRead()) {
      if (result.length + block.length > _max) {
        throw StateError('family_attachment_too_large');
      }
      result.add(block);
    }
    final bytes = result.takeBytes();
    if (bytes.isEmpty) throw StateError('family_attachment_empty');
    return bytes;
  }

  Future<String> _sha(List<int> bytes) async =>
      (await Sha256().hash(bytes)).bytes
          .map((b) => b.toRadixString(16).padLeft(2, '0'))
          .join();
  Future<bool> _matches(String path, String sha, int bytes) async {
    try {
      final f = File(path);
      if (!await f.exists() || await f.length() != bytes) return false;
      return await _sha(await _bytes(f)) == sha;
    } catch (_) {
      return false;
    }
  }

  List<String> _paths(FamilyJson dog, String kind, String parent) {
    if (kind == 'profile' && parent == 'profile') {
      return [if (dog['photoPath'] is String) dog['photoPath'] as String];
    }
    if (kind != 'entry') throw StateError('family_attachment_parent_missing');
    final entry = (dog['entries'] as List? ?? [])
        .map(familyMap)
        .where((e) => e['id'] == parent)
        .firstOrNull;
    if (entry == null) throw StateError('family_attachment_parent_missing');
    return [
      if (entry['path'] is String) entry['path'] as String,
      ...(entry['extraPaths'] as List? ?? []).whereType<String>(),
    ];
  }

  Future<void> _setUpload(String id, FamilyJson value) async {
    await _save({
      ..._state!,
      'uploads': {...familyMap(_state!['uploads']), id: value},
    });
  }

  /// Record ID is stable for the logical attachment; the UI or caller retains
  /// it across replacements. An absent ID is a new attachment, not a reshare
  /// of a tombstoned record. The original source is never altered.
  Future<FamilyJson> publishLocal({
    required String attachmentId,
    required String parentKind,
    required String parentId,
    required String sourcePath,
    required String mime,
    required int order,
  }) => _run(() async {
    if (attachmentId.isEmpty ||
        attachmentId.length > 256 ||
        attachmentId.trim() != attachmentId ||
        !_extensions.containsKey(mime) ||
        order < 0 ||
        order > 999 ||
        (parentKind == 'profile' &&
            (!mime.startsWith('image/') || order != 0))) {
      throw ArgumentError('Invalid attachment selection');
    }
    final dog = await archive.readAnimal(binding.localId);
    if (dog == null ||
        !_paths(dog, parentKind, parentId).contains(sourcePath)) {
      throw StateError('family_attachment_source_not_selected');
    }
    final current = _view();
    if (current['permission'] != 'write') {
      throw StateError('family_attachment_read_only');
    }
    if (await FileSystemEntity.type(sourcePath, followLinks: false) !=
        FileSystemEntityType.file) {
      throw StateError('family_attachment_unsafe_source');
    }
    final bytes = await _bytes(File(sourcePath)), sha = await _sha(bytes);
    final data = {
      'parentKind': parentKind,
      'parentId': parentId,
      'sha': sha,
      'bytes': bytes.length,
      'mime': mime,
      'order': order,
    };
    final recordKey = await familyRecordKey('attachment', attachmentId);
    final raw = familyMap(current['versions'])['attachment:$recordKey'];
    final existing = raw == null ? null : familyMap(raw);
    if (existing?['deleted'] == true) {
      throw StateError('family_attachment_deleted');
    }
    if (existing != null) {
      final old = familyMap(familyMap(existing['value'])['data']);
      if (old['sha'] == sha &&
          old['bytes'] == bytes.length &&
          !familyEqual(old, data)) {
        throw StateError('family_attachment_metadata_only_review');
      }
      if (old['parentKind'] != parentKind || old['parentId'] != parentId) {
        throw StateError('family_attachment_parent_changed');
      }
    }
    final oldPlan = familyMap(_state!['uploads'])[attachmentId];
    var plan = oldPlan == null ? null : familyMap(oldPlan);
    if (plan != null && !familyEqual(plan['data'], data)) {
      if (plan['done'] != true) {
        throw StateError('family_attachment_pending_source_changed');
      }
      if (existing?['revision'] != plan['revision']) {
        throw StateError('family_attachment_conflict_review');
      }
      plan = null;
    }
    if (plan == null) {
      final same =
          existing != null &&
          familyEqual(familyMap(existing['value'])['data'], data);
      final request = same
          ? null
          : {
              ...binding.wire,
              'cursor': current['cursor'],
              'deviceId': current['deviceId'],
              'mutationId': newRecordId(),
              'changes': [
                {
                  'kind': 'attachment',
                  'recordId': attachmentId,
                  'baseRevision': existing?['revision'] ?? 0,
                  'deleted': false,
                  'data': data,
                },
              ],
            };
      // Existing identical metadata means no automatic retransmission: bytes
      // might already have been delivered or expired for a different device.
      if (same) return {'state': 'unchanged', 'attachmentId': attachmentId};
      plan = {
        'data': data,
        'sourcePath': sourcePath,
        'request': request,
        'revision': null,
        'transferId': newRecordId(),
        'nextChunk': 0,
        'done': false,
        'storage': enableDrive && api is FamilyDriveApi
            ? 'undecided'
            : 'temporary',
      };
      await _setUpload(attachmentId, plan);
    }
    FamilyJson upload = plan;
    if (upload['done'] == true) {
      return {'state': 'unchanged', 'attachmentId': attachmentId};
    }
    if (upload['revision'] == null) {
      final receipt = await api.call('push', familyMap(upload['request']));
      if (receipt['revision'] is! int) {
        throw const FormatException('Invalid attachment receipt');
      }
      upload = {...upload, 'revision': receipt['revision']};
      await _setUpload(attachmentId, upload);
    }
    final drive = enableDrive && api is FamilyDriveApi
        ? api as FamilyDriveApi
        : null;
    final driveWire = {
      ...binding.wire,
      'animal': binding.animalId,
      'attachmentId': attachmentId,
      'attachmentRevision': upload['revision'],
      'sha': sha,
      'bytes': bytes.length,
    };
    if (drive != null && upload['storage'] == 'undecided') {
      final status = await api.call('drive/locate', driveWire);
      final mode = status['mode'];
      if (mode != 'drive' && mode != 'temporary') {
        throw const FormatException('Invalid storage mode');
      }
      // Pin the selected transport before any binary request. Pending retries
      // must not silently switch after a lost response.
      upload = {...upload, 'storage': mode};
      await _setUpload(attachmentId, upload);
    }
    if (upload['storage'] == 'drive') {
      if (drive == null) throw StateError('family_drive_not_enabled');
      try {
        await drive.putDriveFile(driveWire, bytes);
        await _setUpload(attachmentId, {...upload, 'done': true});
        return {
          'state': 'uploaded',
          'attachmentId': attachmentId,
          'storage': 'drive',
        };
      } on FamilyApiException catch (error) {
        if (error.code != 'DRIVE_FALLBACK_ALLOWED') rethrow;
        upload = {...upload, 'storage': 'temporary'};
        await _setUpload(attachmentId, upload);
      }
    }
    if (upload['storage'] == 'undecided') {
      throw StateError('family_drive_not_enabled');
    }
    if (upload['storage'] == null) {
      upload = {...upload, 'storage': 'temporary'};
      await _setUpload(attachmentId, upload);
    }
    final transferId = upload['transferId'] as String;
    final meta = await api.call('transfers/begin', {
      ...binding.wire,
      'animal': binding.animalId,
      'id': transferId,
      'attachmentId': attachmentId,
      'attachmentRevision': upload['revision'],
      'sha': sha,
      'bytes': bytes.length,
    });
    final chunkSize = _checkTransfer(
      meta,
      attachmentId,
      upload['revision'] as int,
      sha,
      bytes.length,
    );
    if (meta['state'] == 'uploading') {
      final chunks = (bytes.length + chunkSize - 1) ~/ chunkSize;
      for (var i = upload['nextChunk'] as int; i < chunks; i++) {
        _view();
        await api.putChunk(
          binding.familyId,
          transferId,
          i,
          Uint8List.sublistView(
            bytes,
            i * chunkSize,
            min(bytes.length, (i + 1) * chunkSize),
          ),
        );
        upload = {...upload, 'nextChunk': i + 1};
        await _setUpload(attachmentId, upload);
      }
      final receipt = await api.call('transfers/commit', {
        ..._wire,
        'id': transferId,
      });
      _checkTransfer(
        receipt,
        attachmentId,
        upload['revision'] as int,
        sha,
        bytes.length,
      );
      if (!['ready', 'delivered'].contains(receipt['state'])) {
        throw StateError('family_attachment_not_available');
      }
    } else if (!['ready', 'delivered'].contains(meta['state'])) {
      throw StateError('family_attachment_expired_review');
    }
    await _setUpload(attachmentId, {...upload, 'done': true});
    return {
      'state': 'uploaded',
      'attachmentId': attachmentId,
      'id': transferId,
    };
  });

  int _checkTransfer(
    FamilyJson meta,
    String attachmentId,
    int revision,
    String sha,
    int bytes,
  ) {
    final b = familyMap(meta['binding']), chunk = meta['chunkBytes'];
    if (b['scopeId'] != binding.scopeId ||
        b['attachmentId'] != attachmentId ||
        b['revision'] != revision ||
        meta['sha'] != sha ||
        meta['bytes'] != bytes ||
        chunk is! int ||
        chunk < 1 ||
        chunk > 512000) {
      throw const FormatException('Invalid bound transfer');
    }
    return chunk;
  }

  Future<FamilyJson?> _descriptor(FamilyJson event) async {
    final b = familyMap(event['binding']);
    if (b['scopeId'] != binding.scopeId ||
        event['animal'] != binding.animalId) {
      return null;
    }
    final key = await familyRecordKey(
      'attachment',
      b['attachmentId'] as String,
    );
    if (b['recordKey'] != key) {
      throw const FormatException('Invalid attachment key');
    }
    final raw = familyMap(_view()['versions'])['attachment:$key'];
    if (raw == null) throw StateError('family_attachment_wait_for_data');
    final record = familyMap(raw);
    await familyValidateVersion(record);
    if (record['deleted'] == true ||
        (record['revision'] as int) > (b['revision'] as int)) {
      return null;
    }
    if (record['revision'] != b['revision']) {
      throw StateError('family_attachment_wait_for_data');
    }
    final data = familyMap(familyMap(record['value'])['data']);
    for (final field in ['parentKind', 'parentId', 'mime', 'order']) {
      if (data[field] != b[field]) {
        throw const FormatException('Invalid attachment binding');
      }
    }
    _checkTransfer(
      event,
      b['attachmentId'] as String,
      b['revision'] as int,
      data['sha'] as String,
      data['bytes'] as int,
    );
    return data;
  }

  /// Retry selected sources after a successful data sync, also detecting
  /// changes to those sources. Unselected local files are never sent. A
  /// capacity or upload failure does not prevent the incoming file pass.
  Future<FamilyJson> syncSelected() async {
    final uploads = await _run(
      () async => familyCopy(familyMap(_state!['uploads'])),
    );
    var errors = 0;
    for (final item in uploads.entries) {
      final plan = familyMap(item.value), data = familyMap(plan['data']);
      if (plan['sourcePath'] is! String) continue;
      try {
        await publishLocal(
          attachmentId: item.key,
          parentKind: data['parentKind'],
          parentId: data['parentId'],
          sourcePath: plan['sourcePath'],
          mime: data['mime'],
          order: data['order'],
        );
      } on FamilyApiException catch (e) {
        if (e.status == 401 || e.status == 403 || e.retryLimited) rethrow;
        errors++;
      } catch (_) {
        errors++;
      }
    }
    return {...await poll(), 'uploadErrors': errors};
  }

  /// Called after data sync. A failed page never advances its cursor, so its
  /// successful earlier receipts are replayable without duplicating files.
  Future<FamilyJson> poll() async {
    final temporary = await _pollTemporary();
    if (!enableDrive || api is! FamilyDriveApi) return temporary;
    final persistent = await _pollDrive();
    return {
      ...temporary,
      'downloaded': (temporary['downloaded'] as int) + persistent,
    };
  }

  Future<int> _pollDrive() => _run(() async {
    final drive = api as FamilyDriveApi;
    var checkedMode = false;
    final instant = now();
    _driveMissUntil.removeWhere((_, expiry) => !expiry.isAfter(instant));
    final versions = familyMap(_view()['versions']);
    final keys =
        versions.keys.where((key) => key.startsWith('attachment:')).toList()
          ..sort();
    final cursor = _state!['driveAfter'] as String? ?? '';
    final ordered = [
      ...keys.where((k) => k.compareTo(cursor) > 0),
      ...keys.where((k) => k.compareTo(cursor) <= 0),
    ];
    var downloaded = 0, requests = 0;
    for (final key in ordered) {
      final record = familyMap(versions[key]);
      if (record['deleted'] == true) continue;
      await familyValidateVersion(record);
      final value = familyMap(record['value']), data = familyMap(value['data']);
      final id = value['recordId'] as String,
          revision = record['revision'] as int;
      final prior = familyMap(_state!['links'])[id];
      if (prior != null) {
        final link = familyMap(prior);
        if (link['revision'] == revision &&
            link['path'] is String &&
            await _matches(
              link['path'] as String,
              data['sha'] as String,
              data['bytes'] as int,
            )) {
          continue;
        }
      }
      // A deleted/archived parent is not a candidate for download.
      final parentKey = await familyRecordKey(
        data['parentKind'] as String,
        data['parentId'] as String,
      );
      final parent = versions['${data['parentKind']}:$parentKey'];
      if (parent == null || familyMap(parent)['deleted'] == true) continue;
      final wire = {
        ...binding.wire,
        'animal': binding.animalId,
        'attachmentId': id,
        'attachmentRevision': revision,
        'sha': data['sha'],
        'bytes': data['bytes'],
      };
      final missKey = '$key:$revision:${data['sha']}';
      if (_driveMissUntil[missKey]?.isAfter(instant) == true) continue;
      if (!checkedMode) {
        final status = await api.call('drive/status', _wire);
        if (status['mode'] == 'temporary') return downloaded;
        if (status['mode'] != 'drive') {
          throw const FormatException('Invalid storage mode');
        }
        checkedMode = true;
      }
      final located = await api.call('drive/locate', wire);
      requests++;
      if (located['mode'] == 'drive' &&
          (located['state'] == 'missing' || located['state'] == 'pending')) {
        // A newly published attachment may still be uploading. Limit repeated
        // metadata polls, while allowing local version changes immediately.
        if (_driveMissUntil.length >= 200) {
          _driveMissUntil.remove(_driveMissUntil.keys.first);
        }
        _driveMissUntil[missKey] = instant.add(
          Duration(minutes: located['state'] == 'missing' ? 3 : 2),
        );
      }
      if (located['mode'] == 'drive' && located['state'] == 'ready') {
        final b = familyMap(located['binding']);
        final event = {
          'binding': b,
          'animal': binding.animalId,
          'sha': data['sha'],
          'bytes': data['bytes'],
          'chunkBytes': 512000,
        };
        if (await _descriptor(event) == null) continue;
        final sha = data['sha'] as String, size = data['bytes'] as int;
        final ext = _extensions[data['mime']];
        if (ext == null) throw StateError('family_attachment_unsupported_type');
        await directory.create(recursive: true);
        final root = await directory.resolveSymbolicLinks();
        final dest = File(p.join(root, '$sha.$ext'));
        final type = await FileSystemEntity.type(dest.path, followLinks: false);
        if (type != FileSystemEntityType.notFound &&
            type != FileSystemEntityType.file) {
          throw StateError('family_attachment_unsafe_path');
        }
        if (type == FileSystemEntityType.notFound) {
          final bytes = await drive.getDriveFile(wire, size);
          if (bytes.length != size || await _sha(bytes) != sha) {
            throw StateError('family_attachment_checksum_mismatch');
          }
          final part = File(p.join(root, '$sha.${newRecordId()}.part'));
          var created = false;
          try {
            await part.create(exclusive: true);
            created = true;
            await part.writeAsBytes(bytes, flush: true);
            if (await dest.exists()) {
              throw StateError('family_attachment_destination_conflict');
            }
            await part.rename(dest.path);
          } finally {
            if (created && await part.exists()) await part.delete();
          }
        }
        if (!await _matches(dest.path, sha, size)) {
          throw StateError('family_attachment_destination_conflict');
        }
        final check = await api.call('drive/locate', wire);
        if (check['mode'] != 'drive' ||
            check['state'] != 'ready' ||
            await _descriptor({...event, 'binding': check['binding']}) ==
                null) {
          throw StateError('family_attachment_not_available');
        }
        await _link(b, data, dest.path);
        downloaded++;
      }
      await _save({..._state!, 'driveAfter': key});
      if (requests >= 20) break;
    }
    return downloaded;
  });

  Future<FamilyJson> _pollTemporary() => _run(() async {
    _view();
    var downloaded = 0, unavailable = 0;
    for (var page = 0; page < 20; page++) {
      final after = _state!['cursor'] as int;
      final r = await api.call('transfers/changes', {..._wire, 'after': after});
      final events = r['changes'] as List, cursor = r['cursor'];
      if (cursor is! int ||
          cursor < after ||
          (r['hasMore'] == true && cursor == after)) {
        throw const FormatException('Invalid attachment cursor');
      }
      final seen = <String>{};
      for (final raw in events) {
        final event = familyMap(raw);
        if (!seen.add(event['id'] as String) ||
            event['binding'] == null ||
            event['sender'] == true ||
            event['acknowledged'] == true) {
          continue;
        }
        final descriptor = await _descriptor(event);
        if (descriptor == null) continue;
        if (event['currentState'] == 'ready') {
          if (await _receive(event, descriptor)) downloaded++;
        } else if ([
          'expired',
          'delivered',
          'superseded',
          'cancelled',
        ].contains(event['currentState'])) {
          unavailable++;
          final b = familyMap(event['binding']);
          await _save({
            ..._state!,
            'unavailable': {
              ...familyMap(_state!['unavailable'] ?? {}),
              b['attachmentId'] as String: {
                'revision': b['revision'],
                'state': event['currentState'],
              },
            },
          });
        }
      }
      await _save({..._state!, 'cursor': cursor});
      if (r['hasMore'] != true) {
        return {'downloaded': downloaded, 'unavailable': unavailable};
      }
    }
    return {
      'downloaded': downloaded,
      'unavailable': unavailable,
      'hasMore': true,
    };
  });

  Future<bool> _receive(FamilyJson event, FamilyJson data) async {
    final id = event['id'] as String, b = familyMap(event['binding']);
    if (!RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(id)) {
      throw const FormatException('Invalid transfer id');
    }
    final initial = await api.call('transfers/status', {..._wire, 'id': id});
    if (initial['acknowledged'] == true) return false;
    if (await _descriptor(initial) == null ||
        initial['currentState'] != 'ready') {
      throw StateError('family_attachment_not_available');
    }
    final sha = data['sha'] as String,
        size = data['bytes'] as int,
        chunk = event['chunkBytes'] as int;
    final ext = _extensions[data['mime']];
    if (ext == null ||
        data['parentKind'] == 'profile' &&
            !(data['mime'] as String).startsWith('image/')) {
      throw StateError('family_attachment_unsupported_type');
    }
    await directory.create(recursive: true);
    final root = await directory.resolveSymbolicLinks();
    final dest = File(p.join(root, '$sha.$ext')),
        part = File(p.join(root, '$sha.$id.part'));
    for (final f in [dest, part]) {
      final type = await FileSystemEntity.type(f.path, followLinks: false);
      if (type != FileSystemEntityType.notFound &&
          type != FileSystemEntityType.file) {
        throw StateError('family_attachment_unsafe_path');
      }
    }
    if (await dest.exists()) {
      if (!await _matches(dest.path, sha, size)) {
        throw StateError('family_attachment_destination_conflict');
      }
    } else {
      var offset = await part.exists() ? await part.length() : 0;
      if (offset > size || (offset != size && offset % chunk != 0)) {
        await part.delete();
        offset = 0;
      }
      final file = await part.open(mode: FileMode.append);
      try {
        while (offset < size) {
          _view();
          final bytes = await api.getChunk(
            binding.familyId,
            id,
            offset ~/ chunk,
            min(chunk, size - offset),
          );
          if (bytes.length != min(chunk, size - offset)) {
            throw const FormatException('Invalid chunk length');
          }
          await file.writeFrom(bytes);
          await file.flush();
          offset += bytes.length;
        }
      } finally {
        await file.close();
      }
      if (!await _matches(part.path, sha, size)) {
        await part.delete();
        throw StateError('family_attachment_checksum_mismatch');
      }
      if (await dest.exists()) {
        throw StateError('family_attachment_destination_conflict');
      }
      await part.rename(dest.path);
    }
    final status = await api.call('transfers/status', {..._wire, 'id': id});
    if (await _descriptor(status) == null ||
        status['currentState'] != 'ready') {
      throw StateError('family_attachment_not_available');
    }
    await _link(b, data, dest.path);
    _view();
    // ACK strictly after hash verification, persisted association and journal.
    final ack = await api.call('transfers/ack', {
      ..._wire,
      'id': id,
      'sha': sha,
    });
    if (ack['acknowledged'] != true) {
      throw const FormatException('Invalid attachment ACK');
    }
    return true;
  }

  Future<void> _link(FamilyJson b, FamilyJson data, String path) async {
    final before = await archive.readAnimal(binding.localId);
    if (before == null) throw StateError('family_attachment_parent_missing');
    final kind = data['parentKind'] as String,
        parent = data['parentId'] as String,
        id = b['attachmentId'] as String;
    final existingPaths = _paths(before, kind, parent),
        oldRaw = familyMap(_state!['links'])[id];
    final old = oldRaw == null ? null : familyMap(oldRaw);
    final after = familyCopy(before);
    String selected = path;
    bool managed = true;
    for (final prior in existingPaths) {
      if (await _matches(prior, data['sha'] as String, data['bytes'] as int)) {
        selected = prior;
        managed =
            prior == path || (old?['managed'] == true && old?['path'] == prior);
        break;
      }
    }
    if (!existingPaths.contains(selected)) {
      final sharedPath = familyMap(_state!['links']).entries.any(
        (e) => e.key != id && familyMap(e.value)['path'] == old?['path'],
      );
      final replace =
          !sharedPath &&
          old?['managed'] == true &&
          existingPaths.contains(old?['path']);
      if (kind == 'profile') {
        if (existingPaths.isNotEmpty && !replace) {
          throw StateError('family_attachment_photo_review');
        }
        after['photoPath'] = selected;
      } else {
        final entries = (after['entries'] as List).map(familyMap).toList();
        final entry = entries.firstWhere((e) => e['id'] == parent);
        if (replace && entry['path'] == old!['path']) {
          entry['path'] = selected;
        } else if (replace) {
          entry['extraPaths'] = (entry['extraPaths'] as List? ?? [])
              .map((x) => x == old!['path'] ? selected : x)
              .toList();
        } else if (entry['path'] == null) {
          entry['path'] = selected;
        } else {
          entry['extraPaths'] = [
            ...(entry['extraPaths'] as List? ?? []),
            selected,
          ];
        }
        after['entries'] = entries;
      }
    }
    if (!await archive.compareAndApply(binding.localId, before, after) ||
        !await _matches(
          selected,
          data['sha'] as String,
          data['bytes'] as int,
        )) {
      throw StateError('family_attachment_local_review');
    }
    final missing = familyMap(_state!['unavailable'] ?? {})..remove(id);
    await _save({
      ..._state!,
      'unavailable': missing,
      'links': {
        ...familyMap(_state!['links']),
        id: {'path': selected, 'managed': managed, 'revision': b['revision']},
      },
    });
  }

  /// Local UI diagnostic; does not expose file paths or account tokens.
  FamilyJson attachmentStatus() => familyCopy({
    'unavailable': _state?['unavailable'] ?? {},
    'pendingUploads': familyMap(_state?['uploads'] ?? {}).values
        .where((v) => familyMap(v)['done'] != true)
        .length,
  });

  Future<void> close() async {
    if (_busy) throw StateError('family_attachment_busy');
    _closed = true;
    await journal.close();
  }
}

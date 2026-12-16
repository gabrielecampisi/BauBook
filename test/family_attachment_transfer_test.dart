import 'dart:io';
import 'dart:typed_data';

import 'package:baubook/family/family_api.dart';
import 'package:baubook/family/family_attachment_transfer.dart';
import 'package:baubook/family/family_records.dart';
import 'package:baubook/family/family_sync.dart';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';

import 'family_sync_test.dart' show MemoryArchive, MemoryJournal, dog;

class _FilesApi implements FamilyTransferApi {
  _FilesApi(this.event, this.bytes);
  final FamilyJson event;
  final Uint8List bytes;
  bool failSecond = false, corrupt = false;
  int acks = 0;
  final reads = <int>[];
  @override
  Future<FamilyJson> call(String action, FamilyJson data) async {
    switch (action) {
      case 'transfers/changes':
        return {
          'changes': data['after'] == 0 ? [event] : [],
          'cursor': 1,
          'hasMore': false,
        };
      case 'transfers/status':
        return {...event, 'acknowledged': acks > 0};
      case 'transfers/ack':
        acks++;
        return {...event, 'acknowledged': true};
      default:
        throw StateError(action);
    }
  }

  @override
  Future<Uint8List> getChunk(
    String family,
    String transfer,
    int index,
    int expectedBytes,
  ) async {
    reads.add(index);
    if (index == 1 && failSecond) {
      failSecond = false;
      throw const SocketException('synthetic interruption');
    }
    final result = Uint8List.fromList(
      bytes.sublist(index * 4, index * 4 + expectedBytes),
    );
    if (corrupt) result[0] ^= 1;
    return result;
  }

  @override
  Future<void> putChunk(
    String family,
    String transfer,
    int index,
    Uint8List bytes,
  ) async => throw StateError('unexpected upload');
}

class _UploadApi implements FamilyTransferApi {
  FamilyJson? begin;
  int pushes = 0;
  bool failSecond = true;
  final chunks = <int>[];
  @override
  Future<FamilyJson> call(String action, FamilyJson data) async {
    if (action == 'push') {
      pushes++;
      return {'revision': 3};
    }
    if (action == 'transfers/begin') {
      if (begin != null) expect(data, begin);
      begin = familyCopy(data);
    }
    if (action == 'transfers/begin' || action == 'transfers/commit') {
      return {
        'id': begin!['id'],
        'binding': {'scopeId': 1, 'attachmentId': 'new', 'revision': 3},
        'sha': begin!['sha'],
        'bytes': begin!['bytes'],
        'chunkBytes': 4,
        'state': action == 'transfers/begin' ? 'uploading' : 'ready',
      };
    }
    throw StateError(action);
  }

  @override
  Future<void> putChunk(String f, String t, int index, Uint8List bytes) async {
    chunks.add(index);
    if (index == 1 && failSecond) {
      failSecond = false;
      throw const SocketException('synthetic interruption');
    }
  }

  @override
  Future<Uint8List> getChunk(String f, String t, int i, int n) async =>
      throw StateError('unexpected download');
}

class _DriveUploadApi extends _UploadApi implements FamilyDriveApi {
  _DriveUploadApi(this.failure) {
    failSecond = false;
  }
  String? failure;
  int driveUploads = 0, locates = 0;
  @override
  Future<FamilyJson> call(String action, FamilyJson data) async {
    if (action == 'drive/locate') {
      locates++;
      return {'mode': 'drive', 'state': 'missing'};
    }
    return super.call(action, data);
  }

  @override
  Future<void> putDriveFile(FamilyJson binding, Uint8List bytes) async {
    driveUploads++;
    final error = failure;
    failure = null;
    if (error != null) throw FamilyApiException(error, 400);
  }

  @override
  Future<Uint8List> getDriveFile(FamilyJson binding, int expectedBytes) async =>
      throw StateError('unexpected Drive download');
}

class _DriveDownloadApi extends _FilesApi implements FamilyDriveApi {
  _DriveDownloadApi(super.event, super.bytes);
  int downloads = 0, locates = 0, statuses = 0;
  String locationState = 'ready';
  @override
  Future<FamilyJson> call(String action, FamilyJson data) async {
    if (action == 'drive/status') {
      statuses++;
      return {'mode': 'drive'};
    }
    if (action == 'drive/locate') {
      locates++;
      return {
        'mode': 'drive',
        'state': locationState,
        'binding': event['binding'],
      };
    }
    if (action == 'transfers/changes') {
      return {'changes': [], 'cursor': 0, 'hasMore': false};
    }
    return super.call(action, data);
  }

  @override
  Future<Uint8List> getDriveFile(FamilyJson binding, int expectedBytes) async {
    downloads++;
    final value = Uint8List.fromList(bytes);
    if (corrupt) value[0] ^= 1;
    return value;
  }

  @override
  Future<void> putDriveFile(FamilyJson binding, Uint8List bytes) async =>
      throw StateError('unexpected Drive upload');
}

class _RejectingArchive extends MemoryArchive {
  bool reject = false;
  @override
  Future<bool> compareAndApply(
    String id,
    FamilyJson? before,
    FamilyJson? after,
  ) async => reject ? false : super.compareAndApply(id, before, after);
}

void main() {
  late Directory dir;
  late _RejectingArchive archive;
  late _FilesApi api;
  late MemoryJournal journal;
  late FamilyJson view;
  late FamilyAttachmentTransfer transfer;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('bb-file-test');
    archive = _RejectingArchive();
    archive.animals['local'] = dog('local').toJson();
    journal = MemoryJournal();
    final bytes = Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8, 9]);
    final sha = (await Sha256().hash(bytes)).bytes
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
    final key = await familyRecordKey('attachment', 'photo');
    final data = {
      'parentKind': 'profile',
      'parentId': 'profile',
      'mime': 'image/jpeg',
      'order': 0,
      'sha': sha,
      'bytes': bytes.length,
    };
    final bind = {
      'scopeId': 1,
      'recordKey': key,
      'revision': 2,
      'attachmentId': 'photo',
      ...data,
    };
    view = {
      'cursor': 2,
      'permission': 'write',
      'deviceId': 'a',
      'versions': {
        'attachment:$key': {
          'kind': 'attachment',
          'recordKey': key,
          'revision': 2,
          'deleted': false,
          'schemaVersion': 1,
          'value': {'recordId': 'photo', 'data': data},
        },
      },
    };
    api = _FilesApi({
      'id': 'transfer',
      'binding': bind,
      'animal': 'remote',
      'sha': sha,
      'bytes': bytes.length,
      'chunkBytes': 4,
      'currentState': 'ready',
      'sender': false,
      'acknowledged': false,
    }, bytes);
    transfer = FamilyAttachmentTransfer(
      binding: const FamilyBinding(
        familyId: 'family',
        accountId: 'account',
        animalId: 'remote',
        scopeId: 1,
        accessId: 0,
        localId: 'local',
        received: true,
      ),
      api: api,
      journal: journal,
      archive: archive,
      view: () => view,
      directory: dir,
    );
  });
  tearDown(() async {
    await transfer.close();
    await dir.delete(recursive: true);
  });
  test('download resumes partial file, ACK only after persistence, original never touched', () async {
    api.failSecond = true;
    await expectLater(transfer.poll(), throwsA(isA<SocketException>()));
    expect(api.acks, 0);
    expect(journal.state!['cursor'], 0);
    expect(archive.animals['local']!['photoPath'], isNull);
    await transfer.poll();
    expect(api.reads, [0, 1, 1, 2]);
    expect(api.acks, 1);
    expect(
      await File(archive.animals['local']!['photoPath'] as String)
          .readAsBytes(),
      api.bytes,
    );
    expect(journal.state!['cursor'], 1);
  });
  test('corrupt bytes never linked or acknowledged', () async {
    api.corrupt = true;
    await expectLater(transfer.poll(), throwsStateError);
    expect(api.acks, 0);
    expect(archive.animals['local']!['photoPath'], isNull);
    expect(journal.state!['cursor'], 0);
  });
  test(
    'failed archive write blocks ACK and retries without downloading again',
    () async {
      archive.reject = true;
      await expectLater(transfer.poll(), throwsStateError);
      expect(api.acks, 0);
      expect(api.reads, [0, 1, 2]);
      archive.reject = false;
      await transfer.poll();
      expect(api.reads, [0, 1, 2]);
      expect(api.acks, 1);
    },
  );
  test('existing different original photo is not replaced or ACKed', () async {
    final original = File('${dir.path}/original.jpg');
    await original.writeAsBytes([42]);
    archive.animals['local']!['photoPath'] = original.path;
    await expectLater(transfer.poll(), throwsStateError);
    expect(archive.animals['local']!['photoPath'], original.path);
    expect(await original.readAsBytes(), [42]);
    expect(api.acks, 0);
  });
  test(
    'upload retries stable mutation/transfer and skips confirmed chunks',
    () async {
      final source = File('${dir.path}/source.jpg');
      await source.writeAsBytes([1, 2, 3, 4, 5, 6, 7, 8, 9]);
      archive.animals['local']!['photoPath'] = source.path;
      final remote = _UploadApi(), uj = MemoryJournal();
      final sender = FamilyAttachmentTransfer(
        binding: transfer.binding,
        api: remote,
        journal: uj,
        archive: archive,
        view: () => view,
        directory: dir,
      );
      Future<FamilyJson> send() => sender.publishLocal(
        attachmentId: 'new',
        parentKind: 'profile',
        parentId: 'profile',
        sourcePath: source.path,
        mime: 'image/jpeg',
        order: 0,
      );
      try {
        await expectLater(send(), throwsA(isA<SocketException>()));
        expect(remote.pushes, 1);
        expect((await send())['state'], 'uploaded');
        expect(remote.pushes, 1);
        expect(remote.chunks, [0, 1, 1, 2]);
        expect((await send())['state'], 'unchanged');
        expect(await source.readAsBytes(), [1, 2, 3, 4, 5, 6, 7, 8, 9]);
      } finally {
        await sender.close();
      }
    },
  );
  test('uncertain Drive upload never switches to Cloudflare; retry keeps route pinned', () async {
    final source = File('${dir.path}/drive-source.jpg');
    await source.writeAsBytes(api.bytes);
    archive.animals['local']!['photoPath'] = source.path;
    final remote = _DriveUploadApi('DRIVE_RETRY'), uj = MemoryJournal();
    final sender = FamilyAttachmentTransfer(
      binding: transfer.binding,
      api: remote,
      journal: uj,
      archive: archive,
      view: () => view,
      directory: dir,
      enableDrive: true,
    );
    Future<FamilyJson> send() => sender.publishLocal(
      attachmentId: 'new',
      parentKind: 'profile',
      parentId: 'profile',
      sourcePath: source.path,
      mime: 'image/jpeg',
      order: 0,
    );
    try {
      await expectLater(send(), throwsA(isA<FamilyApiException>()));
      expect(remote.chunks, isEmpty);
      expect((await send())['storage'], 'drive');
      expect(remote.driveUploads, 2);
      expect(remote.locates, 1);
      expect(remote.pushes, 1);
      expect(remote.chunks, isEmpty);
    } finally {
      await sender.close();
    }
  });
  test(
    'confirmed pre-write Drive failure enables temporary transfer',
    () async {
      final source = File('${dir.path}/fallback-source.jpg');
      await source.writeAsBytes(api.bytes);
      archive.animals['local']!['photoPath'] = source.path;
      final remote = _DriveUploadApi('DRIVE_FALLBACK_ALLOWED'),
          uj = MemoryJournal();
      final sender = FamilyAttachmentTransfer(
        binding: transfer.binding,
        api: remote,
        journal: uj,
        archive: archive,
        view: () => view,
        directory: dir,
        enableDrive: true,
      );
      try {
        expect(
          (await sender.publishLocal(
            attachmentId: 'new',
            parentKind: 'profile',
            parentId: 'profile',
            sourcePath: source.path,
            mime: 'image/jpeg',
            order: 0,
          ))['state'],
          'uploaded',
        );
        expect(remote.driveUploads, 1);
        expect(remote.chunks, [0, 1, 2]);
        expect(
          familyMap(familyMap(uj.state!['uploads'])['new'])['storage'],
          'temporary',
        );
      } finally {
        await sender.close();
      }
    },
  );
  test(
    'persistent Drive download validates bytes and does not ACK or re-download',
    () async {
      final parent = await familyRecordKey('profile', 'profile');
      view['versions'] = {
        ...familyMap(view['versions']),
        'profile:$parent': {'deleted': false},
      };
      final remote = _DriveDownloadApi(api.event, api.bytes)..corrupt = true;
      final receiver = FamilyAttachmentTransfer(
        binding: transfer.binding,
        api: remote,
        journal: MemoryJournal(),
        archive: archive,
        view: () => view,
        directory: dir,
        enableDrive: true,
      );
      try {
        await expectLater(receiver.poll(), throwsStateError);
        expect(archive.animals['local']!['photoPath'], isNull);
        remote.corrupt = false;
        expect((await receiver.poll())['downloaded'], 1);
        expect(
          await File(archive.animals['local']!['photoPath'] as String)
              .readAsBytes(),
          api.bytes,
        );
        expect((await receiver.poll())['downloaded'], 0);
        expect(remote.downloads, 2);
        expect(remote.acks, 0);
      } finally {
        await receiver.close();
      }
    },
  );
  test('missing Drive metadata is rechecked only after cooldown', () async {
    var clock = DateTime.utc(2026, 12, 15);
    final parent = await familyRecordKey('profile', 'profile');
    view['versions'] = {
      ...familyMap(view['versions']),
      'profile:$parent': {'deleted': false},
    };
    final remote = _DriveDownloadApi(api.event, api.bytes)
      ..locationState = 'missing';
    final receiver = FamilyAttachmentTransfer(
      binding: transfer.binding,
      api: remote,
      journal: MemoryJournal(),
      archive: archive,
      view: () => view,
      directory: dir,
      enableDrive: true,
      now: () => clock,
    );
    try {
      expect((await receiver.poll())['downloaded'], 0);
      expect(remote.locates, 1);
      expect(remote.statuses, 1);
      remote.locationState = 'ready';
      clock = clock.add(const Duration(minutes: 2));
      expect((await receiver.poll())['downloaded'], 0);
      expect(remote.locates, 1);
      expect(remote.statuses, 1);
      clock = clock.add(const Duration(minutes: 1));
      expect((await receiver.poll())['downloaded'], 1);
      // One initial miss, then locate before download and revalidate the
      // current grant/version before linking the verified file locally.
      expect(remote.locates, 3);
      expect(remote.statuses, 2);
      expect(remote.downloads, 1);
      // Once linked, a valid local copy needs no further Drive requests.
      expect((await receiver.poll())['downloaded'], 0);
      expect(remote.locates, 3);
      expect(remote.statuses, 2);
      expect(remote.downloads, 1);
    } finally {
      await receiver.close();
    }
  });
}

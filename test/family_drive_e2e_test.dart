import 'dart:convert';
import 'dart:io';

import 'package:baubook/family/family_api.dart';
import 'package:baubook/family/family_attachment_transfer.dart';
import 'package:baubook/family/family_records.dart';
import 'package:baubook/family/family_sync.dart';
import 'package:baubook/record_id.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/io_client.dart';

import 'family_sync_test.dart' show MemoryArchive, MemoryJournal, dog;

class _RealHttp extends HttpOverrides {}

void main() {
  const enabled = bool.fromEnvironment('FAMILY_DRIVE_E2E');
  test('F3.3 local OAuth fixture, persistent Drive transport, fallback after disconnect', () async {
    await HttpOverrides.runWithHttpOverrides(() async {
      final origin = Uri.parse('http://127.0.0.1:8795');
      final fixtureClient = IOClient(HttpClient());
      final dir = await Directory.systemTemp.createTemp('bb-drive-e2e');
      final clients = <FamilyHttpApi>[],
          syncs = <FamilySyncController>[],
          attachments = <FamilyAttachmentTransfer>[];
      try {
        final response = await fixtureClient.post(origin.resolve('/fixture'));
        expect(response.statusCode, 200);
        final fixture = familyMap(familyMap(jsonDecode(response.body))['data']);
        final owner = familyMap(fixture['owner']),
            second = familyMap(fixture['second']),
            member = familyMap(fixture['member']);
        FamilyHttpApi api(FamilyJson account) {
          final result = FamilyHttpApi(
            origin,
            account['session'] as String,
            allowLoopback: true,
            client: IOClient(HttpClient()),
          );
          clients.add(result);
          return result;
        }

        final oa = api(owner), ob = api(second), ma = api(member);
        final a = MemoryArchive(), b = MemoryArchive(), c = MemoryArchive();
        final memberId = newRecordId();
        await ma.call('devices/register', {'deviceId': memberId});
        FamilySyncController connect(
          FamilyJson account,
          FamilyHttpApi api,
          MemoryArchive archive,
          int access,
          bool received,
          String installation,
        ) {
          final s = FamilySyncController(
            binding: FamilyBinding(
              familyId: fixture['familyId'],
              accountId: account['accountId'],
              animalId: fixture['animal'],
              scopeId: fixture['scopeId'],
              accessId: access,
              localId: 'local',
              received: received,
            ),
            api: api,
            archive: archive,
            journal: MemoryJournal(),
            installationId: installation,
          );
          syncs.add(s);
          return s;
        }

        FamilyAttachmentTransfer transfer(
          FamilySyncController sync,
          FamilyHttpApi api,
          MemoryArchive archive,
          String folder,
        ) {
          final t = FamilyAttachmentTransfer(
            binding: sync.binding,
            api: api,
            journal: MemoryJournal(),
            archive: archive,
            view: sync.attachmentView,
            directory: Directory('${dir.path}/$folder'),
            enableDrive: true,
          );
          attachments.add(t);
          return t;
        }

        final original = File('${dir.path}/original.jpg');
        final data = List<int>.generate(600000, (i) => i % 251);
        await original.writeAsBytes(data);
        a.animals['local'] = (dog('local')..photoPath = original.path).toJson();
        final sa = connect(owner, oa, a, 0, false, newRecordId());
        await sa.startInitialPublication();
        expect(sa.status, FamilySyncStatus.upToDate, reason: sa.issue);
        final family = {'familyId': fixture['familyId']};
        final start = await oa.call('drive/start', family);
        expect(
          Uri.parse(start['authorizationUrl'] as String).host,
          'accounts.google.com',
        );
        final state = start['state'] as String;
        expect(
          (await oa.call('drive/finish', {...family, 'state': state}))['state'],
          'pending',
        );
        // Real workerd callback routing, synthetic authorization code; do not open Google.
        final callback = await fixtureClient.get(
          origin.resolve(
            '/v1/drive/callback?state=$state&code=synthetic-consent',
          ),
        );
        expect(callback.statusCode, 200);
        expect(
          (await oa.call('drive/finish', {...family, 'state': state}))['state'],
          'connected',
        );
        final sb = connect(second, ob, b, 0, true, newRecordId());
        await sb.syncNow();
        expect(sb.status, FamilySyncStatus.upToDate, reason: sb.issue);
        final manifest = await ma.call('manifest', {
          'familyId': fixture['familyId'],
        });
        final scope = familyMap((manifest['animals'] as List).single);
        final sc = connect(member, ma, c, scope['accessId'], true, memberId);
        await sc.syncNow();
        expect(sc.status, FamilySyncStatus.upToDate, reason: sc.issue);
        final ta = transfer(sa, oa, a, 'a'),
            tb = transfer(sb, ob, b, 'b'),
            tc = transfer(sc, ma, c, 'c');
        sb.attachmentSync = () async {
          await tb.poll();
        };
        sc.attachmentSync = () async {
          await tc.poll();
        };
        final attachmentId = newRecordId();
        final sent = await ta.publishLocal(
          attachmentId: attachmentId,
          parentKind: 'profile',
          parentId: 'profile',
          sourcePath: original.path,
          mime: 'image/jpeg',
          order: 0,
        );
        expect(sent['state'], 'uploaded');
        expect(sent['storage'], 'drive');
        expect(
          (await oa.call('transfers/quota', {
            'familyId': fixture['familyId'],
          }))['usedBytes'],
          0,
        );
        await sb.syncNow();
        expect(sb.attachmentIssue, isNull);
        expect(
          await File(b.animals['local']!['photoPath'] as String).readAsBytes(),
          data,
        );
        expect(
          (await oa.call('transfers/quota', {
            'familyId': fixture['familyId'],
          }))['usedBytes'],
          0,
        );
        await sc.syncNow();
        expect(sc.attachmentIssue, isNull);
        expect(
          await File(c.animals['local']!['photoPath'] as String).readAsBytes(),
          data,
        );
        expect(
          (await oa.call('transfers/quota', {
            'familyId': fixture['familyId'],
          }))['usedBytes'],
          0,
        );
        await sa.syncNow();
        expect(
          (await ta.publishLocal(
            attachmentId: attachmentId,
            parentKind: 'profile',
            parentId: 'profile',
            sourcePath: original.path,
            mime: 'image/jpeg',
            order: 0,
          ))['state'],
          'unchanged',
        );
        // Replacement uses the same logical record, a new hash/revision and
        // new managed path; downloaded originals are never physically deleted.
        final oldPath = b.animals['local']!['photoPath'] as String;
        expect(
          (await oa.call('drive/disconnect', family))['mode'],
          'temporary',
        );
        await original.writeAsBytes([1, 2, 3, 4, 5]);
        await ta.publishLocal(
          attachmentId: attachmentId,
          parentKind: 'profile',
          parentId: 'profile',
          sourcePath: original.path,
          mime: 'image/jpeg',
          order: 0,
        );
        expect((await oa.call('transfers/quota', family))['usedBytes'], 5);
        await sb.syncNow();
        await sc.syncNow();
        expect(sb.attachmentIssue, isNull);
        expect(sc.attachmentIssue, isNull);
        expect(
          await File(b.animals['local']!['photoPath'] as String).readAsBytes(),
          [1, 2, 3, 4, 5],
        );
        expect(await File(oldPath).readAsBytes(), data);
        expect(
          (await oa.call('transfers/quota', {
            'familyId': fixture['familyId'],
          }))['usedBytes'],
          0,
        );
      } finally {
        for (final s in syncs) {
          await s.close();
        }
        for (final a in attachments) {
          await a.close();
        }
        for (final c in clients) {
          c.close();
        }
        fixtureClient.close();
        await dir.delete(recursive: true);
      }
    }, _RealHttp());
  }, skip: !enabled);
}

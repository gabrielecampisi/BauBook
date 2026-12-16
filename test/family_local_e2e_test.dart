import 'dart:convert';
import 'dart:io';

import 'package:baubook/family/family_api.dart';
import 'package:baubook/family/family_records.dart';
import 'package:baubook/family/family_sync.dart';
import 'package:baubook/record_id.dart';
import 'package:baubook/store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/io_client.dart';

import 'family_sync_test.dart' show MemoryArchive, MemoryJournal, dog;

class _RealHttp extends HttpOverrides {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const enabled = bool.fromEnvironment('FAMILY_LOCAL_E2E');
  test('real local D1: publication and synchronization across two owner devices and a member', () async {
    await HttpOverrides.runWithHttpOverrides(() async {
      final origin = Uri.parse('http://127.0.0.1:8792');
      final fixtureClient = IOClient(HttpClient());
      final clients = <FamilyHttpApi>[];
      final controllers = <FamilySyncController>[];
      final a = AppStore();
      final memberInstallation = newRecordId();
      try {
        final response = await fixtureClient.post(origin.resolve('/fixture'));
        expect(response.statusCode, 200);
        final fixture = familyMap(familyMap(jsonDecode(response.body))['data']);
        final owner = familyMap(fixture['owner']);
        final second = familyMap(fixture['second']);
        final member = familyMap(fixture['member']);
        expect(owner['accountId'], second['accountId']);
        expect(owner['session'], isNot(second['session']));
        final b = MemoryArchive(), c = MemoryArchive();
        final selected = dog('local')..ownerName = 'Local only';
        final privatePet = dog('private')..name = 'Unshared synthetic pet';
        SharedPreferences.setMockInitialValues({
          'auto_backup_enabled': false,
          'dogs_v1': jsonEncode([selected.toJson(), privatePet.toJson()]),
        });
        FlutterSecureStorage.setMockInitialValues({});
        await a.load();
        final ja = MemoryJournal(), jb = MemoryJournal(), jc = MemoryJournal();
        FamilyHttpApi api(FamilyJson account) {
          final client = FamilyHttpApi(
            origin,
            account['session'] as String,
            allowLoopback: true,
            client: IOClient(HttpClient()),
          );
          clients.add(client);
          return client;
        }

        final oa = api(owner), ob = api(second), ma = api(member);
        FamilySyncController connect(
          FamilyJson account,
          FamilyHttpApi api,
          FamilyArchive archive,
          MemoryJournal journal,
          int access,
          bool received,
        ) {
          final controller = FamilySyncController(
            api: api,
            journal: journal,
            archive: archive,
            installationId: account['accountId'] == member['accountId']
                ? memberInstallation
                : newRecordId(),
            binding: FamilyBinding(
              familyId: fixture['familyId'],
              accountId: account['accountId'],
              animalId: fixture['animal'],
              scopeId: fixture['scopeId'],
              accessId: access,
              localId: 'local',
              received: received,
            ),
          );
          controllers.add(controller);
          return controller;
        }

        final ownerA = connect(owner, oa, a, ja, 0, false);
        await ma.call('devices/register', {'deviceId': memberInstallation});
        final hidden = await ma.call('manifest', {
          'familyId': fixture['familyId'],
        });
        expect(hidden['animals'], isEmpty);
        await ownerA.startInitialPublication();
        expect(ownerA.status, FamilySyncStatus.upToDate, reason: ownerA.issue);
        final ownerB = connect(second, ob, b, jb, 0, true);
        await ownerB.syncNow();
        expect(ownerB.status, FamilySyncStatus.upToDate, reason: ownerB.issue);
        expect(ja.state!['deviceId'], isNot(jb.state!['deviceId']));
        final devices = await oa.call('devices/list', {});
        expect(devices['devices'], hasLength(2));
        expect(b.animals['local']!['ownerName'], isEmpty);
        final manifest = await ma.call('manifest', {
          'familyId': fixture['familyId'],
        });
        final memberScope = familyMap((manifest['animals'] as List).single);
        final memberC = connect(
          member,
          ma,
          c,
          jc,
          memberScope['accessId'],
          true,
        );
        await memberC.syncNow();
        expect(
          memberC.status,
          FamilySyncStatus.upToDate,
          reason: memberC.issue,
        );
        b.animals['local']!['name'] = 'Synthetic second device';
        await ownerB.syncNow();
        expect(ownerB.status, FamilySyncStatus.upToDate, reason: ownerB.issue);
        await ownerA.syncNow();
        await memberC.syncNow();
        expect(
          (await a.readAnimal('local'))!['name'],
          'Synthetic second device',
        );
        expect(c.animals['local']!['name'], 'Synthetic second device');
        expect((await a.readAnimal('local'))!['ownerName'], 'Local only');
        expect(ja.state!['cursor'], jb.state!['cursor']);
        expect(jb.state!['cursor'], jc.state!['cursor']);
        final audit = await oa.call('audit', {'familyId': fixture['familyId']});
        final recent = familyMap((audit['entries'] as List).first);
        expect(recent['actorId'], owner['accountId']);
        expect(recent['deviceId'], jb.state!['deviceId']);
        final updated = a.dogs.firstWhere((d) => d.id == 'local');
        updated.name = 'Synthetic owner edit';
        await a.saveDog(updated);
        b.animals['local']!['coat'] = 'Synthetic coat';
        await ownerA.syncNow();
        await ownerB.syncNow();
        expect(ownerB.status, FamilySyncStatus.review, reason: ownerB.issue);
        await ownerB.acceptSafeCosmeticMerge();
        expect(ownerB.status, FamilySyncStatus.upToDate, reason: ownerB.issue);
        await ownerA.syncNow();
        expect((await a.readAnimal('local'))!['name'], 'Synthetic owner edit');
        expect((await a.readAnimal('local'))!['coat'], 'Synthetic coat');
        expect(b.animals['local']!['name'], 'Synthetic owner edit');
        expect(await a.readAnimal('private'), privatePet.toJson());
      } finally {
        for (final controller in controllers) {
          await controller.close();
        }
        for (final client in clients) {
          client.close();
        }
        fixtureClient.close();
        a.dispose();
      }
    }, _RealHttp());
  }, skip: !enabled);
}

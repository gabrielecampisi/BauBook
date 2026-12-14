import 'dart:convert';
import 'dart:typed_data';

import 'package:baubook/fnovi_directory.dart';
import 'package:baubook/vet_maps.dart';
import 'package:baubook/screens/nearby_vets_screen.dart';
import 'package:baubook/l10n.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

Uint8List poi(String name, double lat, double lon) {
  final encoded = utf8.encode(name);
  final bytes = Uint8List(14 + encoded.length);
  final data = ByteData.sublistView(bytes);
  bytes[0] = 2;
  data.setUint32(1, bytes.length, Endian.little);
  data.setInt32(5, (lon * 100000).round(), Endian.little);
  data.setInt32(9, (lat * 100000).round(), Endian.little);
  bytes.setRange(13, 13 + encoded.length, encoded);
  return bytes;
}

class _FakeDirectory extends FnoviDirectory {
  _FakeDirectory({required this.newer});
  bool newer;
  @override
  Future<void> load() async {
    current = FnoviSnapshot(
      poi('Clinica Roma', 41.9, 12.5),
      modified: fnoviBundledModified,
      downloaded: fnoviBundledModified,
    );
  }

  @override
  Future<DateTime?> checkForUpdate() async =>
      newer ? DateTime.utc(2026, 12, 14) : null;

  @override
  Future<bool> update() async {
    newer = false;
    current = FnoviSnapshot(
      poi('Nuova clinica', 41.9, 12.5),
      modified: DateTime.utc(2026, 12, 14),
      downloaded: DateTime.utc(2026, 12, 14),
    );
    return true;
  }
}

Future<Uint8List> bundledBytes() async {
  final data = await rootBundle.load(fnoviAsset);
  return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => initializeDateFormatting());
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('update controls appear only with a verified newer file', (
    t,
  ) async {
    t.view.physicalSize = const Size(430, 1400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    for (final newer in [false, true]) {
      final directory = _FakeDirectory(newer: newer);
      await t.pumpWidget(
        MaterialApp(
          key: ValueKey(newer),
          home: NearbyVetsScreen(directory: directory),
        ),
      );
      await t.pumpAndSettle();
      expect(find.textContaining(l10n.fnoviUpdatedOn), findsOneWidget);
      for (final label in [
        l10n.fnoviUpdate,
        l10n.fnoviDownload,
        l10n.fnoviImport,
      ]) {
        expect(find.text(label), newer ? findsOneWidget : findsNothing);
      }
      if (newer) {
        final date = t.getCenter(find.textContaining(l10n.fnoviUpdatedOn));
        final update = t.getCenter(find.text(l10n.fnoviUpdate));
        expect(date.dy, closeTo(update.dy, 2));
        expect(date.dx, lessThan(update.dx));
        await t.tap(find.text(l10n.fnoviUpdate));
        await t.pumpAndSettle();
        expect(directory.current!.places.single.name, 'Nuova clinica');
        expect(find.text(l10n.fnoviUpdate), findsNothing);
        expect(find.text(l10n.fnoviDownload), findsNothing);
        expect(find.text(l10n.fnoviImport), findsNothing);
      }
      expect(t.takeException(), isNull);
    }
  });

  test(
    'check uses HEAD; same/older hidden, new shown, absent date fails',
    () async {
      var date = 'Mon, 08 Jun 2026 07:02:28 GMT';
      final directory = FnoviDirectory(
        client: MockClient((r) async {
          expect(r.method, 'HEAD');
          return http.Response('', 200, headers: {'last-modified': date});
        }),
      );
      addTearDown(directory.dispose);
      await directory.load();
      expect(await directory.checkForUpdate(), isNull);
      date = 'Sun, 07 Jun 2026 07:02:28 GMT';
      expect(await directory.checkForUpdate(), isNull);
      date = 'Mon, 14 Dec 2026 10:00:00 GMT';
      expect(await directory.checkForUpdate(), DateTime.utc(2026, 12, 14, 10));
      date = '';
      await expectLater(directory.checkForUpdate(), throwsFormatException);
    },
  );

  test('official bundled OV2: valid names and Italian coordinates', () async {
    final entries = parseFnoviOv2(await bundledBytes());
    expect(entries.length, greaterThan(3500));
    expect(
      entries.every(
        (p) =>
            p.fnovi &&
            p.name.isNotEmpty &&
            p.lat >= 35 &&
            p.lat <= 48 &&
            p.lon >= 6 &&
            p.lon <= 19,
      ),
      isTrue,
    );
    expect(entries.every((p) => p.phone.isEmpty && p.mobile.isEmpty), isTrue);
  });

  test('OV2 validates records, handles unicode and truncation', () {
    final bytes = poi('Clinica veterinaria città', 41.9, 12.5);
    final p = parseFnoviOv2(bytes).single;
    expect(p.name, 'Clinica veterinaria città');
    expect(p.destination, '41.9,12.5');
    expect(p.savedAddress, '41.9,12.5');
    expect(
      () => parseFnoviOv2(bytes.sublist(0, bytes.length - 1)),
      throwsFormatException,
    );
    expect(
      () =>
          parseFnoviOv2(Uint8List.fromList(utf8.encode('<html>error</html>'))),
      throwsFormatException,
    );
  });

  test(
    'updates only changed file, persists cache, rejects invalid/old data',
    () async {
      final bundled = await bundledBytes();
      final newer = poi('Nuova clinica', 41.9, 12.5);
      var body = bundled;
      var date = 'Mon, 08 Jun 2026 07:02:28 GMT';
      final directory = FnoviDirectory(
        client: MockClient((r) async {
          expect(r.url, fnoviDownloadUri);
          return http.Response.bytes(
            body,
            200,
            headers: {'last-modified': date},
          );
        }),
      );
      addTearDown(directory.dispose);
      await directory.load();
      expect(directory.current!.modified, fnoviBundledModified);
      expect(await directory.update(), isFalse);
      body = newer;
      date = 'Mon, 14 Dec 2026 10:00:00 GMT';
      expect(await directory.update(), isTrue);
      final saved = directory.current;
      expect(saved!.places.single.name, 'Nuova clinica');
      expect(saved.modified, DateTime.utc(2026, 12, 14, 10));
      expect(await directory.update(), isFalse);
      body = Uint8List.fromList([1, 2, 3]);
      await expectLater(directory.update(), throwsFormatException);
      expect(directory.current, same(saved));
      body = bundled;
      date = 'Mon, 08 Jun 2026 07:02:28 GMT';
      await expectLater(directory.update(), throwsFormatException);
      expect(directory.current, same(saved));
      final reopened = FnoviDirectory();
      addTearDown(reopened.dispose);
      await reopened.load();
      expect(reopened.current!.places.single.name, 'Nuova clinica');
      expect(reopened.current!.modified, saved.modified);
      expect(await reopened.importFile(poi('Import manuale', 42, 12)), isTrue);
      expect(reopened.current!.modified, isNull);
      expect(reopened.current!.places.single.name, 'Import manuale');
    },
  );

  test('assignment requires a real address or telephone contact', () {
    VetPlace place({
      String address = '',
      String phone = '',
      String mobile = '',
    }) => VetPlace('node/1', 'Clinic', address, phone, mobile, '', 41.9, 12.5);
    expect(place().canAssign, isFalse);
    expect(place(address: '  ', phone: '  ', mobile: '  ').canAssign, isFalse);
    expect(place(address: 'Via Roma').canAssign, isTrue);
    expect(place(phone: '+39123').canAssign, isTrue);
    expect(place(mobile: '+39333123').canAssign, isTrue);
    expect(parseFnoviOv2(poi('Clinica', 41.9, 12.5)).single.canAssign, isFalse);
  });

  test('FNOVI complements OSM without assigning unrelated contacts', () {
    const osm = VetPlace(
      'node/1',
      'Clinica Roma',
      'Via Roma 1',
      '+39123',
      '',
      '9-18',
      41.9,
      12.5,
    );
    final local = parseFnoviOv2(
      Uint8List.fromList([
        ...poi('CLINICA ROMA', 41.90001, 12.5),
        ...poi('Un altro veterinario', 41.90001, 12.5),
      ]),
    );
    final merged = mergeVetDirectories([osm], local, 41.9, 12.5);
    expect(merged.length, 2);
    expect(merged.first.fnovi, isTrue);
    expect(merged.first.isFnoviOnly, isFalse);
    expect(merged.last.isFnoviOnly, isTrue);
    expect(merged.first.phone, '+39123');
    expect(merged.first.address, 'Via Roma 1');
    expect(merged.last.phone, isEmpty);
    expect(mergeVetDirectories([], local, 41.9, 12.5).length, 2);
  });
}

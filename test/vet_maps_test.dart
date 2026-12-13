import 'dart:async';

import 'package:baubook/l10n.dart';
import 'package:baubook/models.dart';
import 'package:baubook/screens/nearby_vets_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:baubook/vet_location.dart';
import 'package:baubook/vet_maps.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting());
  testWidgets('Veterinari responsive phone tablet and browser', (t) async {
    addTearDown(() => t.binding.setSurfaceSize(null));
    for (final width in [320.0, 430.0, 800.0, 1400.0]) {
      await t.binding.setSurfaceSize(Size(width, 844));
      await t.pumpWidget(const MaterialApp(home: NearbyVetsScreen()));
      await t.pumpAndSettle();
      expect(find.text('Ricerca Veterinari'), findsOneWidget);
      expect(find.text('Località o CAP'), findsOneWidget);
      final location = find.byTooltip('Usa la mia posizione');
      expect(location, findsOneWidget);
      expect(
        t.getRect(location).left,
        greaterThanOrEqualTo(t.getRect(find.byType(TextField)).right),
      );
      expect(
        t.getCenter(location).dy,
        closeTo(t.getCenter(find.byType(TextField)).dy, 1),
      );
      expect(t.takeException(), isNull);
    }
  });

  test('vet search strings are translated in en/fr/es/de', () {
    const keys = ['Cerca', 'Cellulare', 'Salvataggio non riuscito'];
    final old = L10n.code;
    addTearDown(() => L10n.code = old);
    for (final code in ['en', 'fr', 'es', 'de']) {
      L10n.code = code;
      for (final k in keys) {
        expect(tr(k), isNot(k), reason: '$code: $k');
      }
      expect(tr('veterinario'), isNotEmpty);
      if (code != 'es') expect(tr('veterinario'), isNot('veterinario'));
    }
  });
  test('Maps search URIs: short term, no coordinates in the query text', () {
    List<Uri> uris(VetMapPlatform p) => vetMapSearchUris(
      term: 'veterinario',
      lat: 41.9,
      lon: 12.5,
      latitudeSpan: .1,
      longitudeSpan: .2,
      zoom: 13,
      platform: p,
    );
    final apple = uris(VetMapPlatform.apple);
    expect(apple.first.host, 'maps.apple.com');
    expect(apple.first.queryParameters['q'], 'veterinario');
    expect(apple.first.queryParameters['ll'], '41.900000,12.500000');
    expect(apple.first.queryParameters['spn'], '0.1,0.2');
    final android = uris(VetMapPlatform.android);
    expect(
      android.first.toString(),
      'https://www.google.com/maps/search/veterinario/@41.900000,12.500000,13z',
    );
    expect(android.last.scheme, 'geo');
    expect(android.last.path, '41.900000,12.500000');
    expect(android.last.queryParameters['q'], 'veterinario');
    for (final p in VetMapPlatform.values) {
      for (final u in uris(p)) {
        expect(u.queryParameters['q'] ?? '', isNot(contains('41.9')));
        expect(u.queryParameters['query'] ?? '', isNot(contains('41.9')));
        expect(u.queryParameters.keys, isNot(contains('key')));
      }
    }
    final accent = vetMapSearchUris(
      term: 'vétérinaire',
      lat: 1,
      lon: 2,
      latitudeSpan: 1,
      longitudeSpan: 1,
      zoom: 99,
      platform: VetMapPlatform.other,
    ).single;
    expect(accent.toString(), contains('v%C3%A9t%C3%A9rinaire'));
    expect(accent.toString(), endsWith(',19z'));
  });
  test('OSM node and way, public contacts and missing data', () async {
    final maps = VetMaps(
      client: MockClient((request) async {
        expect(request.url.host, 'ovp.dresel.systems');
        expect(
          request.url.queryParameters['data'],
          contains('out body center;'),
        );
        expect(
          request.url.queryParameters['data'],
          contains('around:10000,41.0,12.0'),
        );
        return http.Response(
          '{"elements":[{"type":"way","id":1,"center":{"lat":41.01,"lon":12},"tags":{"name":"Clinic","contact:phone":"+39123","addr:street":"Via Roma","addr:housenumber":"2"}},{"type":"node","id":2,"lat":41,"lon":12,"tags":{"amenity":"veterinary"}}]}',
          200,
        );
      }),
    );
    final results = await maps.nearby(41, 12, 10);
    expect(results.first.savedAddress, '41.0,12.0');
    expect(results.last.address, 'Via Roma 2');
    expect(results.last.phone, '+39123');
    maps.dispose();
  });
  test('Fallback Overpass when primary instance is overloaded', () async {
    final hosts = <String>[];
    final maps = VetMaps(
      client: MockClient((request) async {
        hosts.add(request.url.host);
        return request.url.host != 'overpass.private.coffee'
            ? http.Response('Overloaded', 502)
            : http.Response('{"elements":[]}', 200);
      }),
    );
    expect(await maps.nearby(41, 12, 10), isEmpty);
    expect(hosts, [
      'ovp.dresel.systems',
      'overpass-api.de',
      'overpass.private.coffee',
    ]);
    maps.dispose();
  });
  test(
    'Empty Overpass instances do not hide results on later mirrors',
    () async {
      final hosts = <String>[];
      final maps = VetMaps(
        client: MockClient((request) async {
          hosts.add(request.url.host);
          return http.Response(
            request.url.host == 'overpass.private.coffee'
                ? '{"elements":[{"type":"node","id":9,"lat":41,"lon":12,"tags":{"amenity":"veterinary","name":"Clinic"}}]}'
                : '{"elements":[]}',
            200,
          );
        }),
      );
      expect((await maps.nearby(41, 12, 10)).single.name, 'Clinic');
      expect(hosts, [
        'ovp.dresel.systems',
        'overpass-api.de',
        'overpass.private.coffee',
      ]);
      maps.dispose();
    },
  );
  test('vet address survives JSON and legacy data stays compatible', () {
    final dog = Dog(
      id: '1',
      breed: '',
      microchip: '',
      name: 'Rex',
      birthDate: DateTime(2020),
      vetAddress: 'Via Roma 2',
    );
    final json = dog.toJson();
    expect(Dog.fromJson(json).vetAddress, 'Via Roma 2');
    json.remove('vetAddress');
    expect(Dog.fromJson(json).vetAddress, '');
  });

  test('errori posizione e ricerca hanno messaggi distinti', () {
    String k(Object e, {bool loc = false}) =>
        vetSearchErrorKey(e, byLocation: loc);
    final denied = k(PlatformException(code: 'permission_denied'));
    final off = k(PlatformException(code: 'location_disabled'));
    final late = k(PlatformException(code: 'location_timeout'));
    final other = k(PlatformException(code: 'location_unavailable'));
    final notFound = k(StateError('Locality not found'), loc: true);
    final net = k(Exception('offline'), loc: true);
    expect({denied, off, late, other, notFound, net}, hasLength(6));
    expect(k(Exception('GPS unavailable')), other);
    expect(k(TimeoutException('timeout')), late);
    expect(k(PlatformException(code: 'permission_denied'), loc: true), net);
    expect(k(Exception('GPS unavailable')), isNot(denied));

    expect(
      vetErrorIsPermission(PlatformException(code: 'permission_denied')),
      isTrue,
    );
    expect(
      vetErrorIsPermission(PlatformException(code: 'location_disabled')),
      isFalse,
    );
  });

  test('marker vicini all\'antimeridiano visibili ai due lati', () {
    const world = 256.0 * 2048;
    const size = Size(300, 300);
    // vista centrata sul bordo destro della mappa, marker all'inizio (x≈0)
    final origin = Offset(world - 150, 1000);
    expect(
      vetMarkerOffset(const Offset(20, 1100), origin, size, world),
      const Offset(170, 100),
    );
    expect(
      vetMarkerOffset(Offset(world - 100, 1100), origin, size, world),
      const Offset(50, 100),
    );
    // e dal lato opposto
    final origin2 = const Offset(-150, 1000);
    expect(
      vetMarkerOffset(Offset(world - 20, 1100), origin2, size, world),
      const Offset(130, 100),
    );
    expect(
      vetMarkerOffset(const Offset(5000, 1100), origin, size, world),
      isNull,
    );
  });
}

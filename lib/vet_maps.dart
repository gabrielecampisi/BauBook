import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'l10n.dart';
import 'bau_design.dart';

class VetPlace {
  const VetPlace(
    this.id,
    this.name,
    this.address,
    this.phone,
    this.mobile,
    this.hours,
    this.lat,
    this.lon, {
    this.fnovi = false,
  });
  final String id, name, address, phone, mobile, hours;
  final double lat, lon;
  final bool fnovi;
  bool get isFnoviOnly => fnovi && id.startsWith('fnovi:');
  bool get canAssign =>
      !isFnoviOnly &&
      (address.trim().isNotEmpty ||
          phone.trim().isNotEmpty ||
          mobile.trim().isNotEmpty);
  String get destination => '$lat,$lon';
  String get savedAddress => address.isEmpty ? destination : address;
  static VetPlace? fromOsm(Map<String, dynamic> item) {
    final tags = item['tags'];
    final center = item['center'] ?? item;
    if (tags is! Map || center is! Map) return null;
    final lat = center['lat'], lon = center['lon'];
    if (lat is! num ||
        lon is! num ||
        !lat.isFinite ||
        !lon.isFinite ||
        lat.abs() > 90 ||
        lon.abs() > 180) {
      return null;
    }
    String tag(String key) => (tags[key] ?? '').toString().trim();
    String first(String a, String b) => tag(a).isNotEmpty ? tag(a) : tag(b);
    final street = [
      tag('addr:street'),
      tag('addr:housenumber'),
    ].where((s) => s.isNotEmpty).join(' ');
    final town = [
      tag('addr:postcode'),
      first('addr:city', 'addr:town'),
    ].where((s) => s.isNotEmpty).join(' ');
    return VetPlace(
      '${item['type']}/${item['id']}',
      first('name', 'operator'),
      tag('addr:full').isNotEmpty
          ? tag('addr:full')
          : [street, town].where((s) => s.isNotEmpty).join(', '),
      first('contact:phone', 'phone'),
      first('contact:mobile', 'mobile'),
      tag('opening_hours'),
      lat.toDouble(),
      lon.toDouble(),
    );
  }
}

class VetMaps {
  VetMaps({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;
  static const headers = {
    'User-Agent': 'BauBook/1.0 (veterinary directory)',
    'Accept': 'application/json',
  };
  static final _locations = <String, (double, double)>{};
  static DateTime? _lastSearch;
  Future<(double, double)> locate(String query) async {
    final key = query.trim().toLowerCase();
    if (key.isEmpty) throw ArgumentError('Empty locality');
    if (_locations.containsKey(key)) return _locations[key]!;
    final elapsed = _lastSearch == null
        ? 1000
        : DateTime.now().difference(_lastSearch!).inMilliseconds;
    if (elapsed < 1000) {
      await Future<void>.delayed(Duration(milliseconds: 1000 - elapsed));
    }
    _lastSearch = DateTime.now();
    final response = await _client
        .get(
          Uri.https('nominatim.openstreetmap.org', '/search', {
            'q': query.trim(),
            'format': 'jsonv2',
            'limit': '1',
          }),
          headers: kIsWeb ? const {'Accept': 'application/json'} : headers,
        )
        .timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) throw StateError('Geocoding unavailable');
    final data = jsonDecode(response.body) as List;
    if (data.isEmpty) throw StateError('Locality not found');
    final result = (
      double.parse(data.first['lat'].toString()),
      double.parse(data.first['lon'].toString()),
    );
    return _locations[key] = result;
  }

  Future<List<VetPlace>> nearby(double lat, double lon, int km) async {
    if (!lat.isFinite ||
        !lon.isFinite ||
        lat.abs() > 90 ||
        lon.abs() > 180 ||
        km < 1 ||
        km > 50) {
      throw ArgumentError('Invalid area');
    }
    final around = 'around:${km * 1000},$lat,$lon';
    final query =
        '[out:json][timeout:15];(nwr["amenity"="veterinary"]($around);nwr["healthcare"="veterinary"]($around););out body center;';
    Future<http.Response> request(String host) => _client
        .get(
          Uri.https(host, '/api/interpreter', {'data': query}),
          headers: kIsWeb ? const {'Accept': 'application/json'} : headers,
        )
        .timeout(const Duration(seconds: 20));
    // La banca dati europea è regionale: fuori Europa si usano le istanze globali.
    final europe = lat >= 36 && lat <= 71 && lon >= -10 && lon <= 30;
    final hosts = [
      if (europe) 'ovp.dresel.systems',
      'overpass-api.de',
      'overpass.private.coffee',
    ];
    List<dynamic>? elements;
    for (final host in hosts) {
      try {
        final response = await request(host);
        if (response.statusCode != 200) continue;
        final decoded = jsonDecode(response.body);
        if (decoded is! Map ||
            decoded['elements'] is! List ||
            decoded['remark'] != null) {
          continue;
        }
        elements = decoded['elements'] as List;
        // Un risultato vuoto non è conclusivo: verifica le altre istanze.
        if (elements.isEmpty) continue;
        break;
      } catch (_) {
        // Risposte di errore, dati incompleti o timeout: prova l'istanza successiva.
      }
    }
    if (elements == null) throw StateError('Directory unavailable');
    final places = elements
        .whereType<Map<String, dynamic>>()
        .map(VetPlace.fromOsm)
        .whereType<VetPlace>()
        .toList();
    places.sort(
      (a, b) => distance(
        lat,
        lon,
        a.lat,
        a.lon,
      ).compareTo(distance(lat, lon, b.lat, b.lon)),
    );
    return places;
  }

  static double distance(double lat, double lon, double lat2, double lon2) {
    final p = math.pi / 180;
    final a =
        math.pow(math.sin((lat2 - lat) * p / 2), 2) +
        math.cos(lat * p) *
            math.cos(lat2 * p) *
            math.pow(math.sin((lon2 - lon) * p / 2), 2);
    return 12742 * math.asin(math.sqrt(a.clamp(0, 1)));
  }

  void dispose() => _client.close();
}

/// Ricerca pubblica nelle app di mappe, senza API a pagamento. Il termine non
/// contiene coordinate: il centro è nel percorso (Google) o nei parametri.
List<Uri> vetMapSearchUris({
  required String term,
  required double lat,
  required double lon,
  required double latitudeSpan,
  required double longitudeSpan,
  required int zoom,
  required VetMapPlatform platform,
}) {
  final center = '${lat.toStringAsFixed(6)},${lon.toStringAsFixed(6)}';
  final z = zoom.clamp(3, 19);
  final google = Uri(
    scheme: 'https',
    host: 'www.google.com',
    pathSegments: ['maps', 'search', term, '@$center,${z}z'],
  );
  switch (platform) {
    case VetMapPlatform.apple:
      return [
        Uri.https('maps.apple.com', '/', {
          'q': term,
          'll': center,
          'spn': '$latitudeSpan,$longitudeSpan',
        }),
        google,
      ];
    case VetMapPlatform.android:
      return [
        google,
        Uri(scheme: 'geo', path: center, queryParameters: {'q': term}),
      ];
    case VetMapPlatform.other:
      return [google];
  }
}

enum VetMapPlatform { apple, android, other }

VetMapPlatform vetMapPlatform() {
  if (kIsWeb) return VetMapPlatform.other;
  switch (defaultTargetPlatform) {
    case TargetPlatform.iOS:
    case TargetPlatform.macOS:
      return VetMapPlatform.apple;
    case TargetPlatform.android:
      return VetMapPlatform.android;
    default:
      return VetMapPlatform.other;
  }
}

Future<void> openVetNavigation(BuildContext context, String destination) async {
  if (destination.trim().isEmpty) return;
  try {
    final ok = await launchUrl(
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS
          ? Uri.https('maps.apple.com', '/', {'daddr': destination.trim()})
          : Uri.https('www.google.com', '/maps/dir/', {
              'api': '1',
              'destination': destination.trim(),
            }),
      mode: LaunchMode.externalApplication,
    );
    if (ok) return;
  } catch (_) {}
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      muffinToast(
        kind: BauToastKind.error,
        content: Text(l10n.msgImpossibileAprireLaNavigazione),
      ),
    );
  }
}

Future<void> callVet(BuildContext context, String number) async {
  try {
    if (await launchUrl(
      Uri(scheme: 'tel', path: number.split(';').first.trim()),
      mode: LaunchMode.externalApplication,
    )) {
      return;
    }
  } catch (_) {}
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      muffinToast(
        kind: BauToastKind.error,
        content: Text(l10n.msgImpossibileAvviareLaChiamata),
      ),
    );
  }
}

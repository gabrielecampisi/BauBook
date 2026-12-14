import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'vet_maps.dart';

/// The official public TomTom export contains only names and coordinates.
const fnoviAsset = 'resources/StruttureVeterinarie.ov2';
final fnoviDownloadUri = Uri.https(
  'fnovi.it',
  '/cantoni/StruttureVeterinarie.ov2',
);
// Last-Modified of the bundled, verified official file (not download time).
final fnoviBundledModified = DateTime.utc(2026, 6, 8, 7, 2, 28);
const _cacheKey = 'fnovi_ov2_directory_v2';
const _maxBytes = 5 * 1024 * 1024;

List<VetPlace> parseFnoviOv2(Uint8List bytes) {
  if (bytes.isEmpty || bytes.length > _maxBytes) {
    throw const FormatException('Invalid OV2 size');
  }
  final data = ByteData.sublistView(bytes);
  final places = <VetPlace>[];
  final ids = <String>{};
  var offset = 0;
  while (offset < bytes.length) {
    if (offset + 5 > bytes.length) {
      throw const FormatException('Truncated OV2 header');
    }
    final type = bytes[offset];
    final length = data.getUint32(offset + 1, Endian.little);
    if (length < 5 || offset + length > bytes.length) {
      throw const FormatException('Invalid OV2 record');
    }
    if (type == 2 || type == 3) {
      if (length < 14) throw const FormatException('Truncated POI');
      final lon = data.getInt32(offset + 5, Endian.little);
      final lat = data.getInt32(offset + 9, Endian.little);
      if (lat.abs() > 9000000 || lon.abs() > 18000000) {
        throw const FormatException('Invalid POI coordinates');
      }
      final nameStart = offset + 13;
      final end = bytes.indexOf(0, nameStart);
      if (end < nameStart || end >= offset + length) {
        throw const FormatException('Unterminated POI name');
      }
      final nameBytes = bytes.sublist(nameStart, end);
      String name;
      try {
        name = utf8.decode(nameBytes);
      } on FormatException {
        name = latin1.decode(nameBytes);
      }
      name = name.replaceAll(RegExp(r'[\x00-\x1F]'), ' ').trim();
      final id = 'fnovi:$lat:$lon:$name';
      if (name.isNotEmpty && ids.add(id)) {
        places.add(
          VetPlace(
            id,
            name,
            '',
            '',
            '',
            '',
            lat / 100000,
            lon / 100000,
            fnovi: true,
          ),
        );
      }
    } else if (type != 0 && type != 1) {
      throw const FormatException('Unsupported OV2 record');
    }
    offset += length;
  }
  if (places.isEmpty) throw const FormatException('Empty OV2 directory');
  return List.unmodifiable(places);
}

DateTime? fnoviModifiedDate(String? value) {
  if (value == null) return null;
  final match = RegExp(
    r'^\w+, (\d{1,2}) (\w{3}) (\d{4}) (\d{2}):(\d{2}):(\d{2}) GMT$',
  ).firstMatch(value);
  if (match == null) return null;
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final month = months.indexOf(match[2]!) + 1;
  if (month == 0) return null;
  return DateTime.utc(
    int.parse(match[3]!),
    month,
    int.parse(match[1]!),
    int.parse(match[4]!),
    int.parse(match[5]!),
    int.parse(match[6]!),
  );
}

class FnoviSnapshot {
  FnoviSnapshot(this.bytes, {required this.modified, required this.downloaded})
    : places = parseFnoviOv2(bytes);
  final Uint8List bytes;
  final DateTime? modified;
  final DateTime downloaded;
  final List<VetPlace> places;
}

/// Independent cache. A malformed download never replaces a working directory.
class FnoviDirectory {
  FnoviDirectory({http.Client? client, AssetBundle? bundle})
    : _client = client ?? http.Client(),
      _bundle = bundle ?? rootBundle;

  final http.Client _client;
  final AssetBundle _bundle;
  FnoviSnapshot? current;

  Future<void> load() async {
    final data = await _bundle.load(fnoviAsset);
    final bundled = FnoviSnapshot(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      modified: fnoviBundledModified,
      downloaded: fnoviBundledModified,
    );
    current = bundled;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cacheKey);
      if (raw == null) return;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final modified = DateTime.tryParse(map['modified'] as String? ?? '');
      final downloaded = DateTime.parse(map['downloaded'] as String);
      if ((modified ?? downloaded).isBefore(fnoviBundledModified)) return;
      current = FnoviSnapshot(
        base64Decode(map['ov2'] as String),
        modified: modified,
        downloaded: downloaded,
      );
    } catch (_) {
      // Prefer the bundled copy when the cache is unavailable or damaged.
    }
  }

  Future<bool> _replace(Uint8List bytes, DateTime? modified) async {
    final old = current;
    final unchanged = old != null && _sameBytes(old.bytes, bytes);
    if (unchanged &&
        (modified == null ||
            old.modified == modified ||
            (old.modified != null && modified.isBefore(old.modified!)))) {
      return false;
    }
    if (!unchanged &&
        old?.modified != null &&
        modified != null &&
        modified.isBefore(old!.modified!)) {
      throw const FormatException('Older FNOVI file');
    }
    final next = FnoviSnapshot(
      bytes,
      modified: modified,
      downloaded: DateTime.now(),
    );
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setString(
      _cacheKey,
      jsonEncode({
        'ov2': base64Encode(next.bytes),
        'modified': next.modified?.toIso8601String(),
        'downloaded': next.downloaded.toIso8601String(),
      }),
    );
    if (!saved) throw StateError('Unable to save FNOVI cache');
    current = next;
    return !unchanged;
  }

  /// Check server metadata without downloading the full file. A failed HEAD
  /// or absent Last-Modified must never be treated as an available update.
  Future<DateTime?> checkForUpdate() async {
    final response = await _client
        .head(fnoviDownloadUri)
        .timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) throw StateError('FNOVI unavailable');
    final date = fnoviModifiedDate(response.headers['last-modified']);
    if (date == null)
      throw const FormatException('Missing FNOVI modification date');
    final snapshot = current;
    final installed = snapshot?.modified ?? snapshot?.downloaded;
    return installed == null || date.isAfter(installed) ? date : null;
  }

  Future<bool> update() async {
    final response = await _client
        .get(fnoviDownloadUri)
        .timeout(const Duration(seconds: 25));
    if (response.statusCode == 304 && current != null) return false;
    if (response.statusCode != 200) throw StateError('FNOVI unavailable');
    return _replace(
      response.bodyBytes,
      fnoviModifiedDate(response.headers['last-modified']),
    );
  }

  // Browser CORS may prevent direct downloads. Import a user-downloaded OV2
  // without pretending to know its server modification date.
  Future<bool> importFile(Uint8List bytes) => _replace(bytes, null);

  void dispose() => _client.close();

  static bool _sameBytes(Uint8List a, Uint8List b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// Only merge names and coordinates that match closely. Do not assign a phone
/// from a different clinic just because it shares a building.
List<VetPlace> mergeVetDirectories(
  List<VetPlace> osm,
  Iterable<VetPlace> fnovi,
  double lat,
  double lon,
) {
  String normalize(String s) =>
      s.toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '');
  final places = List<VetPlace>.of(osm);
  for (final p in fnovi) {
    final name = normalize(p.name);
    final index = places.indexWhere(
      (other) =>
          name.isNotEmpty &&
          normalize(other.name) == name &&
          VetMaps.distance(p.lat, p.lon, other.lat, other.lon) < .08,
    );
    if (index < 0) {
      places.add(p);
    } else {
      final other = places[index];
      if (!other.fnovi) {
        places[index] = VetPlace(
          other.id,
          other.name,
          other.address,
          other.phone,
          other.mobile,
          other.hours,
          other.lat,
          other.lon,
          fnovi: true,
        );
      }
    }
  }
  places.sort(
    (a, b) => VetMaps.distance(
      lat,
      lon,
      a.lat,
      a.lon,
    ).compareTo(VetMaps.distance(lat, lon, b.lat, b.lon)),
  );
  return places;
}

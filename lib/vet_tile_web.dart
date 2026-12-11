import 'dart:typed_data';

import 'package:http/http.dart' as http;

Future<Uint8List> loadVetTile(int z, int x, int y) async {
  final r = await http
      .get(Uri.https('tile.openstreetmap.org', '/$z/$x/$y.png'))
      .timeout(const Duration(seconds: 15));
  if (r.statusCode != 200) throw StateError('Tile unavailable');
  return r.bodyBytes;
}

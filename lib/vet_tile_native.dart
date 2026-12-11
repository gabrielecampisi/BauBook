import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

Future<Uint8List> loadVetTile(int z, int x, int y) async {
  final root = await getTemporaryDirectory();
  final folder = Directory('${root.path}/osm_tiles');
  await folder.create(recursive: true);
  final file = File('${folder.path}/${z}_${x}_$y.png');
  if (await file.exists() &&
      DateTime.now().difference(await file.lastModified()) <
          const Duration(days: 7)) {
    return file.readAsBytes();
  }
  final response = await http
      .get(
        Uri.https('tile.openstreetmap.org', '/$z/$x/$y.png'),
        headers: {'User-Agent': 'BauBook/1.0 (veterinary directory)'},
      )
      .timeout(const Duration(seconds: 15));
  if (response.statusCode != 200) {
    if (await file.exists()) return file.readAsBytes();
    throw StateError('Tile unavailable');
  }
  await file.writeAsBytes(response.bodyBytes);
  return response.bodyBytes;
}

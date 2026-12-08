import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';
import 'package:baubook/store.dart';
import 'package:baubook/models.dart';
import 'package:baubook/theme.dart';
import 'package:baubook/bau_design.dart';
import 'package:baubook/screens/dog_detail_screen.dart';

void main() {
  setUpAll(() => initializeDateFormatting('it'));
  testWidgets('shots', (t) async {
    SharedPreferences.setMockInitialValues({});
    await t.runAsync(() async {
      for (final w in ['Regular', 'Bold']) {
        final b = File('${Platform.environment["FLUTTER_ROOT"]}/bin/cache/artifacts/material_fonts/Roboto-$w.ttf').readAsBytesSync();
        await (FontLoader('Roboto')..addFont(Future.value(ByteData.sublistView(b)))).load();
      }
      for (final w in ['Regular', 'SemiBold', 'Bold', 'ExtraBold']) {
        final b = File('assets/fonts/Baloo2-$w.ttf').readAsBytesSync();
        await (FontLoader('Baloo2')..addFont(Future.value(ByteData.sublistView(b)))).load();
      }
      await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf').readAsBytesSync())))).load();
    });
    Directory('/tmp/shots').createSync();
    for (final w in [360.0, 800.0]) {
      for (final sc in [1.0, 1.4]) {
        for (final vet in [true, false]) {
          for (final tab in [0, 1, 2]) {
            if (tab > 0 && (!vet || sc != 1.0)) continue;
            SharedPreferences.setMockInitialValues({}); final store = AppStore(); await t.runAsync(() => store.load());
            await store.saveDog(Dog(id: 'd1', name: 'Luna', breed: 'Labrador Retriever', microchip: '380260000000001',
              birthDate: DateTime(2019, 3, 14), sex: 'Femmina', neutered: true, coat: 'Giallo fulvo', bloodType: 'DEA 1.1',
              conditions: 'Lieve displasia', vetName: vet ? 'Dott. Marco Bianchi' : '', vetPhone: vet ? '025550112' : '', vetMobile: vet ? '+393335550101' : ''));
            final key = GlobalKey();
            t.view.physicalSize = Size(w * 2, 800 * 2);
            t.view.devicePixelRatio = 2;
            await t.pumpWidget(ChangeNotifierProvider.value(
              value: store,
              child: MediaQuery(
                data: MediaQueryData(size: Size(w, 800), devicePixelRatio: 2, textScaler: TextScaler.linear(sc), padding: const EdgeInsets.only(top: 24)),
                child: RepaintBoundary(key: key, child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: buildTheme(false),
                  builder: (c, ch) => Stack(children: [const Positioned.fill(child: BauBackdrop()), Positioned.fill(child: ch!)]),
                  home: const DogDetailScreen(dogId: 'd1'))),
              ),
            ));
            await t.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
            await t.pump();
            if (tab > 0) { await t.tap(find.text(tab == 1 ? 'Salute' : 'Peso').last); await t.pump(); await t.pump(); }
            await t.runAsync(() async {
              final im = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 1);
              File('/tmp/shots/${w.toInt()}_${sc}_${vet}_$tab.png').writeAsBytesSync((await im.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
            });
          }
        }
      }
    }
  });
}

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:baubook/l10n.dart';
import 'package:baubook/screens/stickers_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('Pacchetto Muffin: immagini, dimensioni e limiti WhatsApp', () async {
    final pack = jsonDecode(
      File('assets/stickers/pack.json').readAsStringSync(),
    );
    final stickers = pack['stickers'] as List;
    expect(stickers.length, 30);
    expect(stickers.map((e) => e['image_file']).toSet().length, 30);
    for (final item in stickers) {
      final bytes = File('assets/stickers/${item['image_file']}')
          .readAsBytesSync();
      expect(bytes.length, lessThanOrEqualTo(100000));
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      expect(frame.image.width, 512);
      expect(frame.image.height, 512);
      frame.image.dispose();
      codec.dispose();
    }
    expect(
      File('assets/stickers/tray.png').lengthSync(),
      lessThanOrEqualTo(50000),
    );
  });

  testWidgets(
    'Sticker: anteprima, simulazione desktop e importazione Android',
    (t) async {
      final originalLang = L10n.code;
      L10n.code = 'it';
      addTearDown(() {
        L10n.code = originalLang;
        debugDefaultTargetPlatformOverride = null;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
              const MethodChannel('it.baubook.app/stickers'),
              null,
            );
        return t.binding.setSurfaceSize(null);
      });
      await t.runAsync(
        () => rootBundle.loadString('assets/stickers/pack.json'),
      );
      for (final (platform, width) in [
        (TargetPlatform.macOS, 800.0),
        (TargetPlatform.android, 320.0),
      ]) {
        debugDefaultTargetPlatformOverride = platform;
        await t.binding.setSurfaceSize(Size(width, 844));
        await t.pumpWidget(const SizedBox());
        await t.pumpWidget(const MaterialApp(home: StickersScreen()));
        await t.runAsync(() async {
          await rootBundle.loadString('assets/stickers/pack.json');
          await Future<void>.delayed(const Duration(milliseconds: 200));
        });
        await t.pump();
        await t.pump(const Duration(milliseconds: 300));
        expect(find.text('Aggiungi a WhatsApp'), findsOneWidget);
        expect(find.text('Scarica gli sticker'), findsOneWidget);
        var calls = 0;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
              const MethodChannel('it.baubook.app/stickers'),
              (call) async {
                expect(call.method, 'addPack');
                calls++;
                return 'added';
              },
            );
        await t.tap(find.text('Aggiungi a WhatsApp'));
        await t.pumpAndSettle();
        if (platform == TargetPlatform.macOS) {
          expect(find.text('Simulazione WhatsApp'), findsOneWidget);
          await t.tap(find.text('Aggiungi'));
          await t.pumpAndSettle();
          expect(
            find.text(
              'Simulazione completata. Nessuno sticker è stato installato.',
            ),
            findsOneWidget,
          );
          expect(calls, 0);
        } else {
          expect(calls, 1);
          expect(find.text('Sticker aggiunti a WhatsApp!'), findsOneWidget);
        }
        expect(t.takeException(), isNull);
      }
    },
  );
}

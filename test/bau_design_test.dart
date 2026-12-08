import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:baubook/bau_design.dart';

void main() {
  testWidgets('Pilot wraps localized text at phone widths', (tester) async {
    if (const bool.fromEnvironment('BAU_CAPTURE')) {
      for (final weight in ['Regular', 'Bold']) {
        final file = File(
          '${Platform.environment["FLUTTER_ROOT"]}/bin/cache/artifacts/material_fonts/Roboto-$weight.ttf',
        );
        await (FontLoader('Roboto')..addFont(
              Future.value(ByteData.sublistView(file.readAsBytesSync())),
            ))
            .load();
      }
    }
    final bytes = File('visuals/approved/Muffin_Icona_Originale.png')
        .readAsBytesSync();
    final portrait = MemoryImage(bytes);
    const messages = [
      'Scegli il libretto del tuo animale.',
      'Choose your pet’s health record.',
      'Choisissez le carnet de santé de votre animal.',
      'Elige la cartilla de tu mascota.',
      'Wähle das Gesundheitsheft deines Haustiers aus.',
    ];
    final key = GlobalKey();
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final width in [360, 390, 430]) {
      await tester.binding.setSurfaceSize(Size(width.toDouble(), 840));
      for (final scale in [1.0, 1.3, 1.6]) {
        for (final message in messages) {
          await tester.pumpWidget(
            Directionality(
              textDirection: TextDirection.ltr,
              child: MediaQuery(
                data: MediaQueryData(textScaler: TextScaler.linear(scale)),
                child: DefaultTextStyle(
                  style: const TextStyle(fontFamily: 'Roboto'),
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: RepaintBoundary(
                      key: key,
                      child: ColoredBox(
                        color: BauDesign.sky,
                        child: MuffinSpeechBubble(
                          greeting: 'Muffin',
                          message: message,
                          portrait: portrait,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.runAsync(
            () => precacheImage(portrait, key.currentContext!),
          );
          await tester.pumpAndSettle();
          expect(find.text(message), findsOneWidget);
          expect(tester.getSize(find.byKey(key)).height, lessThan(840));
          expect(tester.takeException(), isNull);
          if (const bool.fromEnvironment('BAU_CAPTURE') &&
              scale == 1 &&
              message == messages.first) {
            final boundary =
                key.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            await tester.runAsync(() async {
              final image = await boundary.toImage(pixelRatio: 2);
              final data = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              Directory('build/qa1a').createSync(recursive: true);
              File('build/qa1a/pilot-$width.png')
                  .writeAsBytesSync(data!.buffer.asUint8List());
              image.dispose();
            });
          }
        }
      }
    }
  });
}

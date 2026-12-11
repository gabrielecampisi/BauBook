import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:baubook/l10n.dart';
import 'package:baubook/models.dart';
import 'package:baubook/pdf_export.dart';
import 'package:baubook/screens/qr_screen.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

Dog sample({bool long = false}) => Dog(
  id: 'test',
  name: 'Sofì',
  type: AnimalType.cat,
  breed: 'Europeo tigrato',
  microchip: '380260012345678',
  birthDate: DateTime(2020),
  bloodType: 'Non noto',
  allergies: long
      ? 'Pollo e alcuni farmaci; rivolgersi al proprietario prima di somministrare trattamenti. '
            'Il veterinario conosce la storia clinica e le reazioni precedenti.'
      : 'Pollo',
  conditions: long
      ? 'Patologia cronica monitorata regolarmente. Evitare sforzi eccessivi e contattare il proprietario. '
            'Questa è una nota di esempio con dati fittizi, non un consiglio sanitario.'
      : 'Condizione personale',
  ownerName: 'Ada Rossi',
  ownerPhone: '+39 333 123 4567',
);

void main() {
  setUpAll(() => initializeDateFormatting());
  tearDown(() => L10n.code = 'it');

  test('payload bilingue stabile e dati liberi invariati', () {
    final dog = sample();
    final expected = emergencyText(dog);
    for (final lang in L10n.supported) {
      L10n.code = lang;
      expect(emergencyText(dog), expected);
    }
    expect(expected, contains('Specie / Species: Gatto / Cat'));
    expect(
      expected,
      contains('Gruppo sanguigno / Blood type: Non noto / Unknown'),
    );
    expect(expected, contains('Allergie / Allergies: Pollo'));
    expect(expected, contains('Patologie / Conditions: Condizione personale'));
    expect(expected, contains('Nome / Name: Sofì'));
    expect(expected, isNot(contains('Veterinario')));
    dog.bloodType = 'Farmaco personale';
    expect(emergencyText(dog), contains('Blood type: Farmaco personale'));
    dog.type = AnimalType.dog;
    dog.bloodType = 'DEA 1 positivo';
    expect(emergencyText(dog), contains('Specie / Species: Cane / Dog'));
    expect(emergencyText(dog), contains('DEA 1 positivo / DEA 1 positive'));
  });

  test('troppi dati non vengono troncati e producono un errore esplicito', () {
    final dog = sample()..allergies = List.filled(5000, 'x').join();
    expect(() => emergencyQrCode(emergencyText(dog)), throwsFormatException);
  });

  testWidgets('QR troppo pieno: anteprima, PNG e PDF segnalano il problema', (
    tester,
  ) async {
    final dog = sample()..allergies = List.filled(5000, 'x').join();
    await tester.pumpWidget(MaterialApp(home: QrScreen(dog: dog)));
    await tester.pumpAndSettle();
    expect(
      find.text('Troppi dati per creare il QR di emergenza.'),
      findsOneWidget,
    );
    await expectLater(qrPngBytes(emergencyText(dog)), throwsFormatException);
    await expectLater(buildDogPdf(dog), throwsFormatException);
  });

  for (final long in [false, true]) {
    testWidgets(
      'PNG, anteprima e PDF decodificano lo stesso payload ${long ? 'lungo' : 'realistico'}',
      (tester) async {
        final dog = sample(long: long);
        final expected = emergencyText(dog);
        final dir = (await tester.runAsync(
          () => Directory.systemTemp.createTemp('baubook_qr_test_'),
        ))!;
        try {
          final png = File('${dir.path}/qr.png');
          final preview = File('${dir.path}/preview.png');
          final pdf = File('${dir.path}/record.pdf');
          await tester.runAsync(() async {
            await png.writeAsBytes(await qrPngBytes(expected));
            await pdf.writeAsBytes(await buildDogPdf(dog));
          });
          await tester.pumpWidget(MaterialApp(home: QrScreen(dog: dog)));
          await tester.pumpAndSettle();
          final finder = find.byKey(const ValueKey('emergency-qr'));
          await tester.scrollUntilVisible(finder, 250);
          final boundary = tester.renderObject<RenderRepaintBoundary>(finder);
          await tester.runAsync(() async {
            final image = await boundary.toImage(pixelRatio: 3);
            try {
              final bytes = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              await preview.writeAsBytes(bytes!.buffer.asUint8List());
            } finally {
              image.dispose();
            }
          });
          for (final dpi in [150, 300]) {
            final result = (await tester.runAsync(
              () => Process.run('/usr/bin/swift', [
                'test/support/decode_emergency_qr.swift',
                '$dpi',
                png.path,
                preview.path,
                pdf.path,
              ]),
            ))!;
            expect(result.exitCode, 0, reason: '${result.stderr}');
            final decoded = jsonDecode(result.stdout as String) as List;
            for (var i = 0; i < decoded.length; i++) {
              expect(
                decoded[i],
                contains(expected),
                reason: 'image $i at $dpi dpi',
              );
            }
            expect(decoded, hasLength(3));
          }
        } finally {
          await tester.pumpWidget(const SizedBox());
          await tester.runAsync(() => dir.delete(recursive: true));
        }
      },
      skip: !Platform.isMacOS,
    );
  }
}

import 'dart:io';
import 'dart:ui' as ui;

import 'package:baubook/bau_design.dart';
import 'package:baubook/models.dart';
import 'package:baubook/screens/dog_detail_screen.dart';
import 'package:baubook/store.dart';
import 'package:baubook/theme.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

const _types = [
  EntryType.vaccine,
  EntryType.parasite,
  EntryType.deworming,
  EntryType.therapy,
  EntryType.visit,
  EntryType.surgery,
];

const _muffinAssets = [
  'assets/muffin_vaccini.webp',
  'assets/muffin_antiparassitari.webp',
  'assets/muffin_sverminazione.webp',
  'assets/muffin_terapie.webp',
  'assets/muffin_visite.webp',
  'assets/muffin_chirurgia.webp',
];

Finder _muffin(String asset) => find.byWidgetPredicate(
  (w) =>
      w is Image &&
      w.image is AssetImage &&
      (w.image as AssetImage).assetName == asset,
);

void main() {
  setUpAll(() => initializeDateFormatting('it'));
  testWidgets('Sottoschede Salute: navigazione, dati, moduli e stato vuoto', (
    t,
  ) async {
    final capture = Platform.environment['BAU_HEALTH'] == '1';
    if (capture) {
      await t.runAsync(() async {
        for (final weight in ['Regular', 'SemiBold', 'Bold', 'ExtraBold']) {
          final bytes = File('assets/fonts/Baloo2-$weight.ttf')
              .readAsBytesSync();
          await (FontLoader(
            'Baloo2',
          )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
        }
        final bytes = File(
          'build/unit_test_assets/fonts/MaterialIcons-Regular.otf',
        ).readAsBytesSync();
        await (FontLoader(
          'MaterialIcons',
        )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
      });
    }
    if (capture) {
      await t.pumpWidget(const MaterialApp(home: SizedBox()));
      final c = t.element(find.byType(SizedBox).first);
      await t.runAsync(() async {
        for (final asset in ['assets/muffin_salute.webp', ..._muffinAssets]) {
          await rootBundle.load(asset);
          await precacheImage(AssetImage(asset), c);
        }
      });
    }
    final key = GlobalKey();
    addTearDown(() {
      t.view.resetPadding();
      t.view.resetViewPadding();
      return t.binding.setSurfaceSize(null);
    });
    final now = DateTime.now();
    final titles = [
      'Vaccino annuale',
      'Protezione mensile',
      'Vermifugo',
      'Terapia prescritta',
      'Controllo veterinario',
      'Intervento programmato',
    ];
    for (final width in [430.0, 360.0, 800.0]) {
      await t.binding.setSurfaceSize(Size(width, 844));
      final statusTop = width == 360 ? 60.0 : 24.0;
      t.view.viewPadding = FakeViewPadding(
        top: statusTop * t.view.devicePixelRatio,
      );
      t.view.padding = t.view.viewPadding;
      for (final populated in [true, false]) {
        final dog = Dog(
          id: 'health-demo',
          name: 'Luna',
          breed: 'Labrador',
          microchip: '',
          birthDate: DateTime(2020, 1, 1),
          entries: populated
              ? [
                  for (var i = 0; i < _types.length; i++)
                    Entry(
                      id: 'entry-$i',
                      type: _types[i],
                      date: now,
                      title: titles[i],
                      nextDate: i < 3
                          ? now.add(const Duration(days: 30))
                          : null,
                      endDate: i == 3 ? now.add(const Duration(days: 7)) : null,
                      dosage: i == 3 ? 'Come prescritto' : '',
                      notes: 'Nota di prova',
                    ),
                ]
              : [],
        );
        final store = AppStore()..dogs = [dog];
        final before = dog.toJson();
        await t.pumpWidget(const SizedBox());
        await t.pumpWidget(
          ChangeNotifierProvider.value(
            value: store,
            child: RepaintBoundary(
              key: key,
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: buildTheme(false),
                builder: (_, child) => Stack(
                  children: [
                    const Positioned.fill(child: BauBackdrop()),
                    Positioned.fill(child: BauStatusBarSafeArea(child: child!)),
                  ],
                ),
                home: DogDetailScreen(dogId: dog.id),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        await t.tap(find.text('Salute').last);
        await t.pumpAndSettle();
        final muffin = _muffin('assets/muffin_salute.webp');
        final healthMuffinTop = t.getTopLeft(muffin);
        expect(healthMuffinTop.dy, greaterThanOrEqualTo(statusTop));
        expect(
          t.getTopLeft(find.byType(AppBar)).dy,
          greaterThanOrEqualTo(statusTop),
        );
        final healthPanelTop = t.getTopLeft(find.byType(BauPanel).first);
        final healthGap =
            t.getTopLeft(find.byType(ServiceCard).first).dy -
            t.getBottomLeft(find.byType(BauPanel).first).dy;
        for (var i = 0; i < _types.length; i++) {
          final type = _types[i];
          final label = find.text('${type.label} (${populated ? 1 : 0})');
          await t.ensureVisible(label);
          await t.tap(label);
          await t.pumpAndSettle();
          expect(find.text(type.label), findsWidgets);
          expect(find.byType(EntryList), findsOneWidget);
          final entryMuffin = _muffin(_muffinAssets[i]);
          expect(entryMuffin, findsOneWidget);
          expect(muffin, findsNothing);
          final pawOffset = switch (type) {
            EntryType.parasite => 29,
            EntryType.therapy => 24,
            _ => 0,
          };
          final offset = t.getSize(entryMuffin).height * pawOffset / 640;
          expect(t.getTopLeft(entryMuffin).dx, healthMuffinTop.dx);
          expect(
            t.getTopLeft(entryMuffin).dy,
            closeTo(healthMuffinTop.dy + offset, 0.01),
          );
          expect(t.getTopLeft(find.byType(BauPanel).first), healthPanelTop);
          expect(find.byType(BauPanel), findsWidgets);
          final firstCard = populated
              ? find.byType(SurfaceCard).first
              : find.byType(BauPanel).at(1);
          expect(
            t.getTopLeft(firstCard).dy -
                t.getBottomLeft(find.byType(BauPanel).first).dy,
            healthGap,
          );
          if (populated) {
            expect(find.text(titles[i]), findsOneWidget);
            expect(find.text('Nota di prova'), findsOneWidget);
            expect(find.text('Modifica'), findsOneWidget);
            expect(find.text('Elimina'), findsOneWidget);
          } else {
            expect(find.text('Nessun elemento'), findsOneWidget);
          }
          expect(t.takeException(), isNull);
          if (capture && width == 430 && populated) {
            await t.pumpAndSettle();
            await t.runAsync(() async {
              final boundary =
                  key.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary;
              final image = await boundary.toImage(pixelRatio: 2);
              final data = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              Directory('build/qa_health').createSync(recursive: true);
              File('build/qa_health/${type.name}.png')
                  .writeAsBytesSync(data!.buffer.asUint8List());
              image.dispose();
            });
          }
          await t.tap(find.byType(FloatingActionButton));
          await t.pumpAndSettle();
          expect(find.byType(EntrySheet), findsOneWidget);
          expect(t.widget<EntrySheet>(find.byType(EntrySheet)).type, type);
          Navigator.of(t.element(find.byType(EntrySheet))).pop();
          await t.pumpAndSettle();
          await t.tap(find.byTooltip('Indietro'));
          await t.pumpAndSettle();
          expect(t.takeException(), isNull);
        }
        expect(dog.toJson(), before);
      }
    }
  });
}

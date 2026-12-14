import 'package:intl/date_symbol_data_local.dart';

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:baubook/store.dart';
import 'package:baubook/screens/expenses_screen.dart';
import 'package:baubook/models.dart';
import 'package:baubook/l10n.dart';
import 'package:baubook/screens/dog_list_screen.dart';

import 'support/i18n_scan.dart';

void main() {
  setUpAll(() => initializeDateFormatting('it'));
  testWidgets('Home adapts to records, languages and text sizes', (t) async {
    final capture = Platform.environment['BAU_HOME'];
    if (capture != null) {
      await t.runAsync(() async {
        for (final weight in ['Regular', 'Bold']) {
          final bytes = File(
            '${Platform.environment["FLUTTER_ROOT"]}/bin/cache/artifacts/material_fonts/Roboto-$weight.ttf',
          ).readAsBytesSync();
          await (FontLoader(
            'Roboto',
          )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
        }
        for (final weight in ['Regular', 'SemiBold', 'Bold', 'ExtraBold']) {
          final bytes = File('assets/fonts/Baloo2-$weight.ttf')
              .readAsBytesSync();
          await (FontLoader(
            'Baloo2',
          )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
        }
        await (FontLoader('MaterialIcons')..addFont(
              Future.value(
                ByteData.sublistView(
                  File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf')
                      .readAsBytesSync(),
                ),
              ),
            ))
            .load();
      });
    }
    final now = DateTime.now();
    final key = GlobalKey();
    Future<void> snapshot(String name) async {
      await t.runAsync(() async {
        final b =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 2);
        File('build/qa1b/$name.png').writeAsBytesSync(
          (await img.toByteData(format: ui.ImageByteFormat.png))!.buffer
              .asUint8List(),
        );
        img.dispose();
      });
    }

    addTearDown(() {
      L10n.code = 'it';
      return t.binding.setSurfaceSize(null);
    });
    for (final width
        in capture == null ? [360, 390, 430] : [360, 390, 430, 600, 900]) {
      await t.binding.setSurfaceSize(Size(width.toDouble(), 844));
      for (final count in capture == 'before' ? [7] : [7, 0, 1, 20]) {
        for (final lang in capture == 'before' ? ['it'] : L10n.supported) {
          L10n.code = lang;
          for (final scale in capture == 'before' ? [1.0] : [1.0, 1.3, 1.6]) {
            final store = AppStore()
              ..wizardCompleted = true
              ..lastBackup = now
              ..dogs = List.generate(
                count,
                (i) => Dog(
                  id: '$i',
                  name: count == 20
                      ? 'Nome molto lungo animale $i'
                      : [
                          'Luna',
                          'Milo',
                          'Nina',
                          'Leo',
                          'Kira',
                          'Oliver',
                          'Pippo',
                        ][i],
                  type: i.isOdd ? AnimalType.cat : AnimalType.dog,
                  sex: i.isOdd ? 'Femmina' : 'Maschio',
                  breed: i.isOdd ? 'Europeo' : 'Labrador',
                  ownerName: 'Anna',
                  microchip: '',
                  birthDate: i == 1
                      ? now
                      : DateTime(now.year - 3, now.month - 2, now.day),
                  entries: i < 2
                      ? [
                          Entry(
                            id: 'e$i',
                            type: EntryType.parasite,
                            date: now.subtract(const Duration(days: 30)),
                            title: 'Antiparassitario',
                            nextDate: now.subtract(Duration(days: 1 - i)),
                          ),
                        ]
                      : [],
                ),
              );
            if (capture != null && count == 7 && lang == 'it' && scale == 1) {
              await t.pumpWidget(const MaterialApp(home: SizedBox()));
              final c = t.element(find.byType(SizedBox).first);
              await t.runAsync(() async {
                for (final path in [
                  'assets/paw_cat.png',
                  'assets/paw_dog.png',
                  'assets/assistant.png',
                  'assets/app_icon.png',
                  'assets/muffin_home.webp',
                  'assets/logo_baubook.png',
                ]) {
                  await precacheImage(AssetImage(path), c);
                }
              });
            }
            // Scarica l'albero precedente: senza questo il ListView conserva
            // l'offset di scorrimento tra un caso e l'altro.
            await t.pumpWidget(const SizedBox());
            await t.pumpWidget(
              ChangeNotifierProvider.value(
                value: store,
                child: MaterialApp(
                  key: UniqueKey(),
                  home: Builder(
                    builder: (c) => MediaQuery(
                      data: MediaQuery.of(c)
                          .copyWith(textScaler: TextScaler.linear(scale)),
                      child: RepaintBoundary(
                        key: key,
                        child: const DogListScreen(),
                      ),
                    ),
                  ),
                ),
              ),
            );
            await t.pumpAndSettle();
            expect(catalogLeaks(t, lang), isEmpty, reason: '$lang home');
            expect(
              find.text(tr('Benvenuto in BauBook')),
              count == 0 ? findsOneWidget : findsNothing,
            );
            expect(find.byType(DogListScreen), findsOneWidget);
            if (count > 0) {
              expect(
                find.text(store.dogs.first.name),
                findsOneWidget,
                reason: 'w=$width count=$count lang=$lang scale=$scale',
              );
            }
            if (capture != null && count == 7 && lang == 'it' && scale == 1) {
              Directory('build/qa1b').createSync(recursive: true);
              await t.pumpAndSettle();
              await snapshot('$capture-$width');
            }
            if (capture != 'before' && count > 0) {
              await t.scrollUntilVisible(
                find.text(tr('Spese')),
                480,
                maxScrolls: 60,
              );
              await t.pumpAndSettle();
              expect(find.text(tr('Spese')), findsOneWidget);
              if (capture == 'after' &&
                  count == 7 &&
                  lang == 'it' &&
                  scale == 1) {
                await t.drag(
                  find.byType(ListView).first,
                  const Offset(0, -600),
                );
                await t.pumpAndSettle();
                await snapshot('actions-$width');
              }
              if (width == 390 && lang == 'it' && scale == 1 && count <= 7) {
                await t.ensureVisible(
                  find.text('Dati proprietario e veterinario'),
                );
                await t.tap(find.text('Dati proprietario e veterinario'));
                await t.pumpAndSettle();
                expect(find.text('Dati veterinario'), findsOneWidget);
                expect(find.text('Dati proprietario'), findsOneWidget);
                expect(find.byType(TextField), findsNWidgets(6));
                await t.tap(find.byTooltip('Indietro'));
                await t.pumpAndSettle();
                await t.ensureVisible(find.text('Spese'));
                await t.tap(find.text('Spese'));
                await t.pumpAndSettle();
                if (count > 1) {
                  expect(find.text(l10n.msgTotale), findsNothing);
                  await t.tap(
                    find.widgetWithText(ListTile, store.dogs.first.name).last,
                  );
                  await t.pumpAndSettle();
                }
                expect(find.byType(ExpensesScreen), findsOneWidget);
                expect(
                  t.widget<ExpensesScreen>(find.byType(ExpensesScreen)).dog?.id,
                  store.dogs.first.id,
                );
              }
            }
            expect(t.takeException(), isNull);
          }
        }
      }
    }
  });

  testWidgets('Home riempie gli schermi larghi', (t) async {
    final now = DateTime.now();
    addTearDown(() => t.binding.setSurfaceSize(null));
    for (final width in [600.0, 673.0, 900.0]) {
      final store = AppStore()
        ..wizardCompleted = true
        ..lastBackup = now
        ..dogs = List.generate(
          4,
          (i) => Dog(
            id: '$i',
            name: ['Luna', 'Milo', 'Nina', 'Leo'][i],
            sex: i.isOdd ? 'Femmina' : 'Maschio',
            breed: 'Labrador',
            ownerName: 'Anna',
            microchip: '',
            birthDate: DateTime(now.year - 3, now.month - 2, now.day),
          ),
        );
      await t.binding.setSurfaceSize(Size(width, 900));
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(
        ChangeNotifierProvider.value(
          value: store,
          child: const MaterialApp(home: DogListScreen()),
        ),
      );
      await t.pumpAndSettle();
      expect(t.getSize(find.byType(ListView).first).width, width);
      final first = t.getTopLeft(find.text('Luna')).dy;
      final second = t.getTopLeft(find.text('Milo')).dy;
      if (width >= 760) {
        expect(second, first);
      } else {
        expect(second, greaterThan(first));
      }
      expect(t.takeException(), isNull);
    }
  });

  testWidgets('Pulsante Agent compatto e contenuto non coperto', (t) async {
    addTearDown(() => t.binding.setSurfaceSize(null));
    final now = DateTime.now();
    for (final scale in [1.0, 1.8]) {
      final store = AppStore()
        ..wizardCompleted = true
        ..muffinCuriositiesEnabled = false
        ..lastBackup = now
        ..dogs = [
          for (var i = 0; i < 6; i++)
            Dog(
              id: '$i',
              name: 'Cane$i',
              sex: 'Maschio',
              breed: 'Labrador',
              ownerName: 'Anna',
              microchip: '',
              birthDate: DateTime(now.year - 3, now.month, now.day),
            ),
        ];
      await t.binding.setSurfaceSize(const Size(320, 700));
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(
        ChangeNotifierProvider.value(
          value: store,
          child: MaterialApp(
            builder: (c, child) => MediaQuery(
              data: MediaQuery.of(c)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: const DogListScreen(),
          ),
        ),
      );
      await t.pumpAndSettle();
      final fab = t.getRect(
        find.byWidgetPredicate((w) => '${w.runtimeType}' == '_AgentButton'),
      );
      expect(fab.width, lessThanOrEqualTo(80));
      expect(fab.width, greaterThanOrEqualTo(48));
      await t.drag(find.byType(ListView).first, const Offset(0, -5000));
      await t.pumpAndSettle();
      // The late-loading quiz card can add height after the first drag.
      await t.drag(find.byType(ListView).first, const Offset(0, -5000));
      await t.pumpAndSettle();
      final listBottom = t.getRect(find.byType(ListView).first).bottom;
      // The quiz card is the last block of the Home, after the records.
      final quizCard = find.byKey(const ValueKey('muffin-quiz-card'));
      final lastCard = t.getRect(
        quizCard.evaluate().isNotEmpty
            ? quizCard
            : find.textContaining('Cane5').last,
      );
      expect(lastCard.bottom, lessThanOrEqualTo(fab.top));
      expect(listBottom, greaterThan(lastCard.bottom));
      expect(t.takeException(), isNull);
    }
  });
}

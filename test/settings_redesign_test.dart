import 'dart:io';
import 'dart:ui' as ui;

import 'package:baubook/changelog.dart';
import 'package:baubook/bau_design.dart';
import 'package:baubook/l10n.dart';
import 'package:baubook/screens/backup_screen.dart';
import 'package:baubook/screens/more_sheet.dart';
import 'package:baubook/screens/useful_contacts_screen.dart';
import 'package:baubook/store.dart';
import 'package:baubook/theme.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

void main() {
  testWidgets(
    'Impostazioni: grafica, asset, navigazione e funzioni originali',
    (t) async {
      final capture = Platform.environment['BAU_SETTINGS'] == '1';
      final originalLang = L10n.code;
      addTearDown(() {
        L10n.code = originalLang;
        t.view.resetPadding();
        t.view.resetViewPadding();
        return t.binding.setSurfaceSize(null);
      });
      const asset = 'assets/muffin_impostazioni.webp';
      await t.pumpWidget(const MaterialApp(home: SizedBox()));
      if (capture) {
        final c = t.element(find.byType(SizedBox).first);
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
          await rootBundle.load(asset);
          await precacheImage(const AssetImage(asset), c);
        });
      }
      final key = GlobalKey();
      for (final width in [430.0, 320.0, 800.0]) {
        await t.binding.setSurfaceSize(Size(width, 844));
        final statusTop = width == 320 ? 60.0 : 24.0;
        t.view.viewPadding = FakeViewPadding(
          top: statusTop * t.view.devicePixelRatio,
        );
        t.view.padding = t.view.viewPadding;
        for (final locale in ['it', 'de']) {
          L10n.code = locale;
          await t.pumpWidget(const SizedBox());
          await t.pumpWidget(
            ChangeNotifierProvider.value(
              value: AppStore(),
              child: RepaintBoundary(
                key: key,
                child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: buildTheme(false),
                  builder: (_, child) => BauStatusBarSafeArea(child: child!),
                  home: Builder(
                    builder: (context) => Scaffold(
                      body: Center(
                        child: TextButton(
                          onPressed: () => showMoreSheet(context),
                          child: const Text('OPEN'),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await t.pumpAndSettle();
          Future<void> open() async {
            await t.tap(find.text('OPEN'));
            await t.pumpAndSettle();
            expect(find.text(tr('Impostazioni')), findsOneWidget);
          }

          Future<void> tapCard(String title) async {
            final finder = find.byWidgetPredicate(
              (w) =>
                  w is Text &&
                  (w.data == tr(title) ||
                      w.textSpan?.toPlainText(includePlaceholders: false) ==
                          tr(title)),
            );
            if (finder.evaluate().isEmpty) {
              await t.scrollUntilVisible(finder, 250);
            }
            await t.ensureVisible(finder);
            await t.pumpAndSettle();
            await t.tap(finder);
            await t.pumpAndSettle();
            expect(t.takeException(), isNull);
          }

          await open();
          final muffin = find.byWidgetPredicate(
            (w) =>
                w is Image &&
                w.image is AssetImage &&
                (w.image as AssetImage).assetName == asset,
          );
          expect(muffin, findsOneWidget);
          final mascotRect = t.getRect(muffin);
          final backRect = t.getRect(find.byTooltip(tr('Indietro')));
          expect(mascotRect.overlaps(backRect), isFalse);
          expect(backRect.top, greaterThanOrEqualTo(statusTop));
          final listRect = t.getRect(find.byType(ListView));
          expect(
            (mascotRect.center.dx - listRect.center.dx).abs(),
            lessThan(2),
          );
          final panel = t.getRect(
            find.byKey(const ValueKey('settings-first-panel')),
          );
          expect(panel.top, greaterThan(mascotRect.bottom));
          expect(
            find.text(
              tr(
                'Qui trovi altre funzionalità e le impostazioni per sfruttare al meglio BauBook',
              ),
            ),
            findsOneWidget,
          );
          if (capture && locale == 'it') {
            await t.runAsync(() async {
              final boundary =
                  key.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary;
              final image = await boundary.toImage(pixelRatio: 2);
              final data = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              Directory('build/qa_settings').createSync(recursive: true);
              File('build/qa_settings/settings-${width.toInt()}.png')
                  .writeAsBytesSync(data!.buffer.asUint8List());
              image.dispose();
            });
          }
          await tapCard("Condividi l'app");
          expect(find.byType(QrImageView), findsOneWidget);
          expect(find.text(tr('Condividi link')), findsOneWidget);
          expect(find.text(tr('Apri pagina')), findsOneWidget);
          await t.tap(find.text(tr('Chiudi')));
          await t.pumpAndSettle();
          await tapCard('Backup e ripristino');
          expect(find.byType(BackupScreen), findsOneWidget);
          Navigator.of(t.element(find.byType(BackupScreen))).pop();
          await t.pumpAndSettle();
          await open();
          await tapCard('Regala un biscotto a Muffin');
          expect(find.text(tr('Sostieni BauBook')), findsOneWidget);
          Navigator.of(t.element(find.text(tr('Sostieni BauBook')))).pop();
          await t.pumpAndSettle();
          await open();
          await tapCard('Contatti Utili');
          expect(find.byType(UsefulContactsScreen), findsOneWidget);
          Navigator.of(t.element(find.byType(UsefulContactsScreen))).pop();
          await t.pumpAndSettle();
          await open();
          await tapCard('Novità');
          expect(find.byType(AlertDialog), findsOneWidget);
          expect(find.text('v$appVersion'), findsWidgets);
          await t.tap(find.text(tr('Chiudi')));
          await t.pumpAndSettle();
          await open();
          await t.tap(find.byTooltip(tr('Indietro')));
          await t.pumpAndSettle();
          expect(find.text('OPEN'), findsOneWidget);
          expect(t.takeException(), isNull);
        }
      }
    },
  );
}

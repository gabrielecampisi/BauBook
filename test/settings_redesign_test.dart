import 'dart:io';
import 'dart:ui' as ui;

import 'package:baubook/changelog.dart';
import 'package:baubook/bau_design.dart';
import 'package:baubook/l10n.dart';
import 'package:baubook/screens/backup_screen.dart';
import 'package:baubook/screens/auto_backup_screen.dart';
import 'package:baubook/screens/settings_layout.dart';
import 'package:baubook/screens/more_sheet.dart';
import 'package:baubook/screens/useful_contacts_screen.dart';
import 'package:baubook/store.dart';
import 'package:baubook/theme.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'support/i18n_scan.dart';

void main() {
  setUpAll(() => initializeDateFormatting());

  test('Stitches keep the same corner centre as the border', () {
    // Radius 23 outside, white border 2, stitch inset 6.
    const painter = BauStitchPainter(radius: 21);
    final bounds = painter.stitchBounds(const Size(280, 70))!;
    expect(bounds.outerRect, const Rect.fromLTWH(6, 6, 268, 58));
    expect(bounds.tlRadiusX, 15);
    expect(bounds.left + bounds.tlRadiusX, 21);
    expect(bounds.top + bounds.tlRadiusY, 21);

    // A pill is first limited by its height before reducing the radius.
    final pill = const BauStitchPainter(
      radius: 997,
      inset: 4,
    ).stitchBounds(const Size(160, 42))!;
    expect(pill.tlRadiusX, 17);
    expect(pill.top + pill.tlRadiusY, 21);
    // Speech bubbles have an offset outer rectangle; the same rule applies.
    final intro = BauStitchPainter.boundsFor(
      const Rect.fromLTWH(1, 1, 260, 90),
      radius: 26,
      inset: 10,
    )!;
    expect(intro.top + intro.tlRadiusY, 27);
    expect(intro.left + intro.tlRadiusX, 27);
    // Shallow cards and high-radius custom themes must remain inside.
    final shallow = const BauStitchPainter(radius: 40)
        .stitchBounds(const Size(300, 32))!;
    expect(shallow.tlRadiusX, 10);
    expect(shallow.top + shallow.tlRadiusY, 16);
    expect(const BauStitchPainter().stitchBounds(const Size(10, 10)), isNull);
    expect(
      const BauStitchPainter(radius: 4)
          .stitchBounds(const Size(100, 44))!
          .tlRadiusX,
      0,
    );
  });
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
            find.byKey(const ValueKey('settings-hero-panel')),
          );
          final stitchPainters = t
              .widgetList<CustomPaint>(
                find.descendant(
                  of: find.byType(SettingsPageLayout),
                  matching: find.byType(CustomPaint),
                ),
              )
              .map((widget) => widget.painter)
              .whereType<BauStitchPainter>();
          expect(stitchPainters, isNotEmpty);
          for (final painter in stitchPainters) {
            final bounds = painter.stitchBounds(const Size(280, 70));
            expect(bounds, isNotNull);
            expect(bounds!.tlRadiusX, lessThanOrEqualTo(painter.radius));
          }

          expect(
            (mascotRect.top + mascotRect.height * .99 - panel.top).abs(),
            lessThan(4),
          );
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
          // Il back riporta alle Impostazioni, non alla Home.
          expect(find.byType(SettingsPageLayout), findsOneWidget);
          await tapCard('Regala un biscotto a Muffin');
          expect(find.text(tr('Sostieni BauBook')), findsOneWidget);
          Navigator.of(t.element(find.text(tr('Sostieni BauBook')))).pop();
          await t.pumpAndSettle();
          expect(find.byType(SettingsPageLayout), findsOneWidget);
          await tapCard('Contatti Utili');
          expect(find.byType(UsefulContactsScreen), findsOneWidget);
          Navigator.of(t.element(find.byType(UsefulContactsScreen))).pop();
          await t.pumpAndSettle();
          expect(find.byType(SettingsPageLayout), findsOneWidget);
          await tapCard('Novità');
          expect(find.byType(AlertDialog), findsOneWidget);
          expect(find.text('v$appVersion'), findsWidgets);
          await t.tap(find.text(tr('Chiudi')));
          await t.pumpAndSettle();
          expect(find.byType(SettingsPageLayout), findsOneWidget);
          // La lista è scorsa in basso: si torna in cima per usare il back.
          for (var i = 0; i < 6; i++) {
            await t.drag(find.byType(ListView).first, const Offset(0, 400));
            await t.pumpAndSettle();
          }
          await t.tap(find.byTooltip(tr('Indietro')));
          await t.pumpAndSettle();
          expect(find.text('OPEN'), findsOneWidget);
          expect(t.takeException(), isNull);
        }
      }
    },
  );
  testWidgets('Sottopagine Impostazioni: cinque lingue e testo ingrandito', (
    t,
  ) async {
    final originalLang = L10n.code;
    addTearDown(() {
      L10n.code = originalLang;
      t.view.resetPadding();
      t.view.resetViewPadding();
      return t.binding.setSurfaceSize(null);
    });
    for (final (locale, width, fontScale) in [
      ('it', 320.0, 1.6),
      ('de', 320.0, 1.6),
      ('fr', 390.0, 1.3),
      ('es', 800.0, 1.6),
      ('en', 430.0, 1.0),
      ('it', 1440.0, 1.0),
    ]) {
      L10n.code = locale;
      await t.binding.setSurfaceSize(Size(width, 844));
      t.view.viewPadding = FakeViewPadding(top: 32 * t.view.devicePixelRatio);
      t.view.padding = t.view.viewPadding;
      final store = AppStore();
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(
        ChangeNotifierProvider.value(
          value: store,
          child: MaterialApp(
            theme: buildTheme(false),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(fontScale)),
              child: BauStatusBarSafeArea(child: child!),
            ),
            home: Builder(
              builder: (context) => Scaffold(
                body: Column(
                  children: [
                    TextButton(
                      onPressed: () => showMoreSheet(context),
                      child: const Text('OPEN'),
                    ),
                    TextButton(
                      onPressed: () => openDonation(context),
                      child: const Text('DONATE'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const BackupScreen()),
                      ),
                      child: const Text('BACKUP'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const AutoBackupScreen(),
                        ),
                      ),
                      child: const Text('AUTO'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const UsefulContactsScreen(),
                        ),
                      ),
                      child: const Text('CONTACTS'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      for (final (route, asset) in [
        ('OPEN', 'impostazioni'),
        ('BACKUP', 'backup'),
        ('AUTO', 'backup'),
        ('CONTACTS', 'contatti'),
        ('DONATE', 'donazioni'),
      ]) {
        await t.tap(find.text(route));
        await t.pumpAndSettle();
        expect(find.byType(SettingsPageLayout), findsOneWidget);
        expect(catalogLeaks(t, locale), isEmpty, reason: '$route $locale');
        final rect = t.getRect(find.byType(ListView));
        expect(rect.width, closeTo(width, 1));
        expect((rect.center.dx - width / 2).abs(), lessThan(1));
        if (route == 'OPEN' && width == 1440) {
          final first = t.getRect(
            find.byKey(const ValueKey('settings-first-panel')),
          );
          final second = t.getRect(find.text(tr('Backup e ripristino')));
          expect(second.left, greaterThan(first.right));
          await t.binding.setSurfaceSize(const Size(390, 844));
          await t.pumpAndSettle();
          final firstNarrow = t.getRect(
            find.byKey(const ValueKey('settings-first-panel')),
          );
          final secondNarrow = t.getRect(find.text(tr('Backup e ripristino')));
          expect(secondNarrow.top, greaterThan(firstNarrow.bottom));
          expect(t.takeException(), isNull);
          await t.binding.setSurfaceSize(Size(width, 844));
          await t.pumpAndSettle();
        }
        final mascot = find.byWidgetPredicate(
          (w) =>
              w is Image &&
              w.image is AssetImage &&
              (w.image as AssetImage).assetName == 'assets/muffin_$asset.webp',
        );
        final hero = t.getRect(mascot);
        final back = t.getRect(find.byTooltip(tr('Indietro')));
        expect(hero.overlaps(back), false);
        expect(back.top, greaterThanOrEqualTo(32));
        expect(t.takeException(), isNull);
        // Scorrere anche ciò che non è montato inizialmente dal ListView.
        for (var i = 0; i < 5; i++) {
          await t.drag(find.byType(ListView), const Offset(0, -350));
          await t.pumpAndSettle();
          expect(
            t.takeException(),
            isNull,
            reason: '$route / $locale / $fontScale',
          );
        }
        Navigator.of(t.element(find.byType(SettingsPageLayout))).pop();
        await t.pumpAndSettle();
      }
    }
  });
}

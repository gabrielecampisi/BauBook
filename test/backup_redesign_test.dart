import 'dart:io';
import 'dart:ui' as ui;

import 'package:baubook/bau_design.dart';
import 'package:baubook/l10n.dart';
import 'package:baubook/screens/auto_backup_screen.dart';
import 'package:baubook/screens/backup_screen.dart';
import 'package:baubook/store.dart';
import 'package:baubook/theme.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _BackupStore extends AppStore {
  int changes = 0;
  @override
  Future<void> setAutoBackup({
    bool? enabled,
    String? dir,
    int? days,
    int? keep,
  }) async {
    if (enabled != null) {
      autoBackupEnabled = enabled;
      changes++;
    }
    notifyListeners();
  }
}

void main() {
  testWidgets('Backup: template, azioni, switch e responsive', (t) async {
    final originalLang = L10n.code;
    L10n.code = 'it';
    addTearDown(() {
      L10n.code = originalLang;
      t.view.resetPadding();
      t.view.resetViewPadding();
      return t.binding.setSurfaceSize(null);
    });
    final capture = Platform.environment['BAU_BACKUP_CAPTURE'] == '1';
    const asset = 'assets/muffin_backup.webp';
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
    for (final width in [390.0, 320.0, 800.0]) {
      await t.binding.setSurfaceSize(Size(width, 844));
      final statusTop = width == 320 ? 60.0 : (width == 390 ? 24.0 : 0.0);
      t.view.viewPadding = FakeViewPadding(
        top: statusTop * t.view.devicePixelRatio,
      );
      // Simula anche un inset MediaQuery già consumato dalla route.
      t.view.padding = FakeViewPadding(
        top: width == 320 ? 0 : statusTop * t.view.devicePixelRatio,
      );
      final store = _BackupStore()
        ..autoBackupDays = width == 390 ? 1 : 7
        ..autoBackupKeep = width == 390 ? 3 : 5;
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(
        ChangeNotifierProvider<AppStore>.value(
          value: store,
          child: RepaintBoundary(
            key: key,
            child: MaterialApp(
              theme: buildTheme(false),
              debugShowCheckedModeBanner: false,
              builder: (_, child) => BauStatusBarSafeArea(child: child!),
              home: const BackupScreen(),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Backup e Ripristino'), findsOneWidget);
      expect(find.byType(BauBackdrop), findsOneWidget);
      final muffin = find.byWidgetPredicate(
        (w) =>
            w is Image &&
            w.image is AssetImage &&
            (w.image as AssetImage).assetName == asset,
      );
      expect(muffin, findsOneWidget);
      for (final header in [
        muffin,
        find.byTooltip('Indietro'),
        find.text('Backup e Ripristino'),
      ]) {
        expect(t.getTopLeft(header).dy, greaterThanOrEqualTo(statusTop + 8));
      }
      final mascotRect = t.getRect(muffin);
      final backRect = t.getRect(find.byTooltip('Indietro'));
      expect(mascotRect.overlaps(backRect), isFalse);
      final panel = t.getRect(find.byKey(const ValueKey('backup-hero-panel')));
      // Bordo effettivo delle zampe: il PNG termina al 93,6% dell'altezza.
      expect(
        (mascotRect.top + mascotRect.height * .936 - panel.top).abs(),
        lessThan(3),
      );
      expect(find.text('Backup sul cloud'), findsOneWidget);
      expect(find.text('Backup locale'), findsOneWidget);
      expect(find.text('Ripristino locale'), findsOneWidget);
      expect(find.text(store.autoBackupSummary), findsOneWidget);
      expect(find.byType(BottomNavigationBar), findsNothing);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byTooltip('PDF'), findsNothing);
      expect(t.takeException(), isNull);
      if (capture && width == 390) {
        await t.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage(pixelRatio: 2);
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          Directory('build/qa_backup').createSync(recursive: true);
          File('build/qa_backup/backup-390.png')
              .writeAsBytesSync(data!.buffer.asUint8List());
          image.dispose();
        });
      }
      await t.tap(find.byTooltip('Informazioni sul backup'));
      await t.pumpAndSettle();
      expect(find.text('Informazioni sul backup'), findsOneWidget);
      await t.tap(find.text('Chiudi'));
      await t.pumpAndSettle();
      for (final title in ['Backup sul cloud', 'Backup locale']) {
        await t.ensureVisible(find.text(title));
        await t.tap(find.text(title));
        await t.pumpAndSettle();
        expect(find.text('Proteggi il backup'), findsOneWidget);
        final keys = find.widgetWithText(
          CheckboxListTile,
          l10n.backupIncludeApiKeys,
        );
        expect(t.widget<CheckboxListTile>(keys).value, false);
        expect(t.widget<CheckboxListTile>(keys).onChanged, isNull);
        await t.enterText(find.byType(TextField), 'test-password');
        await t.pumpAndSettle();
        expect(t.widget<CheckboxListTile>(keys).value, true);
        expect(t.widget<CheckboxListTile>(keys).onChanged, isNotNull);

        await t.tap(find.text('Annulla'));
        await t.pumpAndSettle();
      }
      final toggle = find.byType(Switch);
      await t.ensureVisible(toggle);
      await t.tap(toggle);
      await t.pumpAndSettle();
      expect(store.autoBackupEnabled, false);
      expect(store.changes, 1);
      expect(t.widget<Switch>(toggle).value, false);
      await t.tap(toggle);
      await t.pumpAndSettle();
      expect(store.autoBackupEnabled, true);
      expect(store.changes, 2);
      final settings = find.byKey(const ValueKey('automatic-backup-settings'));
      expect(settings, findsOneWidget);
      await t.ensureVisible(settings);
      await t.tap(settings);
      await t.pumpAndSettle();
      expect(find.byType(AutoBackupScreen), findsOneWidget);
      Navigator.of(t.element(find.byType(AutoBackupScreen))).pop();
      await t.pumpAndSettle();
      expect(find.byType(BackupScreen), findsOneWidget);
      expect(t.takeException(), isNull);
    }
  });
  testWidgets('dialog password del backup tradotto', (t) async {
    addTearDown(() => L10n.code = 'it');
    for (final lang in L10n.supported) {
      L10n.code = lang;
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(
        ChangeNotifierProvider<AppStore>.value(
          value: _BackupStore(),
          child: MaterialApp(
            theme: buildTheme(false),
            home: const BackupScreen(),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.ensureVisible(find.text(tr('Backup locale')));
      await t.tap(find.text(tr('Backup locale')));
      await t.pumpAndSettle();
      for (final key in [
        'Proteggi il backup',
        'Continua',
        'Password (opzionale)',
        'Con una password il file viene cifrato (AES-GCM): senza di essa non si può ripristinare. Lascia vuoto per un backup normale.',
      ]) {
        expect(find.text(tr(key)), findsWidgets, reason: '$lang: $key');
        if (lang != 'it') expect(tr(key), isNot(key));
      }
      await t.tap(find.text(tr('Annulla')));
      await t.pumpAndSettle();
      await t.pump(const Duration(milliseconds: 600));
    }
  });
}

import 'dart:io';
import 'dart:ui' as ui;

import 'package:baubook/l10n.dart';
import 'package:baubook/appearance.dart';
import 'package:baubook/models.dart';
import 'package:baubook/screens/plus_widget_settings_screen.dart';
import 'package:baubook/store.dart';
import 'package:baubook/theme.dart';
import 'package:baubook/widget_bridge.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

const capture = bool.fromEnvironment('BAUBOOK_WIDGET_CAPTURE');
const kinds = ['deadlines', 'therapy', 'muffin', 'stats', 'quick'];
const mascots = [
  'assets/muffin_promemoria.webp',
  'assets/muffin_terapie.webp',
  'assets/muffin_wizard_5.webp',
  'assets/muffin_analisi.webp',
  'assets/muffin_wizard_6.webp',
];

AppStore demoStore() {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  Dog animal(String name, int days, double weight) => Dog(
    id: 'preview-$name',
    name: name,
    breed: '',
    microchip: '',
    birthDate: DateTime(2021),
    entries: [
      Entry(
        id: 'vaccine-$name',
        type: EntryType.vaccine,
        date: today,
        title: l10n.msgVaccinazione,
        nextDate: today.add(Duration(days: days)),
      ),
      Entry(
        id: 'weight-$name',
        type: EntryType.weight,
        date: today,
        value: weight,
      ),
      Entry(
        id: 'therapy-$name',
        type: EntryType.therapy,
        date: today,
        title: l10n.msgTerapia,
        reminders: const [TherapyReminder(hour: 8)],
      ),
    ],
  );
  return AppStore()..dogs = [animal('Milo', 5, 12.4), animal('Luna', 12, 4.1)];
}

void main() {
  setUpAll(() => initializeDateFormatting());
  tearDown(() => L10n.code = 'it');

  testWidgets('previews fit narrow and large-text layouts', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final oldDetails = WidgetBridge.instance.details;
    addTearDown(() => WidgetBridge.instance.details = oldDetails);
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    for (final language in L10n.supported) {
      L10n.code = language;
      for (final (scale, dark, details) in [
        (1.0, false, true),
        (1.8, true, false),
      ]) {
        WidgetBridge.instance.details = details;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pumpWidget(const SizedBox());
        final store = demoStore();
        if (dark) {
          store.appearance = const BauAppearance(
            selected: 'dark-test',
            custom: {
              'dark-test': BauPalette(
                background: Color(0xff171c24),
                panel: Color(0xff242832),
                secondaryPanel: Color(0xff384252),
                accent: Color(0xff96c6ef),
              ),
            },
          );
        }
        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: store,
            child: MaterialApp(
              locale: Locale(language),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              theme: buildTheme(dark),
              home: const PlusWidgetSettingsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        for (final kind in kinds) {
          final finder = find.byKey(ValueKey('widget-preview-$kind'));
          await tester.scrollUntilVisible(
            finder,
            250,
            scrollable: find.byType(Scrollable).first,
          );
          expect(finder, findsOneWidget, reason: '$language $scale $kind');
          expect(
            tester.takeException(),
            isNull,
            reason: '$language $scale $kind',
          );
          if (kind == 'deadlines') {
            expect(
              find.descendant(of: finder, matching: find.text('Milo')),
              details ? findsOneWidget : findsNothing,
            );
          }
        }
      }
    }
  }, skip: !const bool.fromEnvironment('BAUBOOK_PLUS_PREVIEW'));

  testWidgets('render actual widget previews for launcher', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final generated = <String, Uint8List>{};
    await tester.runAsync(() async {
      for (final weight in ['Regular', 'SemiBold', 'Bold', 'ExtraBold']) {
        final bytes = await File('assets/fonts/Baloo2-$weight.ttf')
            .readAsBytes();
        await (FontLoader(
          'Baloo2',
        )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
      }
      final icons = await File(
        'build/unit_test_assets/fonts/MaterialIcons-Regular.otf',
      ).readAsBytes();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(Future.value(ByteData.sublistView(icons)))).load();
    });
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final language in L10n.supported) {
      L10n.code = language;
      final store = demoStore();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: store,
          child: MaterialApp(
            locale: Locale(language),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            theme: buildTheme(false),
            home: const PlusWidgetSettingsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final context = tester.element(find.byType(PlusWidgetSettingsScreen));
      for (final asset in mascots) {
        await tester.runAsync(() => precacheImage(AssetImage(asset), context));
      }
      await tester.pumpAndSettle();
      for (final kind in kinds) {
        final finder = find.byKey(ValueKey('widget-preview-$kind'));
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        final boundary = tester.renderObject<RenderRepaintBoundary>(finder);
        final data = (await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 2);
          try {
            return (await image.toByteData(format: ui.ImageByteFormat.png))!
                .buffer
                .asUint8List();
          } finally {
            image.dispose();
          }
        }))!;
        final folder = language == 'en'
            ? 'drawable-nodpi'
            : 'drawable-$language-nodpi';
        generated['android/app/src/main/res/$folder/bau_widget_preview_$kind.png'] =
            data;
      }
      expect(tester.takeException(), isNull);
    }
    expect(generated, hasLength(25));
    await tester.runAsync(() async {
      for (final entry in generated.entries) {
        await File(entry.key).writeAsBytes(entry.value, flush: true);
      }
    });
  }, skip: !capture);
}

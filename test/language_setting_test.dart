import 'package:baubook/l10n.dart';
import 'package:baubook/regional_formats.dart';
import 'package:baubook/main.dart' show DogApp;
import 'package:baubook/screens/more_sheet.dart';
import 'package:baubook/screens/wizard_screen.dart';
import 'package:baubook/store.dart';
import 'package:baubook/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() => initializeDateFormatting('it'));
  void resetLocale() {
    L10n.preference = L10n.system;
    L10n.code = 'it';
  }

  setUp(resetLocale);
  tearDown(resetLocale);

  test(
    'predefinita Sistema, cambio, persistenza e ritorno a Sistema',
    () async {
      SharedPreferences.setMockInitialValues({});
      var store = AppStore();
      await store.load();
      expect(store.languagePreference, L10n.system);

      await store.setLanguage('de');
      expect(L10n.code, 'de');
      expect(tr('Lingua'), 'Sprache');

      // Riavvio: la scelta esplicita viene ripristinata.
      L10n.init();
      store = AppStore();
      await store.load();
      expect(store.languagePreference, 'de');
      expect(L10n.code, 'de');

      await store.setLanguage(L10n.system);
      expect(L10n.code, L10n.systemCode());
      store = AppStore();
      await store.load();
      expect(store.languagePreference, L10n.system);
    },
  );

  test('valori salvati non validi tornano a Sistema', () async {
    SharedPreferences.setMockInitialValues({'app_language_v1': 'xx'});
    final store = AppStore();
    await store.load();
    expect(store.languagePreference, L10n.system);
  });

  test('etichette lingua tradotte in tutte le lingue', () {
    for (final lang in L10n.supported) {
      L10n.apply(lang);
      expect(tr('Lingua').isNotEmpty, isTrue);
      if (lang != 'it') {
        expect(tr('Lingua'), isNot('Lingua'));
        if (lang != 'es') expect(tr('Sistema'), isNot('Sistema'));
      }
    }
  });

  for (final scale in [1.0, 1.8]) {
    testWidgets('Impostazioni: scelta lingua nel dialog ($scale)', (t) async {
      SharedPreferences.setMockInitialValues({});
      t.view.physicalSize = const Size(320, 900);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final store = AppStore();
      await t.runAsync(store.load);
      await t.pumpWidget(
        ChangeNotifierProvider.value(
          value: store,
          child: MaterialApp(
            theme: buildTheme(false),
            builder: (c, child) => MediaQuery(
              data: MediaQuery.of(c)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: Builder(
              builder: (c) => TextButton(
                onPressed: () => showMoreSheet(c),
                child: const Text('apri'),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('apri'));
      await t.pumpAndSettle();
      expect(find.text('Sistema'), findsOneWidget);
      await t.tap(find.text('Lingua'));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      for (final n in [
        'Sistema',
        'Italiano',
        'English',
        'Français',
        'Español',
        'Deutsch',
      ]) {
        expect(find.text(n), findsWidgets);
      }
      await t.tap(find.byKey(const ValueKey('language-fr')));
      await t.pump();
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await t.pump(const Duration(seconds: 1));
      expect(store.languagePreference, 'fr');
      expect(L10n.code, 'fr');
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text(l10n.regionalTitle), findsOneWidget);
      final weight = find.byType(DropdownButtonFormField<WeightUnit>);
      await t.ensureVisible(weight);
      await t.tap(weight);
      await t.pumpAndSettle();
      await t.tap(find.text(l10n.regionalPounds).last);
      await t.pumpAndSettle();
      expect(store.regionalFormats.weight, WeightUnit.lb);
      expect(store.languagePreference, 'fr');
      expect(find.byType(AlertDialog), findsOneWidget);
      await t.tap(find.text(l10n.msgChiudi));
      await t.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(t.takeException(), isNull);
    });
  }

  for (final scale in [1.0, 1.8]) {
    testWidgets(
      'Wizard: lingua sotto il ripristino senza perdere lo stato ($scale)',
      (t) async {
        SharedPreferences.setMockInitialValues({});
        t.view.physicalSize = const Size(320, 900);
        t.view.devicePixelRatio = 1;
        t.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(t.view.reset);
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        final store = AppStore();
        await t.runAsync(store.load);
        await t.pumpWidget(
          ChangeNotifierProvider.value(
            value: store,
            child: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: const DogApp(),
            ),
          ),
        );
        await t.pumpAndSettle();
        final wizard = find.byType(WizardScreen);
        final state = t.state(wizard);
        await t.tap(find.text('Inizia'));
        await t.pumpAndSettle();
        await t.tap(find.text('Avanti'));
        await t.pumpAndSettle();
        final owner = find.widgetWithText(TextField, 'Proprietario');
        await t.ensureVisible(owner);
        await t.enterText(owner, 'Ada Test');
        await t.tap(find.byTooltip('Indietro'));
        await t.pumpAndSettle();
        await t.tap(find.byTooltip('Indietro'));
        await t.pumpAndSettle();
        final language = find.byKey(const ValueKey('wizard-language'));
        await t.scrollUntilVisible(
          language,
          250,
          scrollable: find
              .descendant(of: wizard, matching: find.byType(Scrollable))
              .first,
        );
        expect(t.getSize(language).height, greaterThanOrEqualTo(48));
        expect(
          t.getTopLeft(language).dy,
          greaterThan(
            t.getTopLeft(find.text('Ripristina un backup esistente')).dy,
          ),
        );
        await t.tap(language);
        await t.pumpAndSettle();
        await t.tap(find.byKey(const ValueKey('language-en')));
        await t.pumpAndSettle();
        expect(store.languagePreference, 'en');
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.text(l10n.regionalTitle), findsOneWidget);
        await t.tap(find.text(l10n.msgChiudi));
        await t.pumpAndSettle();
        expect(t.state(wizard), same(state));
        expect(find.text('Restore an existing backup'), findsOneWidget);
        await t.tap(find.text(tr('Inizia')));
        await t.pumpAndSettle();
        await t.tap(find.text(tr('Avanti')));
        await t.pumpAndSettle();
        final translatedOwner = find.widgetWithText(
          TextField,
          tr('Proprietario'),
        );
        expect(
          t.widget<TextField>(translatedOwner).controller!.text,
          'Ada Test',
        );
        await t.tap(find.byTooltip(tr('Indietro')));
        await t.pumpAndSettle();
        await t.tap(find.byTooltip(tr('Indietro')));
        await t.pumpAndSettle();
        await t.scrollUntilVisible(
          language,
          250,
          scrollable: find
              .descendant(of: wizard, matching: find.byType(Scrollable))
              .first,
        );
        await t.ensureVisible(language);
        await t.tap(find.byKey(const ValueKey('wizard-language')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const ValueKey('language-system')));
        await t.pumpAndSettle();
        expect(store.languagePreference, L10n.system);
        expect(L10n.code, L10n.systemCode());
        expect(find.byType(AlertDialog), findsOneWidget);
        await t.tap(find.text(l10n.msgChiudi));
        await t.pumpAndSettle();
        expect(t.state(wizard), same(state));
        t.platformDispatcher.localesTestValue = const [Locale('fr')];
        addTearDown(t.platformDispatcher.clearLocalesTestValue);
        await t.pumpAndSettle();
        expect(L10n.code, 'fr');
        expect(t.state(wizard), same(state));
        await t.scrollUntilVisible(
          find.text(tr('Ripristina un backup esistente')),
          200,
          scrollable: find
              .descendant(of: wizard, matching: find.byType(Scrollable))
              .first,
        );
        expect(find.text(tr('Ripristina un backup esistente')), findsOneWidget);
        expect(t.takeException(), isNull);
      },
    );
  }
}

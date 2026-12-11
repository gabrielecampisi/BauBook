import 'package:baubook/l10n.dart';
import 'package:baubook/models.dart';
import 'package:baubook/screens/dog_detail_screen.dart';
import 'package:baubook/store.dart';
import 'package:baubook/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'support/i18n_scan.dart';

void main() {
  setUpAll(() => initializeDateFormatting());
  tearDown(() => L10n.code = 'it');

  const expected = {
    'it': [
      'Prodotto antiparassitario',
      'Tipo di sverminazione (es. Vermifugo)',
      'Farmaco',
      'mg per kg',
      'mg per ml',
    ],
    'en': [
      'Parasite product',
      'Deworming type (e.g. wormer)',
      'Medicine',
      'mg per kg',
      'mg per ml',
    ],
    'fr': [
      'Produit antiparasitaire',
      'Type de vermifuge (ex. comprimé)',
      'Médicament',
      'mg par kg',
      'mg par ml',
    ],
    'es': [
      'Producto antiparasitario',
      'Tipo de desparasitación (ej. comprimido)',
      'Medicamento',
      'mg por kg',
      'mg por ml',
    ],
    'de': [
      'Parasitenschutz-Produkt',
      'Art der Entwurmung (z. B. Wurmkur)',
      'Medikament',
      'mg pro kg',
      'mg pro ml',
    ],
  };

  testWidgets('etichette dei campi vuoti nei moduli sanitari', (tester) async {
    final dog = Dog(
      id: 'd',
      name: 'Fido',
      breed: '',
      microchip: '',
      birthDate: DateTime(2020),
    );
    final store = AppStore()..dogs = [dog];
    for (final lang in expected.keys) {
      L10n.code = lang;
      for (final (index, type) in [
        EntryType.parasite,
        EntryType.deworming,
        EntryType.therapy,
      ].indexed) {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: store,
            child: MaterialApp(
              theme: buildTheme(false),
              home: Scaffold(
                body: EntrySheet(dog: dog, type: type),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final labels = tester
            .widgetList<TextField>(find.byType(TextField))
            .toList();
        expect(
          labels.first.decoration?.labelText,
          expected[lang]![index],
          reason: '$lang $type',
        );
        expect(labels.first.controller?.text, isEmpty);
        if (type == EntryType.therapy) {
          expect(labels[2].decoration?.labelText, expected[lang]![3]);
          expect(labels[3].decoration?.labelText, expected[lang]![4]);
          expect(labels[2].controller?.text, isEmpty);
          expect(labels[3].controller?.text, isEmpty);
        }
      }
    }
  });
  testWidgets('tutti i moduli: testi, label, hint, tooltip e semantica', (
    t,
  ) async {
    final dog = Dog(
      id: 'd',
      name: 'Fido',
      breed: '',
      microchip: '',
      birthDate: DateTime(2020),
    );
    final store = AppStore()..dogs = [dog];
    for (final lang in L10n.supported) {
      L10n.code = lang;
      for (final type in EntryType.values) {
        await t.pumpWidget(const SizedBox());
        await t.pumpWidget(
          ChangeNotifierProvider.value(
            value: store,
            child: MaterialApp(
              locale: Locale(lang),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              theme: buildTheme(false),
              home: Scaffold(
                body: EntrySheet(dog: dog, type: type),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        // Catalog comparison catches Italian labels even when a short word
        // is not included in the heuristic scan.
        expect(catalogLeaks(t, lang), isEmpty, reason: '$lang $type');
        expect(t.takeException(), isNull);
      }
    }
  });

  testWidgets('visite, procedure e promemoria in tutte le lingue', (t) async {
    final dog = Dog(
      id: 'd',
      name: 'Fido',
      breed: '',
      microchip: '',
      birthDate: DateTime(2020),
    );
    final store = AppStore()..dogs = [dog];
    for (final lang in L10n.supported) {
      L10n.code = lang;
      for (final type in [
        EntryType.visit,
        EntryType.surgery,
        EntryType.therapy,
      ]) {
        await t.pumpWidget(const SizedBox());
        await t.pumpWidget(
          ChangeNotifierProvider.value(
            value: store,
            child: MaterialApp(
              theme: buildTheme(false),
              home: Scaffold(
                body: EntrySheet(dog: dog, type: type),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        if (type == EntryType.visit || type == EntryType.surgery) {
          final field = t.widget<TextField>(find.byType(TextField).first);
          final key = type == EntryType.visit
              ? 'Motivo / farmaco'
              : 'Tipologia (es. Sterilizzazione)';
          expect(field.decoration?.labelText, tr(key));
          if (lang != 'it') expect(tr(key), isNot(key));
          if (type == EntryType.surgery) {
            for (final key in ['Sterilizzazione', 'Castrazione']) {
              expect(find.text(tr(key)), findsOneWidget);
              if (lang != 'it') expect(tr(key), isNot(key));
            }
            await t.tap(find.text(tr('Castrazione')));
            await t.pumpAndSettle();
            expect(field.controller?.text, tr('Castrazione'));
          }
        } else {
          final reminder = find.textContaining(tr('Ogni giorno'));
          await t.scrollUntilVisible(
            reminder,
            250,
            scrollable: find.byType(Scrollable).first,
          );
          expect(reminder, findsOneWidget);
          if (lang != 'it') {
            expect(find.textContaining('Ogni giorno'), findsNothing);
          }
        }
        expect(t.takeException(), isNull);
      }
    }
  });
}

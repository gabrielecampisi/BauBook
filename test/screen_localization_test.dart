import 'package:baubook/l10n.dart';
import 'package:baubook/models.dart';
import 'package:baubook/screens/ai_models_screen.dart';
import 'package:baubook/screens/assistant_screen.dart';
import 'package:baubook/screens/dog_detail_screen.dart';
import 'package:baubook/screens/dog_form_screen.dart';
import 'package:baubook/screens/expenses_screen.dart';
import 'package:baubook/screens/nearby_vets_screen.dart';
import 'package:baubook/screens/plus_info_screen.dart';
import 'package:baubook/screens/plus_comparison_screen.dart';
import 'package:baubook/screens/qr_screen.dart';
import 'package:baubook/screens/stickers_screen.dart';
import 'package:baubook/store.dart';
import 'package:baubook/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/i18n_scan.dart';

void main() {
  setUpAll(() => initializeDateFormatting());
  tearDown(() => L10n.code = 'it');

  testWidgets('Pagine e dialoghi: testi italiani residui in tutte le lingue', (
    t,
  ) async {
    t.view.physicalSize = const Size(800, 1400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final dog = Dog(
      id: 'd',
      name: 'Fido Zxq',
      breed: 'Razza Zxq',
      ownerName: 'Ada Zxq',
      microchip: '',
      birthDate: DateTime(2020),
      entries: [
        Entry(
          id: 'e',
          type: EntryType.therapy,
          title: 'Terapia',
          date: DateTime(2026, 12, 1),
          endDate: DateTime(2026, 12, 10),
          cost: 12,
        ),
      ],
    );
    final store = AppStore()..dogs = [dog];
    for (final lang in L10n.supported) {
      L10n.code = lang;
      SharedPreferences.setMockInitialValues({});
      for (final (name, screen) in <(String, Widget)>[
        ('new animal', const DogFormScreen()),
        ('edit animal', DogFormScreen(dog: dog)),
        ('summary', DogDetailScreen(dogId: dog.id)),
        ('expenses', const ExpensesScreen()),
        ('nearby vets', const NearbyVetsScreen()),
        ('QR', QrScreen(dog: dog)),
        ('stickers', const StickersScreen()),
        ('AI models', const AiModelsScreen()),
        ('plus info', const PlusInfoScreen()),
        ('plus comparison', const PlusComparisonScreen()),
        ('assistant', const Scaffold(body: AssistantScreen())),
      ]) {
        await t.pumpWidget(const SizedBox());
        await t.pumpAndSettle();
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
              home: screen,
            ),
          ),
        );
        await t.pumpAndSettle();
        if (name == 'summary') {
          final delete = find.text(l10n.deleteAnimalRecord);
          await t.scrollUntilVisible(
            delete,
            360,
            scrollable: find.byType(Scrollable).first,
          );
          await t.tap(delete);
          await t.pumpAndSettle();
          expect(
            find.text(l10n.deleteAnimalConfirmation(dog.name)),
            findsOneWidget,
          );
          if (lang != 'it') {
            expect(find.textContaining('e tutti i suoi dati'), findsNothing);
          }
          await t.tap(find.text(l10n.msgAnnulla));
          await t.pumpAndSettle();
          expect(store.dogs, contains(dog));
        }
        if (name == 'assistant') {
          expect(find.text(l10n.msgDisclaimerAssistenteAI), findsOneWidget);
          expect(catalogLeaks(t, lang), isEmpty, reason: '$lang disclaimer');
          await t.tap(find.text(l10n.msgHoCapito));
          await t.pumpAndSettle();
        }
        expect(catalogLeaks(t, lang), isEmpty, reason: '$lang $name');
        expect(t.takeException(), isNull);
      }
    }
  });
}

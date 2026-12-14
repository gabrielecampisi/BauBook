import 'package:baubook/gemini_service.dart';
import 'package:baubook/models.dart';
import 'package:baubook/screens/dog_detail_screen.dart';
import 'package:baubook/screens/expenses_screen.dart';
import 'package:baubook/screens/qr_screen.dart';
import 'package:baubook/store.dart';
import 'package:baubook/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Dog dogWith({String vetPhone = '', String vetMobile = ''}) => Dog(
  id: 'test-dog',
  name: 'Fuffi',
  breed: 'Labrador',
  microchip: '123456789012345',
  birthDate: DateTime(2020),
  ownerName: 'Luigi Esempio',
  ownerPhone: '06 12345678',
  vetName: 'Mario Rossi',
  vetPhone: vetPhone,
  vetMobile: vetMobile,
);

void main() {
  setUpAll(() => initializeDateFormatting('it'));

  test('il QR di emergenza non contiene i dati del veterinario', () {
    final text = emergencyText(
      dogWith(vetPhone: '06 5554433', vetMobile: '347 0001122'),
    );
    expect(text, contains('Nome / Name: Fuffi'));
    expect(text, contains('Proprietario / Owner: Luigi Esempio'));
    expect(text, contains('Telefono / Phone: 06 12345678'));
    expect(text, isNot(contains('Veterinario')));
    expect(text, isNot(contains('5554433')));
    expect(text, isNot(contains('0001122')));
  });

  test('riconosce la domanda sulle capacità in tutte le lingue', () {
    for (final q in [
      'Cosa posso fare?',
      'Che cosa puoi fare?',
      'What can I do?',
      'Que puis-je faire ?',
      '¿Qué puedes hacer?',
      'Was kann ich tun?',
    ]) {
      expect(GeminiService.asksCapabilities(q), isTrue, reason: q);
    }
    expect(GeminiService.supportedCapabilities, contains('Cosa posso fare?'));
  });

  testWidgets(
    'scheda animale: mobile uguale al fisso mostrato una sola volta',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      final dog = dogWith(vetPhone: '333 1234567', vetMobile: '333 1234567');
      final store = AppStore()..dogs = [dog];
      await t.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(
        ChangeNotifierProvider.value(
          value: store,
          child: MaterialApp(
            theme: buildTheme(false),
            home: DogDetailScreen(dogId: dog.id),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byTooltip('Chiama fisso'), findsNothing);
      expect(find.byTooltip('Chiama cellulare'), findsOneWidget);
      expect(find.byTooltip('WhatsApp'), findsOneWidget);
    },
  );

  testWidgets('PDF riconoscibile e accessibile a diverse larghezze', (t) async {
    final dog = dogWith();
    final store = AppStore()..dogs = [dog];
    addTearDown(() => t.binding.setSurfaceSize(null));
    for (final width in [320.0, 390.0, 800.0, 1400.0]) {
      await t.pumpWidget(const SizedBox());
      await t.binding.setSurfaceSize(Size(width, 844));
      await t.pumpWidget(
        ChangeNotifierProvider.value(
          value: store,
          child: MaterialApp(
            theme: buildTheme(false),
            home: DogDetailScreen(dogId: dog.id),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byTooltip('Esporta libretto PDF'), findsOneWidget);
      expect(find.text('PDF'), findsNWidgets(2));
      final export = find.widgetWithText(TextButton, 'PDF');
      expect(export, findsOneWidget);
      expect(t.widget<TextButton>(export).onPressed, isNotNull);
      expect(t.getSize(export).width, lessThan(120));
      final header = t.getRect(find.byTooltip('Esporta libretto PDF'));
      expect(header.right, lessThanOrEqualTo(width));
      expect(header.top, greaterThanOrEqualTo(0));
      expect(t.takeException(), isNull);
    }
  });

  testWidgets('spese Free: totale individuale senza dettaglio avanzato', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final first = dogWith()
      ..entries.addAll([
        Entry(
          id: 'a1',
          type: EntryType.vaccine,
          date: DateTime(2026, 1, 10),
          cost: 10,
        ),
        Entry(
          id: 'a2',
          type: EntryType.visit,
          date: DateTime(2026, 2, 10),
          cost: 5,
        ),
      ]);
    final second = dogWith()
      ..entries.add(
        Entry(
          id: 'b1',
          type: EntryType.vaccine,
          date: DateTime(2026, 3, 10),
          cost: 7,
        ),
      );
    final store = AppStore()..dogs = [first, second];
    await t.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      ChangeNotifierProvider.value(
        value: store,
        child: MaterialApp(
          theme: buildTheme(false),
          home: ExpensesScreen(dog: first),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Spese per tipologia'), findsNothing);
    expect(find.text('€ 15,00'), findsWidgets);
    expect(find.text('€ 22,00'), findsNothing);
    expect(find.text('€ 17,00'), findsNothing);
    expect(find.text('€ 5,00'), findsNothing);
  });
}

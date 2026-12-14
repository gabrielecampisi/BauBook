import 'package:baubook/home_layout.dart';
import 'package:baubook/l10n.dart';
import 'package:baubook/models.dart';
import 'package:baubook/premium_purchases.dart';
import 'package:baubook/screens/dog_list_screen.dart';
import 'package:baubook/screens/expenses_screen.dart';
import 'package:baubook/screens/home_boxes.dart';
import 'package:baubook/store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

void main() {
  setUpAll(() => initializeDateFormatting());

  for (final plus in [false, true]) {
    testWidgets('Home expense access (Plus: $plus)', (t) async {
      final purchases = PremiumPurchases.instance;
      final previousOwned = purchases.owned;
      purchases.owned = plus;
      addTearDown(() => purchases.owned = previousOwned);
      final now = DateTime.now();
      Dog pet(String id, String name, double cost) => Dog(
        id: id,
        name: name,
        breed: '',
        microchip: '',
        birthDate: DateTime(2020),
        entries: [Entry(id: id, type: EntryType.visit, date: now, cost: cost)],
      );
      final store = AppStore()
        ..wizardCompleted = true
        ..lastBackup = now
        ..dogs = [pet('a', 'Luna', 10), pet('b', 'Milo', 20)]
        ..homeLayout = const HomeLayout(
          order: [HomeSection.animals, HomeSection.quick, HomeSection.expenses],
        );
      await t.binding.setSurfaceSize(const Size(430, 844));
      addTearDown(() => t.binding.setSurfaceSize(null));

      Widget app(Widget home) => ChangeNotifierProvider.value(
        value: store,
        child: MaterialApp(home: home),
      );

      // Verify the box with actual expense records, independently of scrolling.
      await t.pumpWidget(
        app(
          Scaffold(
            body: HomeBoxes(store: store, wide: false, onExpenses: () {}),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(
        find.text(l10n.msgSpeseRecenti),
        plus ? findsOneWidget : findsNothing,
      );

      await t.pumpWidget(app(const DogListScreen()));
      await t.pumpAndSettle();
      final expenses = find.text(l10n.msgSpese);
      await t.scrollUntilVisible(expenses, 260, maxScrolls: 40);
      await t.tap(expenses);
      await t.pumpAndSettle();
      expect(find.text(l10n.msgTotale), plus ? findsOneWidget : findsNothing);
      if (plus) {
        await t.tap(find.text(l10n.msgTotale));
        await t.pumpAndSettle();
        expect(
          t.widget<ExpensesScreen>(find.byType(ExpensesScreen)).dog,
          isNull,
        );
      } else {
        await t.tap(find.widgetWithText(ListTile, 'Luna'));
        await t.pumpAndSettle();
        expect(
          t.widget<ExpensesScreen>(find.byType(ExpensesScreen)).dog?.id,
          'a',
        );
        expect(find.text(l10n.msgSpesePerTipologia), findsNothing);
      }
      expect(t.takeException(), isNull);
    });
  }
}

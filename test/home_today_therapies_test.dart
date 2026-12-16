import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:baubook/bau_design.dart';
import 'package:baubook/l10n.dart';
import 'package:baubook/models.dart';
import 'package:baubook/premium_purchases.dart';
import 'package:baubook/screens/dog_list_screen.dart';
import 'package:baubook/screens/widget_overview_screen.dart';
import 'package:baubook/store.dart';

void main() {
  setUpAll(() => initializeDateFormatting());

  for (final plus in [false, true]) {
    testWidgets('Home opens today’s therapies (Plus: $plus)', (t) async {
      final purchases = PremiumPurchases.instance;
      final previouslyOwned = purchases.owned;
      purchases.owned = plus;
      addTearDown(() => purchases.owned = previouslyOwned);
      final now = DateTime.now();
      Dog pet(String id, String name) => Dog(
        id: id,
        name: name,
        breed: '',
        microchip: '',
        birthDate: DateTime(2020),
        entries: [
          Entry(
            id: '$id-today',
            type: EntryType.therapy,
            date: now,
            title: 'Farmaco $id',
          ),
          Entry(
            id: '$id-tomorrow',
            type: EntryType.therapy,
            date: DateTime(now.year, now.month, now.day + 1),
            title: 'Terapia futura $id',
          ),
        ],
      );
      final store = AppStore()
        ..wizardCompleted = true
        ..lastBackup = now
        ..dogs = [pet('1', 'Maggie'), pet('2', 'Epifanio')];
      await t.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(
        ChangeNotifierProvider.value(
          value: store,
          child: const MaterialApp(home: DogListScreen()),
        ),
      );
      await t.pumpAndSettle();
      final action = find.text(l10n.widgetTherapy);
      await t.scrollUntilVisible(action, 280, maxScrolls: 40);
      await t.ensureVisible(action);
      await t.pumpAndSettle();
      await t.tap(action);
      await t.pumpAndSettle();
      expect(find.byType(WidgetOverviewScreen), findsOneWidget);
      final muffin = find.byWidgetPredicate(
        (w) =>
            w is Image &&
            w.image is AssetImage &&
            (w.image as AssetImage).assetName == 'assets/muffin_terapie.webp',
      );
      final summary = find.byKey(const ValueKey('today-therapies-summary'));
      expect(muffin, findsOneWidget);
      expect(t.widget<BauPanel>(summary).color, const Color(0xffdff2fd));
      expect(t.getRect(muffin).bottom, greaterThan(t.getRect(summary).top));
      expect(find.text('Maggie · Farmaco 1'), findsOneWidget);
      expect(find.text('Epifanio · Farmaco 2'), findsOneWidget);
      expect(find.textContaining('Terapia futura'), findsNothing);
      expect(find.byType(Checkbox), findsNWidgets(2));
      expect(find.text(l10n.plusAccessRequired), findsNothing);
      expect(t.takeException(), isNull);
    });
  }
}

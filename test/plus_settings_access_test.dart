import 'package:baubook/l10n.dart';
import 'package:baubook/premium_purchases.dart';
import 'package:baubook/screens/more_sheet.dart';
import 'package:baubook/screens/premium_screen.dart';
import 'package:baubook/store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('an owned Plus purchase keeps the settings entry accessible', (
    t,
  ) async {
    final purchases = PremiumPurchases.instance;
    final originalOwned = purchases.owned;
    purchases.owned = true;
    addTearDown(() => purchases.owned = originalOwned);
    await t.binding.setSurfaceSize(const Size(430, 844));
    addTearDown(() => t.binding.setSurfaceSize(null));

    await t.pumpWidget(
      ChangeNotifierProvider.value(
        value: AppStore(),
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showMoreSheet(context),
                child: const Text('OPEN'),
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('OPEN'));
    await t.pumpAndSettle();

    final tile = find.byKey(const ValueKey('settings-plus'));
    await t.scrollUntilVisible(tile, 250);
    expect(tile, findsOneWidget);
    expect(find.text(l10n.premiumOwned), findsOneWidget);
    await t.tap(tile);
    await t.pumpAndSettle();

    expect(find.byType(PremiumScreen), findsOneWidget);
    final expenses = find.text(l10n.plusExpenseTitle);
    await t.scrollUntilVisible(expenses, 250);
    expect(expenses, findsOneWidget);
    expect(find.text(l10n.premiumBuy), findsNothing);
    expect(find.text(l10n.plusAccessRequired), findsNothing);
    expect(t.takeException(), isNull);
  });
}

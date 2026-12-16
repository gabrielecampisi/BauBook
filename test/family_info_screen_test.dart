import 'package:baubook/l10n.dart';
import 'package:baubook/premium_purchases.dart';
import 'package:baubook/screens/family_info_screen.dart';
import 'package:baubook/screens/more_sheet.dart';
import 'package:baubook/store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets(
    'Family preview is localized and readable in all five languages',
    (t) async {
      final original = L10n.code;
      addTearDown(() {
        L10n.code = original;
        t.binding.setSurfaceSize(null);
      });
      await t.binding.setSurfaceSize(const Size(320, 720));
      for (final language in L10n.supported) {
        L10n.code = language;
        await t.pumpWidget(
          MaterialApp(
            key: ValueKey(language),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(1.3)),
              child: child!,
            ),
            home: const FamilyInfoScreen(),
          ),
        );
        await t.pumpAndSettle();
        expect(find.text('BauBook Family'), findsOneWidget);
        expect(find.text(l10n.familyPreviewNotice), findsOneWidget);
        expect(find.text(l10n.familyPrice), findsOneWidget);
        final hero = find.byWidgetPredicate(
          (w) =>
              w is Image &&
              w.image is AssetImage &&
              (w.image as AssetImage).assetName == 'assets/muffin_family.webp',
        );
        expect(hero, findsOneWidget);
        await t.scrollUntilVisible(
          find.byKey(const ValueKey('family-comparison')),
          250,
        );
        expect(find.text(l10n.familyCompareTitle), findsOneWidget);
        expect(t.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'Family settings entry is opt-in and does not change Plus access',
    (t) async {
      final store = AppStore();
      addTearDown(store.dispose);
      final access = PremiumPurchases.instance.plusAccess;
      await t.binding.setSurfaceSize(const Size(430, 844));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(
        ChangeNotifierProvider.value(
          value: store,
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
      final plus = find.byKey(const ValueKey('settings-plus'));
      await t.scrollUntilVisible(plus, 250);
      expect(plus, findsOneWidget);
      final family = find.byKey(const ValueKey('settings-family'));
      if (familyPreviewEnabled) {
        await t.scrollUntilVisible(family, 250);
        await t.tap(family);
        await t.pumpAndSettle();
        expect(find.byType(FamilyInfoScreen), findsOneWidget);
        expect(find.text(l10n.familyPreviewNotice), findsOneWidget);
      } else {
        expect(family, findsNothing);
      }
      expect(PremiumPurchases.instance.plusAccess, access);
      expect(t.takeException(), isNull);
    },
  );
}

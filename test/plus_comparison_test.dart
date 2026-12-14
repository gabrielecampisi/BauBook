import 'package:baubook/l10n.dart';
import 'package:baubook/screens/plus_comparison_screen.dart';
import 'package:baubook/screens/plus_info_screen.dart';
import 'package:baubook/screens/premium_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('comparison is accessible from both pre-purchase pages', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(430, 1000));
    addTearDown(() => t.binding.setSurfaceSize(null));
    for (final (page, key) in [
      (const PlusInfoScreen(), 'plus-info-compare'),
      (const PremiumScreen(), 'premium-compare'),
    ]) {
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(MaterialApp(home: page));
      await t.pumpAndSettle();
      final button = find.byKey(ValueKey(key));
      await t.ensureVisible(button);
      await t.tap(button);
      await t.pumpAndSettle();
      expect(find.byType(PlusComparisonScreen), findsOneWidget);
      expect(find.text('Free'), findsOneWidget);
      expect(find.text('Plus'), findsOneWidget);
      await t.tap(find.byTooltip(l10n.msgIndietro));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets(
    'comparison correctly distinguishes individual and total expenses',
    (t) async {
      await t.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(const MaterialApp(home: PlusComparisonScreen()));
      await t.pumpAndSettle();
      for (final (label, free) in [
        (l10n.plusCompareIndividualExpenses, true),
        (l10n.msgSpeseRecenti, false),
        (l10n.plusCompareAllExpenses, false),
        (l10n.plusCompareAndroidWidgets, false),
      ]) {
        final feature = find.text(label);
        await t.scrollUntilVisible(feature, 200);
        final row = find
            .ancestor(of: feature, matching: find.byType(Row))
            .first;
        expect(
          find.descendant(
            of: row,
            matching: find.byIcon(Icons.check_circle_outline),
          ),
          findsNWidgets(free ? 2 : 1),
        );
        expect(
          find.descendant(
            of: row,
            matching: find.byIcon(Icons.remove_circle_outline),
          ),
          free ? findsNothing : findsOneWidget,
        );
      }
      expect(t.takeException(), isNull);
    },
  );
}

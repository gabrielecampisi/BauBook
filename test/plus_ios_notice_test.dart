import 'package:baubook/l10n.dart';
import 'package:baubook/screens/plus_info_screen.dart';
import 'package:baubook/screens/premium_screen.dart';
import 'package:baubook/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  tearDown(() => L10n.code = 'it');

  testWidgets('su iOS avvisa che Plus è disponibile solo su Android', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(430, 1200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    L10n.code = 'it';

    Widget app(Widget home) => MaterialApp(
      theme: buildTheme(false),
      locale: const Locale('it'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      home: home,
    );

    await t.pumpWidget(app(const PlusInfoScreen()));
    await t.pumpAndSettle();
    expect(find.text(l10n.plusAvailableAndroidOnly), findsOneWidget);
    expect(
      find.byKey(const ValueKey('plus-info-android-only')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('plus-info-buy')), findsNothing);
    expect(find.byKey(const ValueKey('plus-info-buy-bottom')), findsNothing);

    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(app(const PremiumScreen()));
    await t.pumpAndSettle();
    expect(find.text(l10n.plusAvailableAndroidOnly), findsOneWidget);
    expect(find.text(l10n.premiumBuy), findsNothing);
    expect(find.text(l10n.premiumRestore), findsNothing);
    expect(t.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}

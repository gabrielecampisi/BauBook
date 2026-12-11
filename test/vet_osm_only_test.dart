import 'dart:io';

import 'package:baubook/bau_design.dart';
import 'package:baubook/screens/nearby_vets_screen.dart';
import 'package:baubook/store.dart';
import 'package:baubook/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() => initializeDateFormatting('it'));

  test('vet page code does not reference Google SDK or Places', () {
    final src = File('lib/screens/nearby_vets_screen.dart').readAsStringSync();
    expect(src.contains('vet_google_map'), isFalse);
    expect(src.contains('vet_places_panel'), isFalse);
    expect(src.contains('google_maps_flutter'), isFalse);
    expect(src.contains('GoogleVetMap'), isFalse);
    expect(
      Directory('lib').listSync().any((f) => f.path.contains('vet_google')),
      isFalse,
    );
  });

  Widget host(NearbyVetsScreen s) => ChangeNotifierProvider.value(
    value: AppStore(),
    child: MaterialApp(theme: buildTheme(false), home: s),
  );

  testWidgets(
    'Maps nascosto all\'avvio, visibile e disabilitato dopo ricerca fallita',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      t.view.physicalSize = const Size(400, 1200);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        host(
          NearbyVetsScreen(
            locator: (q, current) async =>
                throw StateError('Locality not found'),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Apri ricerca in Maps'), findsNothing);
      await t.tap(find.text('Cerca'));
      await t.pumpAndSettle();
      expect(find.text('Apri ricerca in Maps'), findsOneWidget);
      expect(
        find.text("Disponibile quando la ricerca individua un'area."),
        findsOneWidget,
      );
      expect(
        find.byWidgetPredicate((w) => '${w.runtimeType}' == '_VetMap'),
        findsNothing,
      );
      final btn = t.widget<BauSecondaryButton>(
        find.widgetWithText(BauSecondaryButton, 'Apri ricerca in Maps'),
      );
      expect(btn.onTap, isNull);
      expect(t.takeException(), isNull);
    },
  );

  for (final w in [300.0, 360.0, 800.0]) {
    for (final s in [1.0, 1.8]) {
      testWidgets('Ricerca veterinari OSM-only ($w x$s)', (t) async {
        SharedPreferences.setMockInitialValues({});
        t.view.physicalSize = Size(w, 900);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        await t.pumpWidget(
          ChangeNotifierProvider.value(
            value: AppStore(),
            child: MaterialApp(
              theme: buildTheme(false),
              builder: (c, child) => MediaQuery(
                data: MediaQuery.of(c)
                    .copyWith(textScaler: TextScaler.linear(s)),
                child: child!,
              ),
              home: const NearbyVetsScreen(),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
        expect(find.text('Apri ricerca in Maps'), findsNothing);
        expect(find.textContaining('Google'), findsNothing);
        expect(find.byTooltip('Cerca veterinari in Maps'), findsNothing);
      });
    }
  }
}

import 'dart:io';

import 'package:baubook/models.dart';
import 'package:baubook/screens/dog_detail_screen.dart';
import 'package:baubook/store.dart';
import 'package:baubook/theme.dart';
import 'package:baubook/whatsapp_icon.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() => initializeDateFormatting('it'));
  test('glifo WhatsApp: path SVG interpretato nei limiti 24x24', () {
    final b = parseSvgPath(
      File('lib/whatsapp_icon.dart')
          .readAsStringSync()
          .split("_whatsappPath =\n    '")[1]
          .split("'")[0],
    ).getBounds();
    expect(b.left, closeTo(0, 1));
    expect(b.top, closeTo(0, 1));
    expect(b.right, closeTo(24, 1));
    expect(b.bottom, closeTo(24, 1));
  });
  for (final w in [300.0, 360.0, 800.0]) {
    for (final s in [1.0, 1.8]) {
      testWidgets('scheda: PDF sotto la foto, icone contatto ($w x$s)', (
        t,
      ) async {
        SharedPreferences.setMockInitialValues({});
        final dog = Dog(
          id: 'd1',
          name: 'Fuffi',
          breed: 'Meticcio',
          microchip: '',
          birthDate: DateTime(2020),
          vetName: 'Mario Rossi',
          vetPhone: '06 87654321',
          vetMobile: '333 1234567',
        );
        final store = AppStore()..dogs = [dog];
        t.view.physicalSize = Size(w, 900);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        await t.pumpWidget(
          ChangeNotifierProvider.value(
            value: store,
            child: MaterialApp(
              theme: buildTheme(false),
              builder: (c, child) => MediaQuery(
                data: MediaQuery.of(c)
                    .copyWith(textScaler: TextScaler.linear(s)),
                child: child!,
              ),
              home: DogDetailScreen(dogId: dog.id),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        expect(find.byTooltip('Chiama fisso'), findsOneWidget);
        expect(find.byTooltip('Chiama cellulare'), findsOneWidget);
        expect(find.byTooltip('WhatsApp'), findsOneWidget);
        expect(find.byType(WhatsAppIcon), findsOneWidget);
        expect(find.byIcon(Icons.chat_outlined), findsNothing);
        expect(find.text('Chiama'), findsNothing);
        final agent = t.getRect(
          find.byWidgetPredicate((w) => '${w.runtimeType}' == '_AgentBubble'),
        );
        expect(agent.width, inInclusiveRange(48, 70));
        expect(t.getSize(find.byType(NavigationBar)).height, 68);
        expect(
          agent.bottom,
          lessThanOrEqualTo(t.getRect(find.byType(NavigationBar)).bottom),
        );
        final pdf = find.widgetWithText(TextButton, 'PDF');
        expect(pdf, findsOneWidget);
        final photo = find.byType(Stack).evaluate().isNotEmpty;
        expect(photo, isTrue);
        final r = t.getRect(pdf);
        expect(r.width, lessThanOrEqualTo(112.5));
      });
    }
  }
}

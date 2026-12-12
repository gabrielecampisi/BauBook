import 'package:baubook/bau_design.dart';
import 'package:baubook/l10n.dart';
import 'package:baubook/models.dart';
import 'package:baubook/screens/dog_detail_screen.dart';
import 'package:baubook/screens/dog_form_screen.dart';
import 'package:baubook/store.dart';
import 'package:baubook/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

void main() {
  setUpAll(() => initializeDateFormatting('it'));
  testWidgets('switch animal in therapy keeps the current and parent screen', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(430, 844));
    addTearDown(() => t.binding.setSurfaceSize(null));
    Dog dog(String name) => Dog(
      id: name,
      name: name,
      breed: '',
      microchip: '',
      birthDate: DateTime(2020),
      entries: [
        Entry(
          id: 'therapy-$name',
          type: EntryType.therapy,
          date: DateTime.now(),
          title: 'Medicina $name',
        ),
      ],
    );
    final harry = dog('Harry'), camilla = dog('Camilla');
    final store = AppStore()..dogs = [harry, camilla];
    await t.pumpWidget(
      ChangeNotifierProvider.value(
        value: store,
        child: MaterialApp(
          theme: buildTheme(false),
          home: DogDetailScreen(dogId: harry.id),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Salute').last);
    await t.pumpAndSettle();
    final therapy = find.text('${EntryType.therapy.label} (1)');
    await t.ensureVisible(therapy);
    await t.tap(therapy);
    await t.pumpAndSettle();
    expect(t.widget<EntryList>(find.byType(EntryList)).dog.id, harry.id);
    await t.tap(find.text('Harry').first);
    await t.pumpAndSettle();
    await t.tap(find.text('Camilla').last);
    await t.pumpAndSettle();
    final entry = t.widget<EntryList>(find.byType(EntryList));
    expect(entry.dog.id, camilla.id);
    expect(entry.type, EntryType.therapy);
    expect(find.text('Medicina Harry'), findsNothing);
    Navigator.of(t.element(find.byType(EntryList))).pop();
    await t.pumpAndSettle();
    expect(find.text('Camilla'), findsWidgets);
    expect(
      t.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      1,
    );
  });

  testWidgets(
    'readable title, PDF on the right and record actions in one row',
    (t) async {
      final harry = Dog(
        id: 'h',
        name: 'Harry',
        breed: '',
        microchip: '',
        birthDate: DateTime(2020),
      );
      final camilla = Dog(
        id: 'c',
        name: 'Camilla',
        breed: '',
        microchip: '',
        birthDate: DateTime(2020),
      );
      final store = AppStore()..dogs = [harry, camilla];
      addTearDown(() => t.binding.setSurfaceSize(null));
      for (final width in [320.0, 390.0, 800.0, 1400.0]) {
        await t.pumpWidget(const SizedBox());
        await t.binding.setSurfaceSize(Size(width, 844));
        await t.pumpWidget(
          ChangeNotifierProvider.value(
            value: store,
            child: MaterialApp(
              theme: buildTheme(false),
              home: DogDetailScreen(dogId: harry.id),
            ),
          ),
        );
        await t.pumpAndSettle();
        final title = find.descendant(
          of: find.byType(AppBar),
          matching: find.byType(BauTitle),
        );
        final name = find.descendant(of: title, matching: find.text('Harry'));
        expect(t.widget<Text>(name).style?.fontSize, 22);
        expect(
          find.descendant(of: title, matching: find.byType(FittedBox)),
          findsNothing,
        );
        expect(find.byTooltip(l10n.msgAltreAzioni), findsNothing);
        final pdf = t.getRect(find.byTooltip(l10n.msgEsportaLibrettoPDF));
        expect(pdf.right, greaterThanOrEqualTo(width - 12));
        expect(t.getRect(name).right, lessThan(pdf.left));
        final edit = find.widgetWithText(OutlinedButton, l10n.editAnimalRecord);
        final delete = find.widgetWithText(
          OutlinedButton,
          l10n.deleteAnimalRecord,
        );
        await t.scrollUntilVisible(
          delete,
          320,
          scrollable: find.byType(Scrollable).first,
        );
        expect(t.getRect(edit).top, t.getRect(delete).top);
        expect(t.getRect(edit).right, lessThan(t.getRect(delete).left));
        await t.tap(delete);
        await t.pumpAndSettle();
        expect(
          find.text(l10n.deleteAnimalConfirmation(harry.name)),
          findsOneWidget,
        );
        await t.tap(find.text(l10n.msgAnnulla));
        await t.pumpAndSettle();
        expect(store.dogs, [harry, camilla]);
        await t.tap(edit);
        await t.pumpAndSettle();
        expect(find.byType(DogFormScreen), findsOneWidget);
        expect(t.takeException(), isNull);
      }
    },
  );
}

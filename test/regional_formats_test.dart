import 'dart:convert';
import 'dart:io';

import 'package:baubook/l10n.dart';
import 'package:baubook/models.dart';
import 'package:baubook/pdf_export.dart';
import 'package:baubook/regional_formats.dart';
import 'package:baubook/screens/dog_detail_screen.dart';
import 'package:baubook/screens/language_selector.dart';
import 'package:baubook/store.dart';
import 'package:baubook/theme.dart';
import 'package:baubook/utils.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const imperial = RegionalFormats(
  weight: WeightUnit.lb,
  distance: DistanceUnit.mi,
  volume: VolumeUnit.usFlOz,
  currency: 'USD',
);

class _RecordingStore extends AppStore {
  Entry? saved;
  @override
  Future<void> saveEntry(Dog dog, Entry entry) async {
    saved = entry;
  }
}

Dog _dog() => Dog(
  id: 'dog',
  name: 'Luna',
  breed: '',
  microchip: '',
  birthDate: DateTime(2020),
);
Entry _weight(double kg) => Entry(
  id: 'w',
  type: EntryType.weight,
  date: DateTime(2026, 12, 1),
  value: kg,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => initializeDateFormatting());
  setUp(() {
    L10n.code = 'it';
    RegionalFormats.current = const RegionalFormats();
  });
  tearDown(() {
    L10n.code = 'it';
    RegionalFormats.current = const RegionalFormats();
  });

  test('cambio unità e valuta: cambia solo la label', () {
    const metric = RegionalFormats();
    expect(metric.weightText(10), '10 kg');
    expect(imperial.weightText(10), '10 lb');
    expect(metric.distanceText(16.09344), '16,1 km');
    expect(imperial.distanceText(16.09344), '16,1 mi');
    L10n.code = 'en';
    expect(imperial.weightText(10), '10 lb');
    expect(formatMoney(12.5, 'USD'), 'USD 12.50');
    expect(formatMoney(12.5, 'JPY'), 'JPY 12.50');
  });

  test('valuta globale anche per spese precedenti, importi invariati', () {
    final old = Entry.fromJson({
      'id': 'old',
      'type': 'visit',
      'date': '2026-12-01',
      'cost': 10,
    });
    final fresh = Entry(
      id: 'new',
      type: EntryType.visit,
      date: DateTime(2026),
      cost: 20,
      costCurrency: 'USD',
    );
    expect(fmtCost(old), '€ 10,00');
    expect(formatTotals(expenseTotals([old, fresh])), '€ 30,00');
    RegionalFormats.current = imperial;
    expect(fmtCost(old), 'USD 10,00');
    expect(expenseTotals([old, fresh]), {'USD': 30.0});
    expect(formatTotals(expenseTotals([old, fresh])), 'USD 30,00');
    expect(old.cost, 10);
    expect(fresh.cost, 20);
    // Any legacy currency metadata is preserved for backup compatibility.
    expect(old.costCurrency, 'EUR');
    expect(Entry.fromJson(fresh.toJson()).costCurrency, 'USD');
  });

  test('preferenze persistenti e incluse nel backup', () async {
    SharedPreferences.setMockInitialValues({'auto_backup_enabled': false});
    final store = AppStore();
    await store.load();
    expect(store.regionalFormats.toJson(), const RegionalFormats().toJson());
    await store.setRegionalFormats(imperial);
    final reopened = AppStore();
    await reopened.load();
    expect(reopened.regionalFormats.toJson(), imperial.toJson());
    final backup =
        jsonDecode(utf8.decode(await reopened.createBackupBytes())) as Map;
    expect(backup['preferences']['regionalFormats'], imperial.toJson());
    expect(
      RegionalFormats.fromJson({'weight': 'bad', 'currency': 'bad'}).toJson(),
      const RegionalFormats().toJson(),
    );
  });

  testWidgets('selettore dei formati: responsivo e persistenza', (t) async {
    SharedPreferences.setMockInitialValues({'auto_backup_enabled': false});
    final store = AppStore();
    await t.runAsync(store.load);
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ChangeNotifierProvider.value(
        value: store,
        child: MaterialApp(
          theme: buildTheme(false),
          home: Scaffold(
            body: Builder(
              builder: (c) => TextButton(
                onPressed: () => chooseLanguage(c),
                child: const Text('OPEN'),
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('OPEN'));
    await t.pumpAndSettle();
    final weight = find.byType(DropdownButtonFormField<WeightUnit>);
    await t.ensureVisible(weight);
    await t.tap(weight);
    await t.pumpAndSettle();
    await t.tap(find.text(l10n.regionalPounds).last);
    await t.pumpAndSettle();
    expect(store.regionalFormats.weight, WeightUnit.lb);
    expect(t.takeException(), isNull);
  });

  testWidgets('peso in lb: salvataggio numerico invariato', (t) async {
    RegionalFormats.current = imperial;
    final dog = _dog();
    final store = _RecordingStore()..dogs = [dog];
    final old = _weight(10.123456789);
    Future<void> open(Entry? entry) async {
      await t.pumpWidget(
        ChangeNotifierProvider<AppStore>.value(
          value: store,
          child: MaterialApp(
            theme: buildTheme(false),
            home: Scaffold(
              body: Builder(
                builder: (c) => TextButton(
                  onPressed: () =>
                      showEntrySheet(c, dog, EntryType.weight, entry: entry),
                  child: const Text('OPEN'),
                ),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('OPEN'));
      await t.pumpAndSettle();
    }

    Future<void> save() async {
      final button = find.widgetWithText(FilledButton, l10n.msgSalva);
      await t.ensureVisible(button);
      await t.tap(button);
      await t.pumpAndSettle();
    }

    await open(old);
    final field = find.widgetWithText(TextField, 'Peso (lb)');
    expect(
      t.widget<TextField>(field).controller!.text,
      imperial.number(old.value!, decimals: 8),
    );
    await save();
    expect(store.saved!.value, 10.123456789);
    await open(null);
    await t.enterText(field, '22');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await save();
    expect(store.saved!.value, 22);
  });

  testWidgets('terapia in lb e once fluide, costo in USD', (t) async {
    RegionalFormats.current = imperial;
    final dog = _dog()..entries.add(_weight(20));
    final store = _RecordingStore()..dogs = [dog];
    await t.pumpWidget(
      ChangeNotifierProvider<AppStore>.value(
        value: store,
        child: MaterialApp(
          theme: buildTheme(false),
          home: Scaffold(
            body: Builder(
              builder: (c) => TextButton(
                onPressed: () => showEntrySheet(c, dog, EntryType.therapy),
                child: const Text('OPEN'),
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('OPEN'));
    await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextField, l10n.msgFarmaco), 'Test');
    await t.enterText(
      find.widgetWithText(TextField, imperial.dosageRateLabel),
      '2',
    );
    await t.enterText(
      find.widgetWithText(TextField, imperial.concentrationLabel),
      '20',
    );
    await t.pumpAndSettle();
    expect(find.textContaining('40 mg (2 US fl oz)'), findsWidgets);
    final cost = find.widgetWithText(TextField, l10n.regionalCostLabel('USD'));
    await t.ensureVisible(cost);
    await t.enterText(cost, '12,50');
    await t.testTextInput.receiveAction(TextInputAction.done);
    final save = find.widgetWithText(FilledButton, l10n.msgSalva);
    await t.ensureVisible(save);
    await t.tap(save);
    await t.pumpAndSettle();
    expect(store.saved!.cost, 12.5);
    expect(fmtCost(store.saved!), 'USD 12,50');
    expect(store.saved!.dosage, contains('40 mg (2 US fl oz)'));
    expect(store.saved!.dosage, contains('mg/lb'));
  });

  test('PDF in libbre senza modificare il peso memorizzato', () async {
    RegionalFormats.current = imperial;
    final dog = _dog()..entries.add(_weight(10));
    final bytes = await buildDogPdf(dog);
    expect(dog.entries.single.value, 10);
    final dir = await Directory.systemTemp.createTemp('regional_pdf_');
    try {
      final file = File('${dir.path}/weight.pdf');
      await file.writeAsBytes(bytes);
      final result = await Process.run('/usr/bin/swift', [
        '-e',
        'import Foundation; import PDFKit; guard let d = PDFDocument(url: URL(fileURLWithPath: CommandLine.arguments[1])), let s = d.string else { exit(1) }; print(s)',
        file.path,
      ]);
      expect(result.exitCode, 0, reason: '${result.stderr}');
      expect(result.stdout, contains('Peso (lb)'));
      expect(result.stdout, isNot(contains('22,05')));
      expect(result.stdout, contains('10'));
    } finally {
      await dir.delete(recursive: true);
    }
  }, skip: Platform.isMacOS ? false : 'Richiede PDFKit su macOS');
}

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:baubook/gemini_service.dart';
import 'package:baubook/app_share_links.dart';
import 'package:baubook/l10n.dart';
import 'package:baubook/models.dart';
import 'package:baubook/pdf_export.dart';
import 'package:baubook/pdf_sections.dart';
import 'package:baubook/screens/pdf_options_screen.dart';
import 'package:baubook/screens/qr_screen.dart';
import 'package:baubook/store.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Documents extends PathProviderPlatform {
  _Documents(this.path);
  final String path;
  @override
  Future<String?> getApplicationDocumentsPath() async => path;
}

Dog sample() => Dog(
  id: 'dog',
  name: 'Luna',
  breed: 'Meticcio',
  microchip: '123',
  birthDate: DateTime(2020),
  ownerName: 'Owner secret',
  ownerPhone: '123456789',
  allergies: 'Allergy secret',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => initializeDateFormatting());

  test(
    'PDF choices persist, survive restore and accept empty selection',
    () async {
      final temp = await Directory.systemTemp.createTemp('baubook_pdf_test_');
      final priorPath = PathProviderPlatform.instance;
      PathProviderPlatform.instance = _Documents(temp.path);
      addTearDown(() async {
        PathProviderPlatform.instance = priorPath;
        await temp.delete(recursive: true);
      });
      FlutterSecureStorage.setMockInitialValues({});
      SharedPreferences.setMockInitialValues({
        'auto_backup_enabled': false,
        'dogs_v1': jsonEncode([sample().toJson()]),
      });
      final store = AppStore();
      await store.load();
      expect(store.pdfSections, PdfSection.all);
      await store.setProvider(AiProvider.groq);
      await store.setAutoBackup(dir: 'content://example/tree/fake');
      await store.setPdfSections({PdfSection.vaccine, PdfSection.weight});
      final bytes = await store.createBackupBytes();
      final data = jsonDecode(utf8.decode(bytes)) as Map;
      expect(data['preferences']['provider'], 'groq');
      expect(data['preferences'], isNot(contains('autoBackupDir')));
      expect(
        data['preferences']['pdfSections'],
        unorderedEquals(['vaccine', 'weight']),
      );
      final reopened = AppStore();
      await reopened.load();
      expect(reopened.pdfSections, {PdfSection.vaccine, PdfSection.weight});
      await reopened.setPdfSections({});
      await reopened.setProvider(AiProvider.gemini);
      await reopened.restoreBackupBytes(bytes);
      expect(reopened.provider, AiProvider.groq);
      expect(reopened.autoBackupDir, 'content://example/tree/fake');
      expect(reopened.pdfSections, {PdfSection.vaccine, PdfSection.weight});
      (data['preferences'] as Map).remove('pdfSections');
      await reopened.setPdfSections({});
      await reopened.restoreBackupBytes(
        Uint8List.fromList(utf8.encode(jsonEncode(data))),
      );
      expect(reopened.pdfSections, isEmpty);
      final empty = await reopened.createBackupBytes();
      await reopened.setPdfSections(PdfSection.all);
      await reopened.restoreBackupBytes(empty);
      expect(reopened.pdfSections, isEmpty);
    },
  );

  test('QR cannot expose omitted owner or clinical data', () {
    final dog = sample();
    final text = emergencyText(dog, includeOwner: false, includeHealth: false);
    expect(text, contains('Luna'));
    expect(text, isNot(contains('Owner secret')));
    expect(text, isNot(contains('123456789')));
    expect(text, isNot(contains('Allergy secret')));
  });

  testWidgets(
    'PDF generates with only mandatory profile even with oversized QR data',
    (tester) async {
      final dog = sample()..allergies = List.filled(5000, 'x').join();
      final result = await tester.runAsync(
        () => buildDogPdf(dog, sections: {}),
      );
      expect(result, isNotNull);
      final pdf = latin1.decode(result!);
      expect(pdf.startsWith('%PDF'), isTrue);
      final pages = RegExp(r'/Type\s*/Page\b').allMatches(pdf).length;
      expect(pages, greaterThan(0));
      expect(
        RegExp(RegExp.escape(appDownloadUrl)).allMatches(pdf).length,
        pages,
      );
    },
  );

  testWidgets('PDF form recalls choice and profile cannot be unchecked', (
    tester,
  ) async {
    final store = AppStore()..pdfSections = {PdfSection.vaccine};
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: store,
        child: MaterialApp(home: PdfOptionsScreen(dog: sample())),
      ),
    );
    await tester.pumpAndSettle();
    final vaccine = tester.widget<CheckboxListTile>(
      find.byKey(const ValueKey('pdf-vaccine')),
    );
    final parasite = tester.widget<CheckboxListTile>(
      find.byKey(const ValueKey('pdf-parasite')),
    );
    expect(vaccine.value, isTrue);
    expect(parasite.value, isFalse);
    final profile = tester.widget<CheckboxListTile>(
      find.byType(CheckboxListTile).first,
    );
    expect(profile.value, isTrue);
    expect(profile.onChanged, isNull);
  });

  test('PDF title includes the unmodified name in all five languages', () {
    final original = L10n.code;
    addTearDown(() => L10n.code = original);
    for (final (code, expected) in [
      ('it', 'Libretto Sanitario di Harry'),
      ('en', 'Health Record for Harry'),
      ('de', 'Gesundheitspass für Harry'),
      ('es', 'Cartilla sanitaria de Harry'),
      ('fr', 'Carnet de santé de Harry'),
    ]) {
      L10n.code = code;
      expect(l10n.pdfHealthRecordTitle('Harry'), expected);
      expect(l10n.pdfHealthRecordTitle('Éloïse'), contains('Éloïse'));
    }
  });

  testWidgets('PDF selection retains all options and supports bulk selection', (
    tester,
  ) async {
    final store = AppStore()..pdfSections = {PdfSection.vaccine};
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: store,
        child: MaterialApp(home: PdfOptionsScreen(dog: sample())),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byType(CheckboxListTile),
      findsNWidgets(PdfSection.values.length + 1),
    );
    await tester.tap(find.text(l10n.pdfSelectAll));
    await tester.pumpAndSettle();
    expect(
      tester
          .widgetList<CheckboxListTile>(find.byType(CheckboxListTile))
          .every((tile) => tile.value == true),
      isTrue,
    );
    await tester.tap(find.text(l10n.pdfSelectNone));
    await tester.pumpAndSettle();
    final tiles = tester
        .widgetList<CheckboxListTile>(find.byType(CheckboxListTile))
        .toList();
    expect(tiles.first.value, isTrue);
    expect(tiles.first.onChanged, isNull);
    expect(tiles.skip(1).every((tile) => tile.value == false), isTrue);
    final vaccine = find.byKey(const ValueKey('pdf-vaccine'));
    await tester.ensureVisible(vaccine);
    await tester.pumpAndSettle();
    await tester.tap(vaccine);
    await tester.pumpAndSettle();
    expect(tester.widget<CheckboxListTile>(vaccine).value, isTrue);
    expect(store.pdfSections, {PdfSection.vaccine});
    expect(tester.takeException(), isNull);
  });
}

// Temporary helper: renders the Plus screens with real fonts and saves the
// PNG previews used by PlusInfoScreen. Run with:
//   flutter test test/_plus_capture_test.dart --dart-define=BAUBOOK_PLUS_PREVIEW=true
import 'dart:io';
import 'dart:ui' as ui;

import 'package:baubook/l10n.dart';
import 'package:baubook/models.dart';
import 'package:baubook/pet_journal.dart';
import 'package:baubook/pet_sitter_plan.dart';
import 'package:baubook/premium_purchases.dart';
import 'package:baubook/screens/plus_appearance_screen.dart';
import 'package:baubook/screens/plus_expenses_screen.dart';
import 'package:baubook/screens/plus_health_screen.dart';
import 'package:baubook/screens/plus_home_layout_screen.dart';
import 'package:baubook/screens/plus_journal_screen.dart';
import 'package:baubook/screens/plus_pet_sitter_screen.dart';
import 'package:baubook/store.dart';
import 'package:baubook/theme.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Il tema dell'app imposta Baloo2 globalmente, ma alcuni textStyle espliciti
/// (chip, pulsanti) non hanno famiglia e nei test cadono sul font Ahem.
ThemeData _captureTheme() {
  final base = buildTheme(false);
  TextStyle? family(TextStyle? style) => style?.copyWith(fontFamily: 'Baloo2');
  WidgetStateProperty<TextStyle?>? buttonStyle(ButtonStyle? style) =>
      WidgetStatePropertyAll(family(style?.textStyle?.resolve({})));
  return base.copyWith(
    chipTheme: base.chipTheme.copyWith(
      labelStyle: family(base.chipTheme.labelStyle),
      secondaryLabelStyle: family(base.chipTheme.secondaryLabelStyle),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: base.outlinedButtonTheme.style?.copyWith(
        textStyle: buttonStyle(base.outlinedButtonTheme.style),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: base.textButtonTheme.style?.copyWith(
        textStyle: buttonStyle(base.textButtonTheme.style),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: base.segmentedButtonTheme.style?.copyWith(
        textStyle: buttonStyle(base.segmentedButtonTheme.style),
      ),
    ),
  );
}

void main() {
  setUpAll(() => initializeDateFormatting());

  testWidgets('capture plus previews', (t) async {
    expect(
      PremiumPurchases.instance.plusAccess,
      isTrue,
      reason: 'Run with --dart-define=BAUBOOK_PLUS_PREVIEW=true',
    );
    L10n.code = 'it';

    final now = DateTime.now();
    DateTime daysAgo(int days) => now.subtract(Duration(days: days));
    DateTime daysFromNow(int days) => now.add(Duration(days: days));

    final dog = Dog(
      id: 'd1',
      name: 'Muffin',
      breed: 'Golden Retriever',
      microchip: '380260000000001',
      birthDate: DateTime(2021, 4, 12),
      ownerName: 'Giulia',
      vetName: 'Dott.ssa Rossi',
      sex: 'Femmina',
      neutered: true,
      entries: [
        Entry(
          id: 'e1',
          type: EntryType.vaccine,
          date: DateTime(now.year, 1, 15),
          title: 'Vaccinazione',
          nextDate: DateTime(now.year + 1, 1, 15),
          cost: 45,
        ),
        Entry(
          id: 'e2',
          type: EntryType.parasite,
          date: DateTime(now.year, 2, 10),
          title: 'Antiparassitario',
          nextDate: daysFromNow(22),
          cost: 28,
        ),
        Entry(
          id: 'e3',
          type: EntryType.weight,
          date: daysAgo(3),
          title: 'Peso',
          value: 28.4,
        ),
        Entry(
          id: 'e4',
          type: EntryType.therapy,
          date: DateTime(now.year, 4, 2),
          title: 'Terapia',
          dosage: '1 compressa ogni 12 ore',
          endDate: DateTime(now.year, 4, 20),
          cost: 36,
        ),
        Entry(
          id: 'e5',
          type: EntryType.visit,
          date: DateTime(now.year, 3, 5),
          title: 'Visita veterinaria',
          cost: 65,
        ),
        Entry(
          id: 'e6',
          type: EntryType.analysis,
          date: DateTime(now.year, 5, 18),
          title: 'Analisi del sangue',
          cost: 90,
        ),
        Entry(
          id: 'e7',
          type: EntryType.surgery,
          date: DateTime(now.year, 6, 9),
          title: 'Intervento',
          cost: 180,
        ),
        Entry(
          id: 'e8',
          type: EntryType.visit,
          date: DateTime(now.year - 1, 11, 12),
          title: 'Visita veterinaria',
          cost: 120,
        ),
      ],
      journal: [
        JournalRecord(
          id: 'j1',
          kind: JournalKind.meal,
          date: daysAgo(0),
          text: 'Crocchette',
          grams: 120,
          notes: 'Finite in pochi minuti.',
        ),
        JournalRecord(
          id: 'j2',
          kind: JournalKind.note,
          date: daysAgo(1),
          text: 'Passeggiata al parco, ottimo umore.',
        ),
        JournalRecord(
          id: 'j3',
          kind: JournalKind.meal,
          date: daysAgo(2),
          text: 'Pollo e riso',
          grams: 160,
        ),
      ],
      petSitter: const PetSitterPlan(
        feeding: 'Crocchette 120 g alle 8 e alle 19. Acqua sempre fresca.',
        routine:
            'Due passeggiate al giorno, 30 minuti al mattino e 20 la sera.',
        care: 'Pulire gli occhi con una garza. Coccole e gioco dopo i pasti.',
        emergency: 'In caso di emergenza chiamare Giulia al 333 1234567.',
        includeOwner: true,
        includeHealth: true,
        includeTherapies: true,
      ),
    );
    final store = AppStore()..dogs = [dog];

    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(430, 932);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);

    final key = GlobalKey();
    Widget app(Widget screen) => ChangeNotifierProvider.value(
      value: store,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: _captureTheme(),
        locale: const Locale('it'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: RepaintBoundary(key: key, child: screen),
      ),
    );

    // Real fonts, otherwise text is rendered as boxes in widget tests.
    await t.runAsync(() async {
      for (final weight in ['Regular', 'SemiBold', 'Bold', 'ExtraBold']) {
        final bytes = File('assets/fonts/Baloo2-$weight.ttf').readAsBytesSync();
        await (FontLoader(
          'Baloo2',
        )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
      }
      final icons = File(
        'build/unit_test_assets/fonts/MaterialIcons-Regular.otf',
      ).readAsBytesSync();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(Future.value(ByteData.sublistView(icons)))).load();
      // Chip e widget Material usano il font di sistema (Roboto nei test).
      final flutterRoot =
          Platform.environment['FLUTTER_ROOT'] ??
          '${Platform.environment['HOME']}/flutter';
      for (final weight in ['Regular', 'Bold']) {
        final file = File(
          '$flutterRoot/bin/cache/artifacts/material_fonts/Roboto-$weight.ttf',
        );
        if (file.existsSync()) {
          final data = ByteData.sublistView(file.readAsBytesSync());
          await (FontLoader('Roboto')..addFont(Future.value(data))).load();
          // Widget con textStyle esplicito senza famiglia usano il font
          // predefinito dei test (Ahem): lo sostituiamo con Roboto.
          await (FontLoader('Ahem')..addFont(Future.value(data))).load();
        }
      }
    });

    Directory('assets/plus').createSync(recursive: true);

    Future<void> shot(String name, Widget screen) async {
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(app(screen));
      await t.pumpAndSettle();
      await t.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 2);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        File('assets/plus/$name.png')
            .writeAsBytesSync(data!.buffer.asUint8List());
        image.dispose();
      });
    }

    await shot('plus_expenses', const PlusExpensesScreen());
    await shot('plus_health', const PlusHealthScreen());
    await shot('plus_journal', const PlusJournalScreen());
    await shot('plus_sitter', const PlusPetSitterScreen());
    await shot('plus_appearance', const PlusAppearanceScreen());
    await shot('plus_home', const PlusHomeLayoutScreen());
  }, skip: !const bool.fromEnvironment('BAUBOOK_PLUS_PREVIEW'));
}

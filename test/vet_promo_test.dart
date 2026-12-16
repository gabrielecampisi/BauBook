import 'dart:io';
import 'dart:ui' as ui;

import 'package:baubook/bau_design.dart';
import 'package:baubook/l10n.dart';
import 'package:baubook/screens/more_sheet.dart';
import 'package:baubook/screens/vet_promo_screen.dart';
import 'package:baubook/store.dart';
import 'package:baubook/theme.dart';
import 'package:baubook/vet_promo_pdf.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

void main() {
  final artifacts = Platform.environment['BAU_VET_ARTIFACTS'];
  tearDown(() => L10n.code = 'it');

  testWidgets('both entry points open the same page', (tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AppStore(),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(false),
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
    await tester.tap(find.text('OPEN'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('settings-vet-promo')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-vet-promo')));
    await tester.pumpAndSettle();
    expect(find.byType(VetPromoScreen), findsOneWidget);
    Navigator.of(tester.element(find.byType(VetPromoScreen))).pop();
    await tester.pumpAndSettle();
    // Il back riporta alle Impostazioni: la tessera Condividi è ancora lì.
    await tester.ensureVisible(find.byKey(const ValueKey('settings-share')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-share')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('share-vet-promo')));
    await tester.tap(find.byKey(const ValueKey('share-vet-promo')));
    await tester.pumpAndSettle();
    expect(find.byType(VetPromoScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('page adapts and PDF builds in every supported language', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final boundary = GlobalKey();
    for (final code in L10n.supported) {
      L10n.code = code;
      final pdf = await buildVetPromoPdf();
      expect(pdf.take(4).toList(), '%PDF'.codeUnits);
      if (artifacts != null) {
        await tester.runAsync(
          () => File('$artifacts/vet-promo-$code.pdf').writeAsBytes(pdf),
        );
      }
      for (final (width, scale) in [(320.0, 1.8), (430.0, 1.0)]) {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          RepaintBoundary(
            key: boundary,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: buildTheme(false),
              home: const VetPromoScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(l10n.vetPromoPageHeadline), findsOneWidget);
        expect(
          tester
              .widget<BauPanel>(find.byKey(const ValueKey('vet-promo-intro')))
              .color,
          vetPromoIntroColor,
        );
        await tester.scrollUntilVisible(
          find.text(l10n.vetPromoPageBenefitsHeading),
          200,
        );
        expect(find.text(l10n.vetPromoPageBenefitsHeading), findsOneWidget);
        await tester.scrollUntilVisible(find.text(l10n.vetPromoPageFree), 200);
        expect(find.text(l10n.vetPromoPageFree), findsOneWidget);
        for (final pdfText in [
          l10n.vetPromoTagline,
          l10n.vetPromoProblemHeading,
          l10n.vetPromoProblem,
          ...vetPromoFeatures(),
        ]) {
          expect(find.text(pdfText), findsNothing);
        }
        expect(find.textContaining('Plus'), findsNothing);
        final button = find.byKey(const ValueKey('vet-promo-export'));
        await tester.scrollUntilVisible(button, 300);
        expect(find.text(l10n.vetPromoDownload), findsOneWidget);
        expect(tester.takeException(), isNull, reason: '$code $width $scale');
        if (artifacts != null && code == 'it' && width == 430) {
          tester
              .state<ScrollableState>(find.byType(Scrollable).first)
              .position
              .jumpTo(0);
          await tester.pumpAndSettle();
          await tester.runAsync(() async {
            await precacheImage(
              const AssetImage('assets/muffin_visite.webp'),
              tester.element(find.byType(VetPromoScreen)),
            );
            await precacheImage(
              const AssetImage('assets/logo_baubook.png'),
              tester.element(find.byType(VetPromoScreen)),
            );
            for (final weight in ['Regular', 'SemiBold', 'Bold', 'ExtraBold']) {
              final bytes = await File('assets/fonts/Baloo2-$weight.ttf')
                  .readAsBytes();
              await (FontLoader(
                'Baloo2',
              )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
            }
            final icons = await File(
              'build/unit_test_assets/fonts/MaterialIcons-Regular.otf',
            ).readAsBytes();
            await (FontLoader(
              'MaterialIcons',
            )..addFont(Future.value(ByteData.sublistView(icons)))).load();
          });
          await tester.pumpAndSettle();
          await tester.runAsync(() async {
            final image =
                await (boundary.currentContext!.findRenderObject()!
                        as RenderRepaintBoundary)
                    .toImage(pixelRatio: 2);
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            await File('$artifacts/vet-promo-screen.png')
                .writeAsBytes(data!.buffer.asUint8List());
            image.dispose();
          });
        }
      }
    }
  });
}

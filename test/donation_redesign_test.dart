import 'dart:io';
import 'dart:ui' as ui;

import 'package:baubook/bau_design.dart';
import 'package:baubook/l10n.dart';
import 'package:baubook/regional_formats.dart';
import 'package:baubook/screens/more_sheet.dart';
import 'package:baubook/theme.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Donazioni: template, scelte, URL PayPal e responsive', (
    t,
  ) async {
    final originalLang = L10n.code;
    final originalFormats = RegionalFormats.current;
    RegionalFormats.current = const RegionalFormats(currency: 'USD');
    final launches = <String>[];
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'launch') {
        expect(call.arguments['useWebView'], false);
        launches.add(call.arguments['url'] as String);
        return true;
      }
      return false;
    });
    addTearDown(() async {
      messenger.setMockMethodCallHandler(channel, null);
      L10n.code = originalLang;
      RegionalFormats.current = originalFormats;
      t.view.resetPadding();
      t.view.resetViewPadding();
      await t.binding.setSurfaceSize(null);
    });
    const assets = [
      'assets/muffin_donazioni.webp',
      'assets/donation_cookie_one.webp',
      'assets/donation_cookie_two.webp',
      'assets/donation_cookie_box.webp',
    ];
    final capture = Platform.environment['BAU_DONATION_CAPTURE'] == '1';
    if (capture) {
      await t.runAsync(() async {
        for (final weight in ['Regular', 'SemiBold', 'Bold', 'ExtraBold']) {
          final bytes = File('assets/fonts/Baloo2-$weight.ttf')
              .readAsBytesSync();
          await (FontLoader(
            'Baloo2',
          )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
        }
        final bytes = File(
          'build/unit_test_assets/fonts/MaterialIcons-Regular.otf',
        ).readAsBytesSync();
        await (FontLoader(
          'MaterialIcons',
        )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
      });
      await t.pumpWidget(const MaterialApp(home: SizedBox()));
      final c = t.element(find.byType(SizedBox).first);
      await t.runAsync(() async {
        for (final asset in [...assets, 'assets/paw_dog.png']) {
          await rootBundle.load(asset);
          await precacheImage(AssetImage(asset), c);
        }
      });
    }
    final key = GlobalKey();
    for (final width in [320.0, 390.0, 800.0]) {
      await t.binding.setSurfaceSize(Size(width, 844));
      final statusTop = width == 320 ? 60.0 : 24.0;
      t.view.viewPadding = FakeViewPadding(
        top: statusTop * t.view.devicePixelRatio,
      );
      t.view.padding = t.view.viewPadding;
      for (final lang in ['it', 'de']) {
        L10n.code = lang;
        await t.pumpWidget(const SizedBox());
        await t.pumpWidget(
          RepaintBoundary(
            key: key,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: buildTheme(false),
              builder: (_, child) => BauStatusBarSafeArea(child: child!),
              home: Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: TextButton(
                      onPressed: () => openDonation(context),
                      child: const Text('OPEN'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await t.tap(find.text('OPEN'));
        await t.pumpAndSettle();
        expect(find.text(tr('Sostieni BauBook')), findsOneWidget);
        expect(find.byType(BauBackdrop), findsOneWidget);
        Finder picture(String name) => find.byWidgetPredicate(
          (w) =>
              w is Image &&
              w.image is AssetImage &&
              (w.image as AssetImage).assetName == name,
        );
        for (final asset in assets) {
          expect(picture(asset), findsOneWidget);
        }
        final mascot = t.getRect(picture(assets.first));
        final back = t.getRect(find.byTooltip(tr('Indietro')));
        final panel = t.getRect(
          find.byKey(const ValueKey('donation-message-panel')),
        );
        expect(mascot.overlaps(back), false);
        expect(back.top, greaterThanOrEqualTo(statusTop));
        expect(
          (mascot.top + mascot.height * .989 - panel.top).abs(),
          lessThan(5),
        );
        final pay = find.byKey(const ValueKey('donation-paypal'));
        expect(find.text('0,99 €'), findsOneWidget);
        expect(find.text('1,99 €'), findsOneWidget);
        expect(find.text('4,99 €'), findsOneWidget);
        expect(find.byIcon(Icons.radio_button_checked), findsNothing);
        expect(t.takeException(), isNull);
        if (capture && width == 390 && lang == 'it') {
          await t.runAsync(() async {
            final boundary =
                key.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            final image = await boundary.toImage(pixelRatio: 2);
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            Directory('build/qa_donation').createSync(recursive: true);
            File('build/qa_donation/donation-390.png')
                .writeAsBytesSync(data!.buffer.asUint8List());
            image.dispose();
          });
        }
        for (var i = 0; i < 3; i++) {
          final choice = find.byKey(ValueKey('donation-gift-$i'));
          await t.ensureVisible(choice);
          await t.pumpAndSettle();
          final count = launches.length;
          await t.tap(choice);
          await t.pumpAndSettle();
          expect(launches.length, count);
          expect(find.byIcon(Icons.radio_button_checked), findsOneWidget);
          await t.ensureVisible(pay);
          await t.tap(pay);
          await t.pumpAndSettle();
          expect(
            launches.last,
            'https://www.paypal.me/gabrielecampisi74/${['0.99', '1.99', '4.99'][i]}EUR',
          );
        }
        final choice = find.byKey(const ValueKey('donation-gift-2'));
        await t.ensureVisible(choice);
        await t.pumpAndSettle();
        await t.tap(choice);
        await t.pumpAndSettle();
        expect(find.byIcon(Icons.radio_button_checked), findsNothing);
        await t.ensureVisible(pay);
        await t.tap(pay);
        await t.pumpAndSettle();
        expect(launches.last, 'https://www.paypal.me/gabrielecampisi74');
        expect(t.takeException(), isNull);
        final scroll = t.state<ScrollableState>(find.byType(Scrollable));
        scroll.position.jumpTo(scroll.position.minScrollExtent);
        await t.pumpAndSettle();
        await t.tap(find.byTooltip(tr('Indietro')));
        await t.pumpAndSettle();
        expect(find.text('OPEN'), findsOneWidget);
      }
    }
  });
}

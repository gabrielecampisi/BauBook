import 'package:baubook/l10n.dart';
import 'package:baubook/screens/more_sheet.dart';
import 'package:baubook/theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

Future<void> _open(WidgetTester t) => t.pumpWidget(
  MaterialApp(
    theme: buildTheme(false),
    home: const Scaffold(body: ShareAppDialog()),
  ),
);

List<String> _qrData(WidgetTester t) => [
  for (final q in t.widgetList<QrImageView>(find.byType(QrImageView)))
    (q.key! as ValueKey<String>).value.substring(3),
];

const _ch = MethodChannel('it.baubook.app/device');
int _calls = 0;

void _mockIdiom(WidgetTester t, Object? Function() answer) {
  _calls = 0;
  t.binding.defaultBinaryMessenger.setMockMethodCallHandler(_ch, (c) async {
    _calls++;
    return answer();
  });
  addTearDown(
    () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(_ch, null),
  );
}

void main() {
  tearDown(() => L10n.code = 'it');

  test('URL esatti', () {
    expect(
      appDownloadUrl,
      'https://play.google.com/store/apps/details?id=it.baubook.app',
    );
    expect(iosTestUrl, 'https://gabrielecampisi.github.io/BauBook/ios/');
  });

  testWidgets('Android: solo QR Play Store', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    _mockIdiom(t, () => true);
    await _open(t);
    await t.pumpAndSettle();
    expect(_calls, 0);
    expect(_qrData(t), [appDownloadUrl]);
    expect(find.text('Versione provvisoria di test'), findsNothing);
    expect(find.text('Condividi link'), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('iPad, errore del canale o risposta nulla: nessun QR di test', (
    t,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    for (final answer in <Object? Function()>[
      () => false,
      () => null,
      () => throw PlatformException(code: 'x'),
    ]) {
      _mockIdiom(t, answer);
      await t.pumpWidget(const SizedBox());
      await _open(t);
      await t.pumpAndSettle();
      expect(_calls, 1);
      expect(_qrData(t), [appDownloadUrl]);
    }
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('iPhone: QR Play Store + QR versione di test, tradotto', (
    t,
  ) async {
    _mockIdiom(t, () => true);
    for (final entry in {
      'it': 'Versione provvisoria di test',
      'en': 'Provisional test version',
      'fr': 'Version provisoire de test',
      'es': 'Versión provisional de prueba',
      'de': 'Vorläufige Testversion',
    }.entries) {
      L10n.code = entry.key;
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      for (final w in [320.0, 430.0]) {
        await t.binding.setSurfaceSize(Size(w, 900));
        for (final scale in [1.0, 1.8]) {
          t.platformDispatcher.textScaleFactorTestValue = scale;
          await t.pumpWidget(const SizedBox());
          await _open(t);
          await t.pumpAndSettle();
          expect(_qrData(t), [appDownloadUrl, iosTestUrl]);
          expect(find.text(entry.value), findsOneWidget);
          expect(t.takeException(), isNull);
        }
      }
    }
    debugDefaultTargetPlatformOverride = null;
    t.platformDispatcher.clearAllTestValues();
    await t.binding.setSurfaceSize(null);
  });
}

import 'dart:io';

import 'package:baubook/bau_design.dart';
import 'package:baubook/l10n.dart';
import 'package:baubook/store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  tearDown(() => L10n.code = 'it');

  test('tutti gli snackbar applicativi passano dal componente di Muffin', () {
    final direct = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File ||
          !f.path.endsWith('.dart') ||
          f.path.contains('/l10n/')) {
        continue;
      }
      final count = RegExp(r'\bSnackBar\(')
          .allMatches(f.readAsStringSync())
          .length;
      if (count > 0 && !(f.path == 'lib/bau_design.dart' && count == 1)) {
        direct.add(f.path);
      }
    }
    expect(direct, isEmpty);
  });

  test('palette and duration match severity, text contrast >= 4.5', () {
    for (final kind in BauToastKind.values) {
      final toast = muffinToast(content: const Text('Message'), kind: kind);
      expect(toast.backgroundColor, kind.background);
      expect(toast.duration.inSeconds, kind == BauToastKind.success ? 8 : 12);
      final contrast =
          (kind.background.computeLuminance() + .05) /
          (kind.foreground.computeLuminance() + .05);
      expect(contrast, greaterThanOrEqualTo(4.5));
    }
    expect(BauToastKind.success.background, const Color(0xffe7f6da));
    expect(BauToastKind.warning.background, const Color(0xffffeccb));
    expect(BauToastKind.error.background, const Color(0xfffbdfe2));
  });

  testWidgets('Muffin resta visibile a lungo e si chiude al tocco', (t) async {
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                muffinToast(
                  content: const Text('Messaggio'),
                  kind: BauToastKind.error,
                ),
              ),
              child: const Text('OPEN'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('OPEN'));
    await t.pumpAndSettle();
    await t.pump(const Duration(seconds: 8));
    final toast = find.byKey(const ValueKey('muffin-toast'));
    expect(toast, findsOneWidget);
    await t.tap(find.text('Messaggio'));
    await t.pumpAndSettle();
    expect(toast, findsNothing);
    await t.tap(find.text('OPEN'));
    await t.pumpAndSettle();
    await t.pump(const Duration(seconds: 13));
    await t.pumpAndSettle();
    expect(toast, findsNothing);
  });

  testWidgets(
    'Muffin annuncia il ripristino in tutte le lingue e su schermi stretti',
    (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      for (final lang in L10n.supported) {
        L10n.code = lang;
        for (final scale in [1.0, 1.8]) {
          await t.pumpWidget(const SizedBox());
          await t.pumpWidget(
            MaterialApp(
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: Scaffold(
                body: Builder(
                  builder: (context) {
                    return TextButton(
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          muffinToast(
                            kind: BauToastKind.warning,
                            content: Text(
                              const RestoreResult(3, skippedFiles: 1).message,
                            ),
                          ),
                        );
                      },
                      child: const Text('OPEN'),
                    );
                  },
                ),
              ),
            ),
          );
          await t.tap(find.text('OPEN'));
          await t.pump(const Duration(milliseconds: 350));
          final toast = find.byKey(const ValueKey('muffin-toast'));
          expect(toast, findsOneWidget);
          expect(
            find.descendant(of: toast, matching: find.text('Muffin')),
            findsOneWidget,
          );
          expect(
            find.descendant(of: toast, matching: find.byType(Image)),
            findsOneWidget,
          );
          expect(
            find.text(const RestoreResult(3, skippedFiles: 1).message),
            findsOneWidget,
          );
          expect(t.takeException(), isNull);
        }
      }
    },
  );
}

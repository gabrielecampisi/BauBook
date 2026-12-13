import 'package:baubook/l10n.dart';
import 'package:baubook/screens/appearance_color_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('picker commits only on confirm and keeps colors opaque', (
    t,
  ) async {
    Color? result;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await showDialog<Color>(
                  context: context,
                  builder: (_) => const AppearanceColorPicker(
                    initialColor: Color(0xffff0000),
                    label: 'Color',
                  ),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Open'));
    await t.pumpAndSettle();
    expect(find.text('#FF0000'), findsOneWidget);
    final band = find.byKey(const ValueKey('appearance-hue-band'));
    final rect = t.getRect(band);
    await t.tapAt(Offset(rect.left + rect.width / 3, rect.center.dy));
    await t.pumpAndSettle();
    // Pointer interaction moves the hue; the slider also allows exact values.
    expect(find.text('#FF0000'), findsNothing);
    t.widget<Slider>(find.byType(Slider).first).onChanged!(120);
    await t.pumpAndSettle();
    expect(find.text('#00FF00'), findsOneWidget);
    expect(result, isNull);
    await t.ensureVisible(find.text(l10n.msgAnnulla));
    await t.tap(find.text(l10n.msgAnnulla));
    await t.pumpAndSettle();
    expect(result, isNull);

    await t.tap(find.text('Open'));
    await t.pumpAndSettle();
    t.widget<Slider>(find.byType(Slider).first).onChanged!(240);
    await t.pumpAndSettle();
    expect(find.text('#0000FF'), findsOneWidget);
    await t.ensureVisible(find.text(l10n.msgConferma));
    await t.tap(find.text(l10n.msgConferma));
    await t.pumpAndSettle();
    expect(result, const Color(0xff0000ff));
    expect(t.takeException(), isNull);
  });
}

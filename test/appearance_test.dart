import 'package:baubook/appearance.dart';
import 'package:baubook/bau_design.dart';
import 'package:material_ui/material_ui.dart';
import 'package:baubook/theme.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'decorative BauPanel follows palette, semantic box remains fixed',
    (t) async {
      const old = Color(0xffdff2fd);
      const oldStitch = Color(0xff7fbbe0);
      const status = Color(0xffffefd4);
      for (final palette in [
        BauPalette.baseline,
        BauPalette.presets['lavender']!,
      ]) {
        await t.pumpWidget(
          MaterialApp(
            theme: buildTheme(false, palette: palette),
            home: const Scaffold(
              body: Column(
                children: [
                  BauPanel(
                    color: old,
                    stitch: oldStitch,
                    child: Text('decorative'),
                  ),
                  BauPanel(child: Text('primary')),
                  BauPanel(
                    color: status,
                    semanticColor: true,
                    child: Text('semantic'),
                  ),
                ],
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        final panels = find.byType(BauPanel);
        BoxDecoration decoration(int index) =>
            t
                    .widget<Container>(
                      find
                          .descendant(
                            of: panels.at(index),
                            matching: find.byType(Container),
                          )
                          .first,
                    )
                    .decoration!
                as BoxDecoration;
        expect(
          decoration(0).color,
          palette.original ? old : palette.secondaryPanel,
        );
        expect(decoration(1).color, palette.panel);
        expect(decoration(2).color, status);
        final stitch =
            t
                    .widget<CustomPaint>(
                      find
                          .descendant(
                            of: panels.first,
                            matching: find.byType(CustomPaint),
                          )
                          .first,
                    )
                    .painter!
                as BauStitchPainter;
        expect(stitch.color, palette.surfaceOutline(old, oldStitch));
      }
    },
  );

  test('all seven presets are readable and survive theme construction', () {
    expect(BauPalette.presets, hasLength(7));
    for (final palette in BauPalette.presets.values) {
      expect(palette.readable, isTrue);
      expect(palette.panel, isNot(palette.secondaryPanel));
      expect(palette.surface(const Color(0xfffbf6ea)), palette.panel);
      expect(palette.surface(const Color(0xffdff2fd)), palette.secondaryPanel);
      expect(BauPalette.fromJson(palette.toJson()), isNotNull);
      final theme = buildTheme(false, palette: palette);
      expect(theme.extension<BauPalette>(), same(palette));
      expect(theme.colorScheme.primary, palette.accent);
    }
  });
  test('presets have distinct motifs and differentiated panel colors', () {
    expect(BauPalette.baseline.pattern, BauPattern.original);
    expect(BauPalette.baseline.mode, BauBackground.watercolor);
    final themed = BauPalette.presets.entries
        .where((e) => e.key != 'original')
        .map((e) => e.value)
        .toList();
    expect(themed.map((p) => p.pattern).toSet(), hasLength(6));
    expect(themed.map((p) => p.mode).toSet(), hasLength(3));
    for (final palette in themed) {
      expect(
        BauPalette.contrast(palette.panel, palette.secondaryPanel),
        greaterThanOrEqualTo(1.3),
      );
      final restored = BauPalette.fromJson(palette.toJson())!;
      expect(restored.pattern, palette.pattern);
      expect(restored.mode, palette.mode);
    }
  });
  test('dark backgrounds and panels, light buttons adapt independently', () {
    final palette = BauPalette.presets['ocean']!.copyWith(
      background: const Color(0xff101020),
      panel: const Color(0xff252525),
      secondaryPanel: const Color(0xffeeeeee),
      accent: const Color(0xfff9f4a0),
    );
    expect(palette.readable, isTrue);
    expect(palette.backgroundInk, Colors.white);
    expect(palette.panelInk, Colors.white);
    expect(palette.secondaryInk, BauPalette.ink);
    expect(palette.accentInk, Colors.black);
    for (final pair in [
      (palette.backgroundInk, palette.background),
      (palette.panelInk, palette.panel),
      (palette.secondaryInk, palette.secondaryPanel),
      (palette.accentInk, palette.accentEnd),
    ]) {
      expect(BauPalette.contrast(pair.$1, pair.$2), greaterThanOrEqualTo(4.5));
    }
    expect(BauPalette.fromJson(palette.toJson())!.backgroundInk, Colors.white);
  });
  testWidgets('panel text inherits the actual main or secondary foreground', (
    t,
  ) async {
    final palette = BauPalette.presets['ocean']!.copyWith(
      background: const Color(0xff131722),
      panel: const Color(0xff202020),
      secondaryPanel: const Color(0xffeeeeee),
      accent: const Color(0xfff9f4a0),
    );
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(false, palette: palette),
        home: const Scaffold(
          body: Column(
            children: [
              BauPanel(child: Text('Main', style: BauDesign.title)),
              BauPanel(
                color: Color(0xffdff2fd),
                child: Text('Secondary', style: BauDesign.body),
              ),
              BauPrimaryButton(label: 'Action', onTap: null),
            ],
          ),
        ),
      ),
    );
    expect(
      DefaultTextStyle.of(t.element(find.text('Main'))).style.color,
      Colors.white,
    );
    expect(
      DefaultTextStyle.of(t.element(find.text('Secondary'))).style.color,
      palette.secondaryInk,
    );
    expect(t.widget<Text>(find.text('Action')).style?.color, palette.accentInk);
  });
  test('older custom theme codes migrate without losing original settings', () {
    final old = BauPalette.presets['forest']!.toJson()
      ..remove('secondaryPanel');
    final migrated = BauPalette.fromJson(old)!;
    expect(migrated.panel.toARGB32(), old['panel']);
    expect(migrated.accent.toARGB32(), old['accent']);
    expect(migrated.secondaryPanel, isNot(migrated.panel));
    expect(migrated.readable, isTrue);
  });
  test('appearance round trip retains named themes and selection', () {
    final palette = BauPalette.presets['ocean']!.copyWith(
      radius: 32,
      shadow: .4,
      mode: BauBackground.gradient,
    );
    final settings = BauAppearance(selected: 'Mare', custom: {'Mare': palette});
    final restored = BauAppearance.fromJson(settings.toJson());
    expect(restored.selected, 'Mare');
    expect(restored.palette.toJson(), palette.toJson());
    expect(
      BauAppearance.fromJson({'selected': 'original'}).palette,
      same(BauPalette.baseline),
    );
  });
  test('rejects invalid colors, opacity, ranges and unknown selections', () {
    final source = BauPalette.presets['forest']!.toJson();
    for (final wrong in [
      {'secondaryPanel': 'invalid'},
      {'background': 0x00223344},
      {'radius': -1},
      {'shadow': 2},
      {'mode': 'unknown'},
      {'radius': double.nan},
    ]) {
      expect(BauPalette.fromJson({...source, ...wrong}), isNull);
    }
    final invalid = BauAppearance.fromJson({
      'selected': 'missing',
      'custom': {
        'original': source,
        'broken': {'radius': -1},
      },
    });
    expect(invalid.selected, 'original');
    expect(invalid.custom, isEmpty);
  });
}

import 'dart:typed_data';

import 'package:baubook/appearance.dart';
import 'package:baubook/appearance_wallpaper.dart';
import 'package:baubook/bau_design.dart';
import 'package:baubook/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';

void main() {
  final source = img.Image(width: 200, height: 300);
  img.fill(source, color: img.ColorRgb8(40, 100, 200));
  final png = img.encodePng(source);
  test('normalizes local photo, rejects invalid and oversized images', () {
    final encoded = prepareBauWallpaper(png)!;
    final photo = BauWallpaper.fromEncoded(encoded)!;
    expect(photo.bytes.length, lessThanOrEqualTo(BauWallpaper.maxBytes));
    expect(img.decodeJpg(photo.bytes), isNotNull);
    expect(prepareBauWallpaper(Uint8List(12)), isNull);
    expect(BauWallpaper.fromEncoded('not a photo'), isNull);
    expect(
      BauWallpaper.fromEncoded(
        List.filled(BauWallpaper.maxEncodedLength + 1, 'A').join(),
      ),
      isNull,
    );
  });
  test(
    'image and motif survive backup round-trip; invalid image keeps colors',
    () {
      final photo = BauWallpaper.fromEncoded(prepareBauWallpaper(png))!;
      final base = BauPalette.presets['ocean']!;
      final theme = base.copyWith(
        mode: BauBackground.image,
        wallpaper: photo,
        wallpaperStrength: .6,
        pattern: BauPattern.paws,
      );
      final restored = BauAppearance.fromJson(
        BauAppearance(selected: 'mare', custom: {'mare': theme}).toJson(),
      );
      expect(restored.palette.wallpaper!.encoded, photo.encoded);
      expect(restored.palette.pattern, BauPattern.paws);
      expect(restored.palette.wallpaperStrength, .6);
      expect(
        BauPalette.contrast(
          BauPalette.ink,
          Color.lerp(theme.background, Colors.black, theme.wallpaperOpacity)!,
        ),
        greaterThanOrEqualTo(4.5),
      );
      final bad = {...theme.toJson(), 'wallpaper': 'invalid'};
      final fallback = BauAppearance.fromJson({
        'selected': 'mare',
        'custom': {'mare': bad},
      });
      expect(fallback.palette.mode, BauBackground.solid);
      expect(fallback.palette.panel, base.panel);
    },
  );
  test('secondary color never changes primary surfaces or Material tint', () {
    final original = BauPalette.presets['ocean']!;
    final changed = original.copyWith(secondaryPanel: const Color(0xffe9f7f6));
    expect(changed.surface(const Color(0xfffbf6ea)), original.panel);
    expect(
      changed.surfaceTint(const Color(0xfff6e2ba)),
      original.surfaceTint(const Color(0xfff6e2ba)),
    );
    expect(changed.surface(const Color(0xffdff2fd)), changed.secondaryPanel);
    expect(
      buildTheme(false, palette: changed).colorScheme.surfaceContainerHighest,
      buildTheme(false, palette: original).colorScheme.surfaceContainerHighest,
    );
    expect(changed.accent, original.accent);
    expect(changed.background, original.background);
  });
  test('original Free pattern and legacy theme migration', () {
    expect(BauPalette.baseline.pattern, BauPattern.original);
    final base = BauPalette.presets['ocean']!;
    final legacy = {...base.toJson(), 'pattern': 'none', 'mode': 'watercolor'}
      ..remove('patternVersion');
    expect(BauPalette.fromJson(legacy)!.pattern, BauPattern.original);
    expect(
      BauPalette.fromJson({...legacy, 'mode': 'solid'})!.pattern,
      BauPattern.none,
    );
    for (final pattern in BauPattern.values) {
      final updated = base.copyWith(pattern: pattern);
      expect(BauPalette.fromJson(updated.toJson())!.pattern, pattern);
    }
  });
  test('dark backgrounds use visible light motifs even with dark accents', () {
    final dark = BauPalette.presets['midnight']!.copyWith(
      mode: BauBackground.solid,
      background: const Color(0xff12192b),
      accent: const Color(0xff263c69),
      pattern: BauPattern.stars,
    );
    final ink = dark.motifInk;
    expect(ink.computeLuminance(), greaterThan(.6));
    expect(ink.a, greaterThan(.1));
    expect(
      BauPalette.contrast(
        dark.backgroundInk,
        Color.lerp(dark.background, ink.withValues(alpha: 1), ink.a)!,
      ),
      greaterThanOrEqualTo(4.5),
    );
    final darkGradient = dark.copyWith(
      background: const Color(0xff444444),
      mode: BauBackground.gradient,
    );
    expect(darkGradient.motifInk.computeLuminance(), greaterThan(.6));
    expect(darkGradient.motifInk.a, greaterThan(0));
    for (final pattern in BauPattern.values.where(
      (p) => p != BauPattern.none,
    )) {
      expect(dark.copyWith(pattern: pattern).motifInk, ink);
    }
  });
  testWidgets('renders all patterns and photo backdrop', (t) async {
    final base = BauPalette.presets['ocean']!;
    expect(BauPattern.values.length, 14);
    for (final pattern in BauPattern.values) {
      final palette = base.copyWith(pattern: pattern);
      await t.pumpWidget(
        MaterialApp(
          theme: buildTheme(false, palette: palette),
          home: const Scaffold(body: BauBackdrop()),
        ),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    }
    final photo = BauWallpaper.fromEncoded(prepareBauWallpaper(png))!;
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(
          false,
          palette: base.copyWith(mode: BauBackground.image, wallpaper: photo),
        ),
        home: const Scaffold(body: BauBackdrop()),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byType(Image), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}

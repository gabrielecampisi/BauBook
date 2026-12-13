import 'package:material_ui/material_ui.dart';

import 'appearance_wallpaper.dart';

/// Palette UI only: no transformation of images, status colours or health data.
enum BauBackground { watercolor, gradient, solid, image }

enum BauPattern {
  original,
  none,
  paws,
  puppies,
  kittens,
  hearts,
  bones,
  stars,
  dots,
  stripes,
  diamonds,
  bubbles,
  leaves,
  waves,
}

@immutable
class BauPalette extends ThemeExtension<BauPalette> {
  const BauPalette({
    required this.background,
    required this.panel,
    required this.accent,
    required this.secondaryPanel,
    this.radius = 26,
    this.shadow = 1,
    this.mode = BauBackground.watercolor,
    this.original = false,
    this.wallpaper,
    this.wallpaperStrength = .85,
    this.pattern = BauPattern.original,
  });
  final Color background, panel, secondaryPanel, accent;
  final double radius, shadow;
  final BauBackground mode;
  final bool original;
  final BauWallpaper? wallpaper;
  final double wallpaperStrength;
  final BauPattern pattern;
  static const baseline = BauPalette(
    background: Color(0xff9ad8fb),
    panel: Color(0xfffbf6ea),
    accent: Color(0xff176abb),
    secondaryPanel: Color(0xffdff2fd),

    original: true,
  );
  static const presets = <String, BauPalette>{
    'original': baseline,
    'forest': BauPalette(
      background: Color(0xffd5e7ce),
      panel: Color(0xfff9f8e9),
      accent: Color(0xff315e3b),
      secondaryPanel: Color(0xffc3ddc3),
      mode: BauBackground.watercolor,
      pattern: BauPattern.leaves,
      radius: 24,
      shadow: .75,
    ),
    'ocean': BauPalette(
      background: Color(0xffc9e9ee),
      panel: Color(0xfff4fbfa),
      accent: Color(0xff145b70),
      secondaryPanel: Color(0xffb7dfe8),
      mode: BauBackground.gradient,
      pattern: BauPattern.waves,
      radius: 28,
      shadow: .65,
    ),
    'sunset': BauPalette(
      background: Color(0xfff8d4bd),
      panel: Color(0xfffff8ec),
      accent: Color(0xff893b23),
      secondaryPanel: Color(0xffefc8b2),
      mode: BauBackground.watercolor,
      pattern: BauPattern.puppies,
      radius: 30,
      shadow: .8,
    ),
    'lavender': BauPalette(
      background: Color(0xffe0d4f3),
      panel: Color(0xfffbf6ff),
      accent: Color(0xff59367c),
      secondaryPanel: Color(0xffd7c4ed),
      mode: BauBackground.gradient,
      pattern: BauPattern.kittens,
      radius: 30,
      shadow: .65,
    ),
    'sand': BauPalette(
      background: Color(0xffe8d8bd),
      panel: Color(0xfffffbef),
      accent: Color(0xff634725),
      secondaryPanel: Color(0xffe7cd9f),
      mode: BauBackground.solid,
      pattern: BauPattern.paws,
      radius: 20,
      shadow: .4,
    ),
    'midnight': BauPalette(
      background: Color(0xffc5d1e3),
      panel: Color(0xfff2f5fc),
      accent: Color(0xff263c69),
      secondaryPanel: Color(0xffb7c9e9),
      mode: BauBackground.gradient,
      pattern: BauPattern.stars,
      radius: 22,
      shadow: .85,
    ),
  };
  static const ink = Color(0xff542719);
  static double contrast(Color a, Color b) {
    final x = a.computeLuminance(), y = b.computeLuminance();
    return (x > y ? x + .05 : y + .05) / (x > y ? y + .05 : x + .05);
  }

  /// Preserve the established brown where readable, otherwise choose the
  /// higher-contrast neutral. No light-only restrictions on custom colors.
  static Color foregroundFor(Color surface, {Color preferred = ink}) {
    if (contrast(preferred, surface) >= 4.5) return preferred;
    return contrast(Colors.white, surface) >= contrast(Colors.black, surface)
        ? Colors.white
        : Colors.black;
  }

  Color get backgroundInk => original ? ink : foregroundFor(background);
  Color get panelInk => original ? ink : foregroundFor(panel);
  Color get secondaryInk => original ? ink : foregroundFor(secondaryPanel);
  Color get accentInk =>
      original ? Colors.white : foregroundFor(accent, preferred: Colors.white);
  Color accentOn(Color surface) =>
      original ? accent : foregroundFor(surface, preferred: accent);

  // Keep all points of a gradient readable with the same foreground.
  static Color safeBlend(
    Color base,
    Color target,
    double strength,
    Color foreground, {
    double minimumContrast = 4.5,
  }) {
    for (var i = 100; i >= 0; i--) {
      final candidate = Color.lerp(base, target, strength * i / 100)!;
      if (contrast(foreground, candidate) >= minimumContrast) return candidate;
    }
    return base;
  }

  // Reserve a little contrast for the overlaid motif before lightening
  // a dark watercolor/gradient; Free keeps its historical painting.
  Color backdropBlend(Color target, double strength) {
    final available = contrast(backgroundInk, background);
    final minimum = pattern == BauPattern.none
        ? 4.5
        : (available < 5.5 ? available : 5.5);
    return safeBlend(
      background,
      target,
      strength,
      backgroundInk,
      minimumContrast: minimum,
    );
  }

  bool get readable =>
      (mode != BauBackground.image || wallpaper != null) &&
      [background, panel, secondaryPanel, accent].every((c) => c.a == 1);
  static BauPalette of(BuildContext context) =>
      Theme.of(context).extension<BauPalette>() ?? baseline;
  Color get seam => Color.lerp(panel, accent, .45)!;
  Color get accentEnd => original
      ? Color.lerp(accent, Colors.black, .12)!
      : safeBlend(accent, Colors.black, .12, accentInk);

  /// Bound image opacity against the worst possible pixel for the chosen ink.
  double get wallpaperOpacity {
    for (var step = 65; step > 0; step--) {
      final opacity = step / 100;
      final worst =
          backgroundInk.computeLuminance() > background.computeLuminance()
          ? Colors.white
          : Colors.black;
      final baseContrast = contrast(backgroundInk, background);
      final target = pattern == BauPattern.none
          ? 4.5
          : (baseContrast < 5.5 ? baseContrast : 5.5);
      if (contrast(backgroundInk, Color.lerp(background, worst, opacity)!) >=
          target) {
        return opacity * wallpaperStrength;
      }
    }
    return 0;
  }

  /// Motifs follow the backdrop, not the button color alone. On dark
  /// backgrounds use a pastel tint, on light ones a subtle darker tint.
  Color get motifInk {
    final foreground = backgroundInk;
    final darkBackdrop = background.computeLuminance() < .18;
    final darkText =
        foreground.computeLuminance() < background.computeLuminance();
    final tint = darkBackdrop
        ? Color.lerp(accent, Colors.white, .78)!
        : (accent.computeLuminance() < background.computeLuminance()
              ? accent
              : Color.lerp(accent, Colors.black, .55)!);
    final worst = switch (mode) {
      BauBackground.image => Color.lerp(
        background,
        darkText ? Colors.black : Colors.white,
        wallpaperOpacity,
      )!,
      BauBackground.gradient =>
        darkText ? background : backdropBlend(Colors.white, .35),
      BauBackground.watercolor =>
        darkText
            ? backdropBlend(accent, .30)
            : backdropBlend(Colors.white, .15),
      BauBackground.solid => background,
    };
    // Use a light motif even with a dark accent; reduce opacity rather than
    // flipping it back to dark when text contrast is tight.
    for (var step = darkBackdrop ? 22 : 14; step >= 1; step--) {
      final opacity = step / 100;
      if (contrast(foreground, Color.lerp(worst, tint, opacity)!) >= 4.5 &&
          contrast(foreground, Color.lerp(background, tint, opacity)!) >= 4.5) {
        return tint.withValues(alpha: opacity);
      }
    }
    return tint.withValues(alpha: 0);
  }

  /// Decorative surfaces follow the selected palette. Semantic colours must
  /// be passed unchanged (e.g. warning badges, sex indicators and QR codes).
  // Original decorative cool colours (celeste/turquoise) are a separate
  // surface role from the beige/cream panels. Classify the original colour,
  // never the current theme colour: the role persists across palette changes.
  static bool isSecondarySurface(Color legacy) =>
      legacy.b > legacy.r + .015 || legacy.g > legacy.r + .025;
  Color surface(Color legacy) => original || legacy.a == 0
      ? legacy
      : (isSecondarySurface(legacy) ? secondaryPanel : panel).withValues(
          alpha: legacy.a,
        );
  Color surfaceTint(Color legacy) => original
      ? legacy
      : (isSecondarySurface(legacy)
            ? secondaryPanel
            : Color.lerp(panel, accent, .09)!);
  Color outline(Color legacy) => original ? legacy : seam;
  Color surfaceOutline(Color background, Color legacy) => original
      ? legacy
      : Color.lerp(
          isSecondarySurface(background) ? secondaryPanel : panel,
          accent,
          .45,
        )!;
  Color action(Color legacy) => original ? legacy : accent;
  LinearGradient surfaceGradient(LinearGradient legacy) => original
      ? legacy
      : LinearGradient(
          begin: legacy.begin,
          end: legacy.end,
          colors: [panel, Color.lerp(panel, accent, .07)!],
        );
  LinearGradient actionGradient(LinearGradient legacy) => original
      ? legacy
      : LinearGradient(
          begin: legacy.begin,
          end: legacy.end,
          colors: [accent, accentEnd],
        );

  double corner(double current) =>
      original ? current : (current * radius / 26).clamp(8, 40).toDouble();
  List<BoxShadow> shadows(List<BoxShadow> existing) => original
      ? existing
      : [
          for (final s in existing)
            BoxShadow(
              color: s.color.withValues(alpha: s.color.a * shadow),
              blurRadius: s.blurRadius,
              offset: s.offset,
              spreadRadius: s.spreadRadius,
            ),
        ];
  @override
  BauPalette copyWith({
    Color? background,
    Color? panel,
    Color? accent,
    Color? secondaryPanel,
    double? radius,
    double? shadow,
    BauBackground? mode,
    bool? original,
    BauWallpaper? wallpaper,
    double? wallpaperStrength,
    BauPattern? pattern,
  }) => BauPalette(
    background: background ?? this.background,
    panel: panel ?? this.panel,
    accent: accent ?? this.accent,
    secondaryPanel: secondaryPanel ?? this.secondaryPanel,
    radius: radius ?? this.radius,
    shadow: shadow ?? this.shadow,
    mode: mode ?? this.mode,
    original: original ?? this.original,
    wallpaper: (mode ?? this.mode) == BauBackground.image
        ? (wallpaper ?? this.wallpaper)
        : null,
    wallpaperStrength: wallpaperStrength ?? this.wallpaperStrength,
    pattern: pattern ?? this.pattern,
  );
  @override
  BauPalette lerp(covariant BauPalette? other, double t) =>
      t < .5 ? this : (other ?? this);
  Map<String, dynamic> toJson() => {
    'background': background.toARGB32(),
    'panel': panel.toARGB32(),
    'accent': accent.toARGB32(),
    'secondaryPanel': secondaryPanel.toARGB32(),
    'radius': radius,
    'shadow': shadow,
    'mode': mode.name,
    'pattern': pattern.name,
    'patternVersion': 2,
    if (mode == BauBackground.image && wallpaper != null) ...{
      'wallpaper': wallpaper!.encoded,
      'wallpaperStrength': wallpaperStrength,
    },
  };
  static BauPalette? fromJson(Object? raw) {
    if (raw is! Map) return null;
    Color? color(String k) {
      final v = raw[k];
      return v is int && v >= 0xff000000 && v <= 0xffffffff ? Color(v) : null;
    }

    final bg = color('background'),
        panel = color('panel'),
        accent = color('accent');
    final radius = raw['radius'], shadow = raw['shadow'];
    final mode = BauBackground.values
        .where((m) => m.name == raw['mode'])
        .firstOrNull;
    if (bg == null ||
        panel == null ||
        accent == null ||
        radius is! num ||
        !radius.isFinite ||
        radius < 12 ||
        radius > 36 ||
        shadow is! num ||
        !shadow.isFinite ||
        shadow < 0 ||
        shadow > 1 ||
        mode == null) {
      return null;
    }
    // Migrate existing saved themes, backups and shared codes. Invalid new
    // fields are rejected, missing fields derive sensible defaults.
    final suppliedSecondary = color('secondaryPanel');
    if (raw.containsKey('secondaryPanel') && suppliedSecondary == null) {
      return null;
    }
    Color migratedSecondary() {
      for (final candidate in [
        Color.lerp(panel, bg, .65)!,
        Color.lerp(panel, accent, .10)!,
        Color.lerp(panel, Colors.white, .4)!,
        panel,
      ]) {
        if (contrast(ink, candidate) >= 5 &&
            contrast(candidate, accent) >= 4.5) {
          return candidate;
        }
      }
      return panel;
    }

    final wallpaper = mode == BauBackground.image
        ? BauWallpaper.fromEncoded(raw['wallpaper'])
        : null;
    final strength = raw['wallpaperStrength'] ?? .85;
    if (mode == BauBackground.image &&
        (wallpaper == null ||
            strength is! num ||
            !strength.isFinite ||
            strength < 0 ||
            strength > 1)) {
      return null;
    }
    // Legacy watercolor "none" meant the original paws and heart, not
    // an empty backdrop. Preserve the appearance of previously saved themes.
    final legacyOriginal =
        raw['patternVersion'] == null &&
        (raw['pattern'] == null || raw['pattern'] == 'none') &&
        mode == BauBackground.watercolor;
    final pattern = legacyOriginal
        ? BauPattern.original
        : BauPattern.values
                  .where((p) => p.name == raw['pattern'])
                  .firstOrNull ??
              (mode == BauBackground.watercolor
                  ? BauPattern.original
                  : BauPattern.none);
    final value = BauPalette(
      background: bg,
      panel: panel,
      accent: accent,
      secondaryPanel: suppliedSecondary ?? migratedSecondary(),
      radius: radius.toDouble(),
      shadow: shadow.toDouble(),
      mode: mode,
      pattern: pattern,
      wallpaper: wallpaper,
      wallpaperStrength: mode == BauBackground.image
          ? (strength as num).toDouble()
          : .85,
    );
    return value.readable ? value : null;
  }
}

/// Appearance preferences are not an entitlement. Bounded, validated backup data.
@immutable
class BauAppearance {
  const BauAppearance({this.selected = 'original', this.custom = const {}});
  final String selected;
  final Map<String, BauPalette> custom;
  static const maxWallpaperBytes = 900 * 1024;
  int get wallpaperBytes =>
      custom.values.fold(0, (sum, p) => sum + (p.wallpaper?.bytes.length ?? 0));
  bool get withinWallpaperBudget => wallpaperBytes <= maxWallpaperBytes;
  BauPalette get palette =>
      BauPalette.presets[selected] ?? custom[selected] ?? BauPalette.baseline;
  Map<String, dynamic> toJson() => {
    'selected': selected,
    'custom': {for (final e in custom.entries) e.key: e.value.toJson()},
  };
  static BauAppearance fromJson(Object? raw) {
    if (raw is! Map) return const BauAppearance();
    final custom = <String, BauPalette>{};
    final entries = raw['custom'];
    var wallpaperBytes = 0;
    if (entries is Map) {
      for (final e in entries.entries.take(30)) {
        final name = e.key;
        var palette = BauPalette.fromJson(e.value);
        // A damaged/oversized wallpaper must not erase the colour theme.
        if (palette == null && e.value is Map && e.value['mode'] == 'image') {
          palette = BauPalette.fromJson({...e.value as Map, 'mode': 'solid'});
        }
        if (name is String && validName(name) && palette != null) {
          final bytes = palette.wallpaper?.bytes.length ?? 0;
          if (wallpaperBytes + bytes > maxWallpaperBytes) {
            palette = palette.copyWith(mode: BauBackground.solid);
          } else {
            wallpaperBytes += bytes;
          }
          custom[name] = palette;
        }
      }
    }
    final selected = raw['selected'];
    return BauAppearance(
      selected:
          selected is String &&
              (BauPalette.presets.containsKey(selected) ||
                  custom.containsKey(selected))
          ? selected
          : 'original',
      custom: Map.unmodifiable(custom),
    );
  }

  static bool validName(String name) =>
      name.trim() == name &&
      name.isNotEmpty &&
      name.length <= 40 &&
      !BauPalette.presets.containsKey(name) &&
      !name.contains(RegExp(r'[\x00-\x1f\x7f]'));
}

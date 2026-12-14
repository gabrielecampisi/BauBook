import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'l10n.dart';
import 'appearance.dart';

/// Riserva la barra di stato una sola volta, prima del Navigator: anche le
/// testate disegnate a mano e le route edge-to-edge restano sotto di essa.
class BauStatusBarSafeArea extends StatelessWidget {
  const BauStatusBarSafeArea({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final view = View.of(context);
    final top = math.max(
      math.max(media.padding.top, media.viewPadding.top),
      view.viewPadding.top / view.devicePixelRatio,
    );
    return Padding(
      padding: EdgeInsets.only(top: top),
      child: ClipRect(
        child: MediaQuery(
          // Non sommare lo stesso inset nelle SafeArea e AppBar delle route.
          data: media.copyWith(
            padding: media.padding.copyWith(top: 0),
            viewPadding: media.viewPadding.copyWith(top: 0),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Opt-in palette sampled from the approved Home. No global theme overrides.
abstract final class BauDesign {
  static const sky = Color(0xff9ad8fb);
  static const cream = Color(0xfffbf6ea);
  static const paper = Color(0xfffefcf5);
  static const shell = Color(0xfffbf1dd);
  static const ink = Color(0xff542719);
  static const brown = Color(0xff6b3410);
  static const action = Color(0xff176abb);
  static const stitch = Color(0xffd0985e);
  static const gap = 12.0;
  static const radius = 20.0;
  static const target = 48.0;
  static const maxWidth = 540.0;
  static const shadow = BoxShadow(
    color: Color(0x22000000),
    blurRadius: 8,
    offset: Offset(0, 3),
  );
  static const title = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    height: 1.2,
  );
  static const body = TextStyle(fontSize: 16, height: 1.35);
  static double inset(double width) => width < 390
      ? 12
      : width < 430
      ? 16
      : 20;
}

/// Provides the actual surface foreground to inherited text and controls.
class BauSurfaceInk extends StatelessWidget {
  const BauSurfaceInk({super.key, required this.surface, required this.child});
  final Color surface;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = BauPalette.of(context);
    if (palette.original) return child;
    final ink = BauPalette.foregroundFor(surface);
    final action = palette.accentOn(surface);
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        colorScheme: theme.colorScheme.copyWith(
          onSurface: ink,
          onSurfaceVariant: ink,
          primary: action,
          onPrimary: BauPalette.foregroundFor(action, preferred: Colors.white),
        ),
        inputDecorationTheme: theme.inputDecorationTheme.copyWith(
          fillColor: BauPalette.safeBlend(surface, Colors.white, .12, ink),
          hintStyle: theme.inputDecorationTheme.hintStyle?.copyWith(color: ink),
          labelStyle: theme.inputDecorationTheme.labelStyle?.copyWith(
            color: ink,
          ),
          floatingLabelStyle: theme.inputDecorationTheme.floatingLabelStyle
              ?.copyWith(color: action),
          prefixIconColor: ink,
          suffixIconColor: ink,
        ),
        listTileTheme: theme.listTileTheme.copyWith(
          titleTextStyle: theme.listTileTheme.titleTextStyle?.copyWith(
            color: ink,
          ),
          subtitleTextStyle: theme.listTileTheme.subtitleTextStyle?.copyWith(
            color: ink,
          ),
          iconColor: action,
        ),
        textTheme: theme.textTheme.apply(bodyColor: ink, displayColor: ink),
        iconTheme: theme.iconTheme.copyWith(color: ink),
        hintColor: ink,
        textButtonTheme: TextButtonThemeData(
          style: theme.textButtonTheme.style?.copyWith(
            foregroundColor: WidgetStatePropertyAll(action),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: theme.outlinedButtonTheme.style?.copyWith(
            foregroundColor: WidgetStatePropertyAll(ink),
          ),
        ),
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: ink),
        child: IconTheme.merge(
          data: IconThemeData(color: ink),
          child: child,
        ),
      ),
    );
  }
}

/// Pannello chiaro con bordo bianco e cucitura tratteggiata, come nel template.
class BauPanel extends StatelessWidget {
  const BauPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.margin,
    this.color = BauDesign.cream,
    this.stitch = BauDesign.stitch,
    this.radius = 26,
    this.shadow = true,
    this.semanticColor = false,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final Color color;
  final Color stitch;
  final double radius;
  final bool shadow;

  /// Only true for a colour that conveys functional status.
  final bool semanticColor;

  @override
  Widget build(BuildContext context) {
    final palette = BauPalette.of(context);
    final corner = palette.corner(radius);
    final surface = semanticColor ? color : palette.surface(color);
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(corner),
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: shadow ? palette.shadows(const [BauDesign.shadow]) : null,
      ),
      child: CustomPaint(
        painter: BauStitchPainter(
          radius: corner - 2,
          color: semanticColor ? stitch : palette.surfaceOutline(color, stitch),
        ),
        child: Padding(
          padding: padding,
          child: BauSurfaceInk(surface: surface, child: child),
        ),
      ),
    );
  }
}

/// Cucitura tratteggiata interna a un pannello arrotondato.
class BauStitchPainter extends CustomPainter {
  const BauStitchPainter({
    this.color = BauDesign.stitch,
    this.radius = 22,
    this.inset = 6,
  });
  final Color color;
  final double radius;
  final double inset;

  /// [radius] is the radius of the painter's outer boundary, before the
  /// stitch inset is applied. Clamp to the actual dimensions first.
  static RRect? boundsFor(
    Rect outer, {
    required double radius,
    required double inset,
  }) {
    final rect = outer.deflate(inset);
    if (rect.width <= 4 || rect.height <= 4) return null;
    final stitchRadius = math.max(
      0.0,
      math.min(radius, outer.shortestSide / 2) - inset,
    );
    return RRect.fromRectAndRadius(rect, Radius.circular(stitchRadius));
  }

  RRect? stitchBounds(Size size) =>
      boundsFor(Offset.zero & size, radius: radius, inset: inset);

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = stitchBounds(size);
    if (bounds == null) return;
    final path = Path()..addRRect(bounds);
    final paint = Paint()
      ..color = color.withValues(alpha: .85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (final metric in path.computeMetrics()) {
      for (double d = 0; d < metric.length; d += 8) {
        canvas.drawPath(metric.extractPath(d, d + 4.5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant BauStitchPainter old) =>
      old.color != color || old.radius != radius || old.inset != inset;
}

/// Pilot only. The caller supplies localized text and the approved portrait.
/// The tail meets the portrait at mouth height without covering its details.
class MuffinSpeechBubble extends StatelessWidget {
  const MuffinSpeechBubble({
    super.key,
    required this.greeting,
    required this.message,
    required this.portrait,
  });
  final String greeting, message;
  final ImageProvider portrait;
  @override
  Widget build(BuildContext context) => Center(
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: BauDesign.maxWidth),
      child: LayoutBuilder(
        builder: (context, box) {
          final side = box.maxWidth < 390 ? 146.0 : 164.0;
          return Padding(
            padding: EdgeInsets.symmetric(
              horizontal: BauDesign.inset(box.maxWidth),
              vertical: 8,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: CustomPaint(
                    painter: _Bubble(BauPalette.of(context)),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 14, 20, 14),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            greeting,
                            style: BauDesign.title.copyWith(
                              color: BauPalette.of(context).panelInk,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            message,
                            style: BauDesign.body.copyWith(
                              fontSize: 15,
                              color: BauPalette.of(context).panelInk,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Image(
                  image: portrait,
                  width: side,
                  height: side,
                  fit: BoxFit.contain,
                  excludeFromSemantics: true,
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
}

/// Sfondo acquerello condiviso da tutte le pagine: cielo azzurro, macchie
/// morbide, impronte sparse e onda in basso.
class BauBackdrop extends StatelessWidget {
  const BauBackdrop({super.key});
  @override
  Widget build(BuildContext context) {
    final palette = BauPalette.of(context);
    final image = palette.wallpaper;
    if (!palette.original &&
        palette.mode == BauBackground.image &&
        image != null) {
      return Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: palette.background),
          Opacity(
            opacity: palette.wallpaperOpacity,
            child: Image.memory(
              image.bytes,
              fit: BoxFit.cover,
              excludeFromSemantics: true,
              gaplessPlayback: false,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
          if (palette.pattern != BauPattern.none)
            CustomPaint(painter: BauPatternPainter(palette)),
        ],
      );
    }
    return CustomPaint(
      painter: BauBackdropPainter(palette),
      foregroundPainter:
          palette.pattern == BauPattern.none ||
              (palette.pattern == BauPattern.original &&
                  (palette.original ||
                      palette.mode == BauBackground.watercolor))
          ? null
          : BauPatternPainter(palette),
      child: const SizedBox.expand(),
    );
  }
}

class BauBackdropPainter extends CustomPainter {
  const BauBackdropPainter([this.palette = BauPalette.baseline]);
  final BauPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final w = size.width;
    final h = size.height;

    if (!palette.original && palette.mode != BauBackground.watercolor) {
      final paint = Paint()..color = palette.background;
      if (palette.mode == BauBackground.gradient) {
        paint.shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            palette.background,
            palette.backdropBlend(Colors.white, .35),
          ],
        ).createShader(rect);
      }
      canvas.drawRect(rect, paint);
      return;
    }
    Color themed(Color original, double blend) => palette.original
        ? original
        : palette.backdropBlend(
            blend < 0 ? palette.accent : Colors.white,
            blend.abs(),
          );
    // Cielo acquerello: base quasi uniforme con macchie morbide.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            themed(const Color(0xff93d4fb), 0),
            themed(const Color(0xffa6ddfb), .15),
            themed(const Color(0xffa5dcfa), .12),
          ],
        ).createShader(rect),
    );

    void wash(Offset c, double rx, double ry, Color color) {
      canvas.drawOval(
        Rect.fromCenter(center: c, width: rx * 2, height: ry * 2),
        Paint()
          ..color = color
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 26),
      );
    }

    final lightWash = Colors.white.withValues(alpha: .16);
    final deepWash = themed(
      const Color(0xff6fbde9),
      -.30,
    ).withValues(alpha: .13);
    wash(Offset(w * .18, h * .05), w * .30, h * .05, lightWash);
    wash(Offset(w * .78, h * .11), w * .26, h * .04, lightWash);
    wash(Offset(w * .62, h * .22), w * .20, h * .05, lightWash);
    wash(Offset(w * .05, h * .32), w * .16, h * .05, deepWash);
    wash(Offset(w * .96, h * .30), w * .18, h * .05, deepWash);
    wash(Offset(w * .30, h * .44), w * .18, h * .05, lightWash);
    wash(Offset(w * .88, h * .47), w * .14, h * .04, deepWash);
    wash(Offset(w * .52, h * .55), w * .30, h * .04, lightWash);
    wash(Offset(w * .20, h * .78), w * .22, h * .04, deepWash);
    wash(Offset(w * .74, h * .64), w * .16, h * .04, lightWash);
    wash(Offset(w * .45, h * .72), w * .25, h * .04, lightWash);

    // Onda più scura in fondo, con bordo chiaro come nel template.
    final wave = Path()
      ..moveTo(0, h * .902)
      ..cubicTo(w * .22, h * .862, w * .40, h * .936, w * .60, h * .921)
      ..cubicTo(w * .80, h * .906, w * .90, h * .872, w, h * .889)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      wave,
      Paint()..color = themed(const Color(0xff7fc4f0), -.12),
    );
    final crest = Path()
      ..moveTo(0, h * .902)
      ..cubicTo(w * .22, h * .862, w * .40, h * .936, w * .60, h * .921)
      ..cubicTo(w * .80, h * .906, w * .90, h * .872, w, h * .889);
    canvas.drawPath(
      crest,
      Paint()
        ..color = themed(const Color(0xffbdeafa), .38).withValues(alpha: .8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );

    if (palette.pattern == BauPattern.original) {
      _paintOriginalPattern(
        canvas,
        size,
        palette,
        subtleInk: palette.original ? null : palette.motifInk,
      );
    }
  }

  @override
  bool shouldRepaint(covariant BauBackdropPainter oldDelegate) =>
      oldDelegate.palette != palette;
}

// Original Free motif: keep its exact positions, scale and colors.
void _paintOriginalPattern(
  Canvas canvas,
  Size size,
  BauPalette palette, {
  Color? subtleInk,
}) {
  final w = size.width, h = size.height;
  // Impronte azzurre sparse, alcune inclinate.
  final pawColor =
      subtleInk ??
      (palette.original
              ? const Color(0xff3f97d3)
              : Color.lerp(palette.background, palette.accent, .65)!)
          .withValues(alpha: .40);
  _paintPaw(canvas, Offset(w * .06, h * .20), .95, pawColor, -.35);
  _paintPaw(canvas, Offset(w * .92, h * .075), .75, pawColor, .30);
  _paintPaw(canvas, Offset(w * .97, h * .165), .60, pawColor, -.45);
  _paintPaw(canvas, Offset(w * .10, h * .845), .80, pawColor, .25);
  _paintPaw(canvas, Offset(w * .27, h * .885), .65, pawColor, -.40);
  _paintPaw(canvas, Offset(w * .55, h * .855), .70, pawColor, .35);
  _paintPaw(canvas, Offset(w * .73, h * .905), .75, pawColor, -.20);

  // Cuore disegnato a tratto, in tinta sabbia.
  _paintHeart(
    canvas,
    Offset(w * .37, h * .915),
    29,
    subtleInk ?? const Color(0xffc9b28c).withValues(alpha: .85),
  );
}

/// Procedural low-contrast motifs, independent of the background and images.
class BauPatternPainter extends CustomPainter {
  const BauPatternPainter(this.palette);
  final BauPalette palette;
  @override
  void paint(Canvas canvas, Size size) {
    if (palette.pattern == BauPattern.none || size.isEmpty) return;
    final ink = palette.motifInk;
    if (palette.pattern == BauPattern.original) {
      _paintOriginalPattern(canvas, size, palette, subtleInk: ink);
      return;
    }
    final fill = Paint()..color = ink;
    final stroke = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round;
    final spacing = math.max(67.0, math.sqrt(size.width * size.height / 500));
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    if (palette.pattern == BauPattern.stripes) {
      for (var x = -size.height; x < size.width; x += spacing * .42) {
        canvas.drawLine(
          Offset(x, size.height),
          Offset(x + size.height, 0),
          stroke,
        );
      }
      canvas.restore();
      return;
    }
    var row = 0;
    for (var y = spacing / 2; y < size.height + 20; y += spacing, row++) {
      for (
        var x = spacing / 2 + (row.isOdd ? spacing / 2 : 0);
        x < size.width + 20;
        x += spacing
      ) {
        canvas.save();
        canvas.translate(x, y);
        switch (palette.pattern) {
          case BauPattern.paws:
            _paintPaw(canvas, Offset.zero, .65, ink, row.isOdd ? .25 : -.25);
          case BauPattern.puppies:
            _paintPetFace(canvas, fill, stroke, cat: false);
          case BauPattern.kittens:
            _paintPetFace(canvas, fill, stroke, cat: true);
          case BauPattern.hearts:
            _paintHeart(canvas, Offset.zero, 10, ink);
          case BauPattern.bones:
            canvas.rotate(row.isOdd ? .45 : -.45);
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                const Rect.fromLTWH(-12, -3, 24, 6),
                const Radius.circular(3),
              ),
              fill,
            );
            for (final side in [-1, 1]) {
              for (final dy in [-4.0, 4.0]) {
                canvas.drawCircle(Offset(side * 12.0, dy), 4.8, fill);
              }
            }
          case BauPattern.stars:
            final star = Path();
            for (var i = 0; i < 10; i++) {
              final angle = -math.pi / 2 + i * math.pi / 5;
              final r = i.isEven ? 12.0 : 5.1;
              final p = Offset(math.cos(angle) * r, math.sin(angle) * r);
              if (i == 0) {
                star.moveTo(p.dx, p.dy);
              } else {
                star.lineTo(p.dx, p.dy);
              }
            }
            canvas.drawPath(star..close(), fill);
          case BauPattern.dots:
            canvas.drawCircle(Offset.zero, 5, fill);
            canvas.drawCircle(const Offset(13, 12), 2.4, fill);
          case BauPattern.diamonds:
            canvas.drawPath(
              Path()
                ..moveTo(0, -13)
                ..lineTo(10, 0)
                ..lineTo(0, 13)
                ..lineTo(-10, 0)
                ..close(),
              stroke,
            );
          case BauPattern.bubbles:
            canvas.drawCircle(Offset.zero, 10, stroke);
            canvas.drawCircle(const Offset(12, -10), 4.4, stroke);
            canvas.drawCircle(const Offset(-10, 12), 3.2, stroke);
          case BauPattern.leaves:
            canvas.rotate(row.isOdd ? .55 : -.55);
            canvas.drawPath(
              Path()
                ..moveTo(0, 13)
                ..quadraticBezierTo(-17, -5, 0, -15)
                ..quadraticBezierTo(17, -5, 0, 13)
                ..close(),
              stroke,
            );
            canvas.drawLine(const Offset(0, -11), const Offset(0, 13), stroke);
          case BauPattern.waves:
            for (final dy in [-4.0, 5.0]) {
              canvas.drawPath(
                Path()
                  ..moveTo(-19, dy)
                  ..quadraticBezierTo(-9, dy - 9, 0, dy)
                  ..quadraticBezierTo(9, dy + 9, 19, dy),
                stroke,
              );
            }
          case BauPattern.original:
          case BauPattern.none:
          case BauPattern.stripes:
            break;
        }
        canvas.restore();
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(BauPatternPainter oldDelegate) =>
      oldDelegate.palette != palette;
}

// Small, original line-art faces: floppy puppy ears vs pointed kitten
// ears and whiskers. Their ink is derived from the same contrast-safe palette.
void _paintPetFace(
  Canvas canvas,
  Paint fill,
  Paint stroke, {
  required bool cat,
}) {
  if (cat) {
    final head = Path()
      ..moveTo(-13, -3)
      ..lineTo(-13, -16)
      ..quadraticBezierTo(-12, -18, -10, -16)
      ..lineTo(-5, -10)
      ..quadraticBezierTo(0, -12, 5, -10)
      ..lineTo(10, -16)
      ..quadraticBezierTo(12, -18, 13, -16)
      ..lineTo(13, -3)
      ..cubicTo(19, 12, -19, 12, -13, -3)
      ..close();
    canvas.drawPath(head, stroke);
    for (final side in [-1.0, 1.0]) {
      for (final y in [1.0, 5.0]) {
        canvas.drawLine(Offset(side * 11, y), Offset(side * 19, y - 1), stroke);
      }
    }
  } else {
    canvas.drawOval(const Rect.fromLTRB(-12, -13, 12, 13), stroke);
    for (final side in [-1.0, 1.0]) {
      final ear = Path()
        ..moveTo(side * 7, -10)
        ..cubicTo(side * 15, -16, side * 21, -7, side * 17, 5)
        ..quadraticBezierTo(side * 14, 11, side * 11, 4);
      canvas.drawPath(ear, stroke);
    }
    canvas.drawOval(const Rect.fromLTRB(-7, 0, 7, 9), stroke);
  }
  for (final x in [-5.0, 5.0]) {
    canvas.drawCircle(Offset(x, -3), 1.6, fill);
  }
  canvas.drawOval(const Rect.fromLTRB(-2.6, 0, 2.6, 3), fill);
  canvas.drawPath(
    Path()
      ..moveTo(0, 3)
      ..quadraticBezierTo(-2, 7, -4, 5)
      ..moveTo(0, 3)
      ..quadraticBezierTo(2, 7, 4, 5),
    stroke,
  );
}

void _paintHeart(Canvas canvas, Offset c, double s, Color color) {
  final paint = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3
    ..strokeCap = StrokeCap.round;
  final path = Path()
    ..moveTo(c.dx, c.dy + s * .75)
    ..cubicTo(
      c.dx - s * 1.6,
      c.dy - s * .2,
      c.dx - s * .8,
      c.dy - s * 1.1,
      c.dx,
      c.dy - s * .45,
    )
    ..cubicTo(
      c.dx + s * .8,
      c.dy - s * 1.1,
      c.dx + s * 1.6,
      c.dy - s * .2,
      c.dx,
      c.dy + s * .75,
    );
  canvas.drawPath(path, paint);
}

void _paintPaw(
  Canvas canvas,
  Offset center,
  double scale,
  Color color, [
  double rotation = 0,
]) {
  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.rotate(rotation);
  final fill = Paint()..color = color;
  final pads = [
    Offset(-10, -10),
    Offset(-4, -17),
    Offset(4, -17),
    Offset(10, -10),
  ];
  for (final p in pads) {
    canvas.drawOval(
      Rect.fromCenter(center: p * scale, width: 8 * scale, height: 10 * scale),
      fill,
    );
  }
  final main = Path()
    ..moveTo(-12 * scale, 6 * scale)
    ..quadraticBezierTo(-12 * scale, -3 * scale, -5 * scale, -5 * scale)
    ..quadraticBezierTo(0, -8 * scale, 5 * scale, -5 * scale)
    ..quadraticBezierTo(13 * scale, -3 * scale, 12 * scale, 6 * scale)
    ..quadraticBezierTo(10 * scale, 14 * scale, 0, 10 * scale)
    ..quadraticBezierTo(-10 * scale, 14 * scale, -12 * scale, 6 * scale)
    ..close();
  canvas.drawPath(main, fill);
  canvas.restore();
}

class _Bubble extends CustomPainter {
  const _Bubble(this.palette);
  final BauPalette palette;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(0, 0, size.width - 14, size.height);
    final y = rect.center.dy;
    final shape = Path.combine(
      PathOperation.union,
      Path()..addRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(BauDesign.radius)),
      ),
      Path()
        ..moveTo(rect.right - 2, y - 9)
        ..lineTo(size.width, y + 3)
        ..lineTo(rect.right - 2, y + 9)
        ..close(),
    );
    canvas.drawShadow(
      shape,
      palette.shadows(const [BauDesign.shadow]).first.color,
      3,
      false,
    );
    canvas.drawPath(shape, Paint()..color = palette.panel);
    final thread = Paint()
      ..color = palette.outline(BauDesign.stitch)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final seamBounds = BauStitchPainter.boundsFor(
      rect,
      radius: BauDesign.radius,
      inset: 5,
    );
    if (seamBounds == null) return;
    final seam = Path()..addRRect(seamBounds);
    for (final line in seam.computeMetrics()) {
      for (double d = 0; d < line.length; d += 7) {
        canvas.drawPath(line.extractPath(d, d + 4), thread);
      }
    }
  }

  @override
  bool shouldRepaint(_Bubble oldDelegate) => oldDelegate.palette != palette;
}

/// Titolo "a pillola" con zampe, identico in tutte le AppBar dell'app.
class BauTitle extends StatelessWidget {
  const BauTitle(
    this.text, {
    super.key,
    this.paws = true,
    this.dropdown = false,
  });
  final String text;
  final bool paws;
  final bool dropdown;
  @override
  Widget build(BuildContext context) => Center(
    child: MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: LayoutBuilder(
        builder: (context, box) {
          final showPaws = paws && box.maxWidth >= (dropdown ? 220 : 150);
          final palette = BauPalette.of(context);
          final titleInk = palette.original ? BauDesign.ink : palette.panelInk;
          final paw = Icon(
            Icons.pets,
            color: palette.original ? BauDesign.brown : titleInk,
            size: 16,
          );
          return Container(
            padding: EdgeInsets.symmetric(
              horizontal: dropdown && box.maxWidth < 185 ? 8 : 12,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              color: BauPalette.of(context).panel,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: Colors.white, width: 2),
              boxShadow: BauPalette.of(context)
                  .shadows(const [BauDesign.shadow]),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (showPaws) ...[paw, const SizedBox(width: 6)],
                Flexible(
                  child: dropdown
                      ? Text(
                          text,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: BauDesign.title.copyWith(
                            fontFamily: 'Baloo2',
                            color: titleInk,
                            fontSize: 22,
                            height: 1.15,
                          ),
                        )
                      : FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            text,
                            maxLines: 1,
                            style: BauDesign.title.copyWith(
                              fontFamily: 'Baloo2',
                              color: titleInk,
                              fontSize: 22,
                              height: 1.15,
                            ),
                          ),
                        ),
                ),
                if (dropdown) ...[
                  const SizedBox(width: 4),
                  Icon(
                    Icons.expand_more,
                    color: palette.original ? BauDesign.brown : titleInk,
                    size: 18,
                  ),
                ] else if (showPaws) ...[
                  const SizedBox(width: 6),
                  paw,
                ],
              ],
            ),
          );
        },
      ),
    ),
  );
}

/// Pulsante rotondo cream (44px): base di indietro e azioni delle AppBar.
class BauRoundButton extends StatelessWidget {
  const BauRoundButton({
    super.key,
    this.icon,
    this.image,
    this.tooltip,
    this.onTap,
    this.color = BauDesign.brown,
  }) : assert(icon != null || image != null);
  final IconData? icon;
  final String? image;
  final String? tooltip;
  final VoidCallback? onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final btn = Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: BauPalette.of(context).panel,
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: BauPalette.of(context).shadows(const [BauDesign.shadow]),
      ),
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: image != null
              ? Padding(
                  padding: const EdgeInsets.all(3),
                  child: Image.asset(image!, fit: BoxFit.contain),
                )
              : Icon(
                  icon,
                  color: BauPalette.of(context).original
                      ? color
                      : BauPalette.foregroundFor(
                          BauPalette.of(context).panel,
                          preferred: color == BauDesign.action
                              ? BauPalette.of(context).accent
                              : color,
                        ),
                  size: 24,
                ),
        ),
      ),
    );
    return tooltip == null ? btn : Tooltip(message: tooltip!, child: btn);
  }
}

/// Freccia indietro rotonda, uguale ovunque.
class BauBackButton extends StatelessWidget {
  const BauBackButton({super.key, this.onTap});
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => BauRoundButton(
    icon: Icons.arrow_back_rounded,
    tooltip: l10n.msgIndietro,
    color: BauPalette.of(context).accent,
    onTap: onTap ?? () => Navigator.maybePop(context),
  );
}

/// AppBar standard: indietro rotondo, pillola titolo con zampe, azioni rotonde.
class BauAppBar extends StatelessWidget implements PreferredSizeWidget {
  const BauAppBar({super.key, required this.title, this.actions});
  final String title;
  final List<Widget>? actions;

  @override
  Size get preferredSize => const Size.fromHeight(58);

  @override
  Widget build(BuildContext context) => AppBar(
    automaticallyImplyLeading: false,
    leadingWidth: 60,
    leading: Navigator.canPop(context)
        ? const Center(child: BauBackButton())
        : null,
    title: BauTitle(title),
    actions: [
      ...?actions?.expand((a) => [a, const SizedBox(width: 6)]),
      const SizedBox(width: 6),
    ],
  );
}

/// Indicatore compatto per un'azione di salvataggio asincrona.
class BauSavingLabel extends StatelessWidget {
  const BauSavingLabel({super.key, required this.saving, required this.label});
  final bool saving;
  final String label;

  @override
  Widget build(BuildContext context) => saving
      ? Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 8),
            Flexible(child: Text(l10n.msgSalvataggioInCorso)),
          ],
        )
      : Text(label);
}

/// Palette condivisa con le pillole di stato della Home.
enum BauToastKind {
  success(Color(0xffe7f6da), Color(0xffaed891), Color(0xff2d7b1d)),
  warning(Color(0xffffeccb), Color(0xffe8960c), Color(0xff805000)),
  error(Color(0xfffbdfe2), Color(0xfff0b0b7), Color(0xffab1010));

  const BauToastKind(this.background, this.border, this.foreground);
  final Color background;
  final Color border;
  final Color foreground;

  Duration get duration => Duration(seconds: this == success ? 8 : 12);

  IconData get icon => switch (this) {
    success => Icons.check_circle_rounded,
    warning => Icons.warning_amber_rounded,
    error => Icons.error_rounded,
  };
}

/// Messaggi di Muffin, con gravità esplicita indipendente dalla lingua.
SnackBar muffinToast({required Widget content, required BauToastKind kind}) =>
    SnackBar(
      duration: kind.duration,
      behavior: SnackBarBehavior.floating,
      backgroundColor: kind.background,
      elevation: 12,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: kind.foreground, width: 2.5),
      ),
      padding: EdgeInsets.zero,
      content: Builder(
        builder: (context) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => ScaffoldMessenger.of(context).hideCurrentSnackBar(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              key: const ValueKey('muffin-toast'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Image.asset(
                  'assets/muffin_home.webp',
                  width: 58,
                  height: 58,
                  fit: BoxFit.contain,
                  excludeFromSemantics: true,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DefaultTextStyle(
                    style: BauDesign.body.copyWith(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: kind.foreground,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(kind.icon, size: 20, color: kind.foreground),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                'Muffin',
                                style: BauDesign.title.copyWith(
                                  fontSize: 17,
                                  color: kind.foreground,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        content,
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Icon(Icons.close_rounded, color: kind.foreground, size: 20),
              ],
            ),
          ),
        ),
      ),
    );

void showSaveError(BuildContext context, Object error) {
  ScaffoldMessenger.of(context).showSnackBar(
    muffinToast(
      kind: BauToastKind.error,
      content: Text(l10n.msgImpossibileCompletareIlSalvataggioRiprova),
    ),
  );
}

/// Pulsante primario: pillola a gradiente blu, bordo bianco, testo bianco.
class BauPrimaryButton extends StatelessWidget {
  const BauPrimaryButton({
    super.key,
    required this.label,
    required this.onTap,
    this.leading,
    this.trailing,
    this.busy = false,
  });
  final String label;
  final VoidCallback? onTap;
  final IconData? leading;
  final IconData? trailing;
  final bool busy;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: busy ? null : onTap,
      child: Ink(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              BauPalette.of(context).accent,
              BauPalette.of(context).original
                  ? const Color(0xFF2F86D6)
                  : BauPalette.of(context).accentEnd,
            ],
          ),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: BauPalette.of(context).shadows(const [BauDesign.shadow]),
        ),
        child: Container(
          constraints: const BoxConstraints(minHeight: 54),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
          child: Center(
            heightFactor: 1,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (busy) ...[
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: BauPalette.of(context).accentInk,
                    ),
                  ),
                  const SizedBox(width: 8),
                ] else if (leading != null) ...[
                  Icon(
                    leading,
                    color: BauPalette.of(context).accentInk,
                    size: 24,
                  ),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: Text(
                    busy ? l10n.msgSalvataggioInCorso : label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Baloo2',
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: BauPalette.of(context).accentInk,
                      height: 1.15,
                    ),
                  ),
                ),
                if (!busy && trailing != null) ...[
                  const SizedBox(width: 8),
                  Icon(
                    trailing,
                    color: BauPalette.of(context).accentInk,
                    size: 24,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Freccia standard delle righe-lista.
class BauChevron extends StatelessWidget {
  const BauChevron({super.key, this.size = 28});
  final double size;
  @override
  Widget build(BuildContext context) => Icon(
    Icons.chevron_right_rounded,
    color: BauPalette.of(context).accent,
    size: size,
  );
}

/// Pulsante secondario: pillola crema cucita con icona e testo.
class BauSecondaryButton extends StatelessWidget {
  const BauSecondaryButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.color = BauDesign.action,
  });
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Ink(
        decoration: BoxDecoration(
          color: BauPalette.of(context).panel,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: BauPalette.of(context).shadows(const [BauDesign.shadow]),
        ),
        child: CustomPaint(
          painter: BauStitchPainter(
            radius: 997,
            inset: 4,
            color: BauPalette.of(context).outline(BauDesign.stitch),
          ),
          child: Container(
            constraints: const BoxConstraints(minHeight: 46),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            alignment: Alignment.center,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(
                      icon,
                      color: BauPalette.of(context).original
                          ? color
                          : BauPalette.foregroundFor(
                              BauPalette.of(context).panel,
                              preferred: color == BauDesign.action
                                  ? BauPalette.of(context).accent
                                  : color,
                            ),
                      size: 20,
                    ),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: 'Baloo2',
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: BauPalette.of(context).original
                          ? color
                          : BauPalette.foregroundFor(
                              BauPalette.of(context).panel,
                              preferred: color == BauDesign.action
                                  ? BauPalette.of(context).accent
                                  : color,
                            ),
                      height: 1.15,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Muffin con le zampe appoggiate sul bordo superiore del primo pannello,
/// senza fumetto. Il testo opzionale sta accanto a Muffin, come semplice titolo.
class MuffinPerch extends StatelessWidget {
  const MuffinPerch({
    super.key,
    required this.child,
    this.message,
    this.asset = 'assets/muffin_home.webp',
    this.size = 124,
    this.centered = false,
    this.verticalOffset = 0,
  });
  final Widget child;
  final String? message;
  final String asset;
  final double size;
  final bool centered;
  final double verticalOffset;

  static const _visible = .96;
  static const _overlap = .045;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final m = box.maxWidth < 360 ? size * .85 : size;
      final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
      final h = m * (_visible - _overlap);
      final textH = message == null ? 0.0 : 78.0 * scale.clamp(1.0, 1.8);
      final head = h > textH ? h : textH;
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Column(
            children: [
              SizedBox(
                height: head,
                child: message == null
                    ? null
                    : Padding(
                        padding: EdgeInsets.only(left: m + 4, right: 8),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            message!,
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                            style: BauDesign.body.copyWith(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: BauPalette.of(context).original
                                  ? BauDesign.brown
                                  : BauPalette.of(context).backgroundInk,
                            ),
                          ),
                        ),
                      ),
              ),
              child,
            ],
          ),
          Positioned(
            left: centered ? (box.maxWidth - m) / 2 : 0,
            top: head - h + verticalOffset,
            width: m,
            height: m,
            child: IgnorePointer(
              child: Image.asset(
                asset,
                fit: BoxFit.contain,
                excludeFromSemantics: true,
              ),
            ),
          ),
        ],
      );
    },
  );
}

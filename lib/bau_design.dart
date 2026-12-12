import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'l10n.dart';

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
    color: ink,
    fontSize: 20,
    fontWeight: FontWeight.w700,
    height: 1.2,
  );
  static const body = TextStyle(color: ink, fontSize: 16, height: 1.35);
  static double inset(double width) => width < 390
      ? 12
      : width < 430
      ? 16
      : 20;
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
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final Color color;
  final Color stitch;
  final double radius;
  final bool shadow;

  @override
  Widget build(BuildContext context) => Container(
    margin: margin,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: Colors.white, width: 2),
      boxShadow: shadow ? const [BauDesign.shadow] : null,
    ),
    child: CustomPaint(
      painter: BauStitchPainter(radius: radius - 2, color: stitch),
      child: Padding(padding: padding, child: child),
    ),
  );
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

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTRB(
      inset,
      inset,
      size.width - inset,
      size.height - inset,
    );
    if (rect.width <= 4 || rect.height <= 4) return;
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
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
                    painter: const _Bubble(),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 14, 20, 14),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(greeting, style: BauDesign.title),
                          const SizedBox(height: 6),
                          Text(
                            message,
                            style: BauDesign.body.copyWith(fontSize: 15),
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
  Widget build(BuildContext context) => CustomPaint(
    painter: const BauBackdropPainter(),
    child: const SizedBox.expand(),
  );
}

class BauBackdropPainter extends CustomPainter {
  const BauBackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final w = size.width;
    final h = size.height;

    // Cielo acquerello: base quasi uniforme con macchie morbide.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xff93d4fb), Color(0xffa6ddfb), Color(0xffa5dcfa)],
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
    final deepWash = const Color(0xff6fbde9).withValues(alpha: .13);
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
    canvas.drawPath(wave, Paint()..color = const Color(0xff7fc4f0));
    final crest = Path()
      ..moveTo(0, h * .902)
      ..cubicTo(w * .22, h * .862, w * .40, h * .936, w * .60, h * .921)
      ..cubicTo(w * .80, h * .906, w * .90, h * .872, w, h * .889);
    canvas.drawPath(
      crest,
      Paint()
        ..color = const Color(0xffbdeafa).withValues(alpha: .8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );

    // Impronte azzurre sparse, alcune inclinate.
    final pawColor = const Color(0xff3f97d3).withValues(alpha: .40);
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
      const Color(0xffc9b28c).withValues(alpha: .85),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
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
  const _Bubble();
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
    canvas.drawShadow(shape, BauDesign.shadow.color, 3, false);
    canvas.drawPath(shape, Paint()..color = BauDesign.cream);
    final thread = Paint()
      ..color = BauDesign.stitch
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final seam = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          rect.deflate(5),
          const Radius.circular(BauDesign.radius - 5),
        ),
      );
    for (final line in seam.computeMetrics()) {
      for (double d = 0; d < line.length; d += 7) {
        canvas.drawPath(line.extractPath(d, d + 4), thread);
      }
    }
  }

  @override
  bool shouldRepaint(_Bubble oldDelegate) => false;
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
          const paw = Icon(Icons.pets, color: BauDesign.brown, size: 16);
          return Container(
            padding: EdgeInsets.symmetric(
              horizontal: dropdown && box.maxWidth < 185 ? 8 : 12,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              color: BauDesign.cream,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: Colors.white, width: 2),
              boxShadow: const [BauDesign.shadow],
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
                              fontSize: 22,
                              height: 1.15,
                            ),
                          ),
                        ),
                ),
                if (dropdown) ...[
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.expand_more,
                    color: BauDesign.brown,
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
        color: BauDesign.cream,
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: const [BauDesign.shadow],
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
              : Icon(icon, color: color, size: 24),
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
    color: BauDesign.action,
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
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF176ABB), Color(0xFF2F86D6)],
          ),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: const [BauDesign.shadow],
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
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 8),
                ] else if (leading != null) ...[
                  Icon(leading, color: Colors.white, size: 24),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: Text(
                    busy ? l10n.msgSalvataggioInCorso : label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'Baloo2',
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      height: 1.15,
                    ),
                  ),
                ),
                if (!busy && trailing != null) ...[
                  const SizedBox(width: 8),
                  Icon(trailing, color: Colors.white, size: 24),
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
  Widget build(BuildContext context) =>
      Icon(Icons.chevron_right_rounded, color: BauDesign.action, size: size);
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
          color: BauDesign.cream,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: const [BauDesign.shadow],
        ),
        child: CustomPaint(
          painter: const BauStitchPainter(radius: 22, inset: 4),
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
                    Icon(icon, color: color, size: 20),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: 'Baloo2',
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: color,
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
  });
  final Widget child;
  final String? message;
  final String asset;
  final double size;
  final bool centered;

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
                              color: BauDesign.brown,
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
            top: head - h,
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

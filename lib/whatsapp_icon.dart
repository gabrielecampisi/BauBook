import 'package:flutter/widgets.dart';

// Glifo WhatsApp da Simple Icons (https://simpleicons.org), licenza CC0 1.0.
// "WhatsApp" è un marchio di WhatsApp LLC, usato solo per indicare l'azione.
const _whatsappPath =
    'M17.472 14.382c-.297-.149-1.758-.867-2.03-.967-.273-.099-.471-.148-.67.15-.197.297-.767.966-.94 1.164-.173.199-.347.223-.644.075-.297-.15-1.255-.463-2.39-1.475-.883-.788-1.48-1.761-1.653-2.059-.173-.297-.018-.458.13-.606.134-.133.298-.347.446-.52.149-.174.198-.298.298-.497.099-.198.05-.371-.025-.52-.075-.149-.669-1.612-.916-2.207-.242-.579-.487-.5-.669-.51-.173-.008-.371-.01-.57-.01-.198 0-.52.074-.792.372-.272.297-1.04 1.016-1.04 2.479 0 1.462 1.065 2.875 1.213 3.074.149.198 2.096 3.2 5.077 4.487.709.306 1.262.489 1.694.625.712.227 1.36.195 1.871.118.571-.085 1.758-.719 2.006-1.413.248-.694.248-1.289.173-1.413-.074-.124-.272-.198-.57-.347m-5.421 7.403h-.004a9.87 9.87 0 01-5.031-1.378l-.361-.214-3.741.982.998-3.648-.235-.374a9.86 9.86 0 01-1.51-5.26c.001-5.45 4.436-9.884 9.888-9.884 2.64 0 5.122 1.03 6.988 2.898a9.825 9.825 0 012.893 6.994c-.003 5.45-4.437 9.884-9.885 9.884m8.413-18.297A11.815 11.815 0 0012.05 0C5.495 0 .16 5.335.157 11.892c0 2.096.547 4.142 1.588 5.945L.057 24l6.305-1.654a11.882 11.882 0 005.683 1.448h.005c6.554 0 11.89-5.335 11.893-11.893a11.821 11.821 0 00-3.48-8.413Z';

/// Logo WhatsApp monocromatico, ridimensionabile come un'icona.
class WhatsAppIcon extends StatelessWidget {
  const WhatsAppIcon({super.key, this.size = 24, this.color});
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(
      painter: _WhatsAppPainter(
        color ??
            DefaultTextStyle.of(context).style.color ??
            const Color(0xff000000),
      ),
    ),
  );
}

class _WhatsAppPainter extends CustomPainter {
  _WhatsAppPainter(this.color);
  final Color color;
  static final Path _path = parseSvgPath(_whatsappPath);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    canvas.drawPath(
      _path,
      Paint()
        ..color = color
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(_WhatsAppPainter old) => old.color != color;
}

/// Parser minimale per i comandi SVG M L H V C A Z (assoluti e relativi).
Path parseSvgPath(String d) {
  final re = RegExp(
    r'([MmLlHhVvCcAaZz])|(-?(?:\d+\.?\d*|\.\d+)(?:e[-+]?\d+)?)',
  );
  final tokens = re.allMatches(d).map((m) => m.group(0)!).toList();
  final path = Path();
  var i = 0;
  var x = 0.0, y = 0.0, sx = 0.0, sy = 0.0;
  String? cmd;
  bool isCmd(String s) => RegExp(r'^[A-Za-z]$').hasMatch(s);
  double num() => double.parse(tokens[i++]);
  // I flag degli archi possono essere attaccati ai numeri successivi.
  bool flag() {
    final t = tokens[i];
    if (t == '0' || t == '1') {
      i++;
      return t == '1';
    }
    final f = t[0] == '1';
    tokens[i] = t.substring(1);
    return f;
  }

  while (i < tokens.length) {
    if (isCmd(tokens[i])) cmd = tokens[i++];
    final rel = cmd!.toLowerCase() == cmd;
    switch (cmd.toLowerCase()) {
      case 'm':
        final nx = num() + (rel ? x : 0), ny = num() + (rel ? y : 0);
        path.moveTo(nx, ny);
        x = sx = nx;
        y = sy = ny;
        cmd = rel ? 'l' : 'L';
      case 'l':
        x = num() + (rel ? x : 0);
        y = num() + (rel ? y : 0);
        path.lineTo(x, y);
      case 'h':
        x = num() + (rel ? x : 0);
        path.lineTo(x, y);
      case 'v':
        y = num() + (rel ? y : 0);
        path.lineTo(x, y);
      case 'c':
        final ox = rel ? x : 0.0, oy = rel ? y : 0.0;
        final x1 = num() + ox, y1 = num() + oy;
        final x2 = num() + ox, y2 = num() + oy;
        x = num() + ox;
        y = num() + oy;
        path.cubicTo(x1, y1, x2, y2, x, y);
      case 'a':
        final rx = num(), ry = num();
        num();
        final large = flag(), sweep = flag();
        x = num() + (rel ? x : 0);
        y = num() + (rel ? y : 0);
        path.arcToPoint(
          Offset(x, y),
          radius: Radius.elliptical(rx, ry),
          largeArc: large,
          clockwise: sweep,
        );
      case 'z':
        path.close();
        x = sx;
        y = sy;
      default:
        throw FormatException('Comando SVG non supportato: $cmd');
    }
  }
  return path;
}

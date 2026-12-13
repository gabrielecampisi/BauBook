import 'package:material_ui/material_ui.dart';

import '../l10n.dart';
import '../appearance.dart';
import '../bau_design.dart';

/// Local, opaque HSV color picker. The edited theme changes only on confirm.
class AppearanceColorPicker extends StatefulWidget {
  const AppearanceColorPicker({
    super.key,
    required this.initialColor,
    required this.label,
  });

  final Color initialColor;
  final String label;

  @override
  State<AppearanceColorPicker> createState() => _AppearanceColorPickerState();
}

class _AppearanceColorPickerState extends State<AppearanceColorPicker> {
  late HSVColor _hsv = HSVColor.fromColor(widget.initialColor);

  void _pickPoint(Offset point, Size size) {
    setState(() {
      _hsv = _hsv
          .withSaturation((point.dx / size.width).clamp(0.0, 1.0))
          .withValue((1 - point.dy / size.height).clamp(0.0, 1.0));
    });
  }

  @override
  Widget build(BuildContext context) {
    final color = _hsv.toColor();
    final hex =
        '#${(color.toARGB32() & 0xffffff).toRadixString(16).padLeft(6, '0').toUpperCase()}';
    final hue = HSVColor.fromAHSV(1, _hsv.hue, 1, 1).toColor();
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: BauSurfaceInk(
        surface: BauPalette.of(context).panel,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 372),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  widget.label,
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(color: BauPalette.of(context).panelInk),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 40,
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.black26),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      hex,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(color: BauPalette.of(context).panelInk),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                AspectRatio(
                  aspectRatio: 1.65,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final size = constraints.biggest;
                      return ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Listener(
                          key: const ValueKey('appearance-sv-plane'),
                          behavior: HitTestBehavior.opaque,
                          onPointerDown: (d) =>
                              _pickPoint(d.localPosition, size),
                          onPointerMove: (d) {
                            if (d.buttons != 0) {
                              _pickPoint(d.localPosition, size);
                            }
                          },
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [Colors.white, hue],
                                  ),
                                ),
                              ),
                              const DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [Colors.transparent, Colors.black],
                                  ),
                                ),
                              ),
                              Positioned(
                                left: (_hsv.saturation * size.width - 9).clamp(
                                  0.0,
                                  size.width - 18,
                                ),
                                top: ((1 - _hsv.value) * size.height - 9).clamp(
                                  0.0,
                                  size.height - 18,
                                ),
                                child: Container(
                                  width: 18,
                                  height: 18,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 2,
                                    ),
                                    boxShadow: const [
                                      BoxShadow(
                                        color: Colors.black,
                                        blurRadius: 2,
                                        spreadRadius: 1,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                Text(l10n.appearanceColorHue),
                SizedBox(
                  height: 24,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      void select(double dx) => setState(() {
                        _hsv = _hsv.withHue(
                          (dx / constraints.maxWidth * 360).clamp(0.0, 360.0),
                        );
                      });
                      return GestureDetector(
                        key: const ValueKey('appearance-hue-band'),
                        behavior: HitTestBehavior.opaque,
                        onTapDown: (d) => select(d.localPosition.dx),
                        onHorizontalDragUpdate: (d) =>
                            select(d.localPosition.dx),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(6),
                            gradient: LinearGradient(
                              colors: [
                                for (var h = 0; h <= 360; h += 60)
                                  HSVColor.fromAHSV(
                                    1,
                                    h.toDouble(),
                                    1,
                                    1,
                                  ).toColor(),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Slider(
                  value: _hsv.hue,
                  max: 360,
                  activeColor: hue,
                  semanticFormatterCallback: (v) =>
                      '${l10n.appearanceColorHue}: ${v.round()}°',
                  onChanged: (v) => setState(() => _hsv = _hsv.withHue(v)),
                ),
                Text(l10n.appearanceColorSaturation),
                Slider(
                  value: _hsv.saturation,
                  activeColor: color,
                  semanticFormatterCallback: (v) =>
                      '${l10n.appearanceColorSaturation}: ${(v * 100).round()}%',
                  onChanged: (v) =>
                      setState(() => _hsv = _hsv.withSaturation(v)),
                ),
                Text(l10n.appearanceColorBrightness),
                Slider(
                  value: _hsv.value,
                  semanticFormatterCallback: (v) =>
                      '${l10n.appearanceColorBrightness}: ${(v * 100).round()}%',
                  onChanged: (v) => setState(() => _hsv = _hsv.withValue(v)),
                ),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(l10n.msgAnnulla),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(context, color),
                      child: Text(l10n.msgConferma),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

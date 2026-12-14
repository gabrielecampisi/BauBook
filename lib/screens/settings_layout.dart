import 'package:material_ui/material_ui.dart';

import '../bau_design.dart';
import '../appearance.dart';

/// Layout condiviso solo dalle Impostazioni e dalle relative sottopagine.
/// Il contenuto usa tutta la larghezza disponibile, come la Home.
class SettingsPageLayout extends StatelessWidget {
  const SettingsPageLayout({
    super.key,
    required this.title,
    required this.children,
    this.floatingActionButton,
    this.bottomPadding = 32,
    this.scrollPhysics,
  });

  final String title;
  final List<Widget> Function(double width, double scale) children;
  final Widget? floatingActionButton;
  final double bottomPadding;
  final ScrollPhysics? scrollPhysics;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: BauPalette.of(context).background,
    floatingActionButton: floatingActionButton,
    body: Stack(
      children: [
        const Positioned.fill(child: BauBackdrop()),
        SafeArea(
          minimum: const EdgeInsets.only(top: 8),
          child: LayoutBuilder(
            builder: (context, viewport) {
              final width = viewport.maxWidth;
              final scale = (width / 390).clamp(.84, 1.0).toDouble();
              // Come la Home: margini adattivi, nessun limite da smartphone.
              final inset = width >= 700 ? 24.0 : 10.0 * scale;
              return ListView(
                physics: scrollPhysics,
                padding: EdgeInsets.fromLTRB(inset, 4, inset, bottomPadding),
                children: [
                  Row(
                    children: [
                      const BauBackButton(),
                      const SizedBox(width: 8),
                      Expanded(child: BauTitle(title)),
                      const SizedBox(width: 52),
                    ],
                  ),
                  SizedBox(height: 6 * scale),
                  ...children(width, scale),
                ],
              );
            },
          ),
        ),
      ],
    ),
  );
}

/// Il ritaglio è relativo all'asset: le zampe, non il margine trasparente,
/// incontrano il bordo del pannello. La testata resta sopra l'immagine.
class SettingsHero extends StatelessWidget {
  const SettingsHero({
    super.key,
    required this.asset,
    required this.size,
    required this.visibleBottom,
    this.muffinOffset = 0,
    required this.child,
  });

  final String asset;
  final double size;
  final double visibleBottom;
  final double muffinOffset;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.topCenter,
    children: [
      Padding(
        padding: EdgeInsets.only(top: size * visibleBottom - 2),
        child: child,
      ),
      Positioned(
        top: muffinOffset,
        child: IgnorePointer(
          child: Image.asset(
            asset,
            width: size,
            height: size,
            fit: BoxFit.contain,
            excludeFromSemantics: true,
          ),
        ),
      ),
    ],
  );
}

/// Azioni su una colonna nei telefoni, su due (o tre) negli schermi larghi.
/// L'altezza rimane libera: i testi tradotti e ingranditi possono andare a capo.
class SettingsAdaptiveRows extends StatelessWidget {
  const SettingsAdaptiveRows({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final textScale = MediaQuery.textScalerOf(context).scale(16) / 16;
      final minWidth = 340 * textScale.clamp(1.0, 1.6);
      final columns = ((box.maxWidth + 12) / (minWidth + 12)).floor().clamp(
        1,
        3,
      );
      if (columns == 1) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        );
      }
      final itemWidth = (box.maxWidth - 12 * (columns - 1)) / columns;
      return Wrap(
        spacing: 12,
        runSpacing: 4,
        children: [
          for (final child in children)
            SizedBox(width: itemWidth, child: child),
        ],
      );
    },
  );
}

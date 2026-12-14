import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoPageTransitionsBuilder;
import 'package:material_ui/material_ui.dart';

import 'l10n.dart';

import 'bau_design.dart';
import 'appearance.dart';

// Palette ispirata a TernaPlace (valori stimati dagli screenshot).
class Pal {
  // Palette "acquerello" allineata alla Home approvata.
  static const navy = Color(0xFF5B2A12);
  static const blue = Color(0xFF176ABB);
  static const blueLight = Color(0xFF2F86D6);
  static const cyan = Color(0xFF2A8FB8);
  static const green = Color(0xFF2E9B5B);
  static const darkGreen = Color(0xFF0B4D1C);
  static const orange = Color(0xFFE08A00);
  static const red = Color(0xFFB3261E);
  static const pink = Color(0xFFE0608F);
  static const sky = Color(0xFF9AD8FB);
  static const bg = Color(0xFFFEFCF5);
  static const tint = Color(0xFFF3E7CF);
  static const tintStrong = Color(0xFFEFDCC0);
  static const warnBg = Color(0xFFF7EAD4);
  static const warn = Color(0xFFB06A12);
  static const ink = Color(0xFF542719);
  static const muted = Color(0xFF8A6A55);
  static const line = Color(0xFFE2C9A3);
  static const cream = Color(0xFFFBF6EA);
  static const paper = Color(0xFFFEFCF5);
  static const brown = Color(0xFF6B3410);
  static const action = Color(0xFF176ABB);
  static const stitch = Color(0xFFD0985E);
  static const gradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF176ABB), Color(0xFF2F86D6)],
  );
  static const softGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFA6DDFB), Color(0xFF93D4FB)],
  );

  static Color of(String type) => switch (type) {
    'vaccine' => green,
    'parasite' => orange,
    'deworming' => const Color(0xFF0E9184),
    'weight' => blue,
    'analysis' => cyan,
    'surgery' => const Color(0xFFE8506E),
    _ => const Color(0xFF7C4DFF),
  };
}

const _radiusCard = 26.0;

const cardShadow = [
  BoxShadow(color: Color(0x12102A56), blurRadius: 20, offset: Offset(0, 8)),
];

ThemeData buildTheme(bool dark, {BauPalette palette = BauPalette.baseline}) {
  final action = palette.original ? Pal.action : palette.accent;
  final blue = palette.original ? Pal.blue : palette.accent;
  final cream = palette.original ? Pal.cream : palette.panel;
  final tint = palette.original
      ? Pal.tint
      : BauPalette.safeBlend(
          palette.panel,
          palette.accent,
          .12,
          palette.panelInk,
        );
  final paper = palette.original
      ? Pal.paper
      : BauPalette.safeBlend(
          palette.panel,
          Colors.white,
          .35,
          palette.panelInk,
        );
  final stitch = palette.original ? Pal.stitch : palette.seam;
  final line = palette.original ? Pal.line : palette.seam;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: action,
        primary: dark ? const Color(0xFF6CA8F5) : action,
        secondary: Pal.cyan,
        brightness: dark ? Brightness.dark : Brightness.light,
      ).copyWith(
        surface: dark ? const Color(0xFF172433) : cream,
        onSurface: dark ? Colors.white : palette.panelInk,
        onSurfaceVariant: palette.original ? Pal.muted : palette.panelInk,
        onPrimary: palette.accentInk,
        surfaceContainerHighest: dark ? const Color(0xFF26374D) : tint,
      );
  final surface = dark ? const Color(0xFF172433) : cream;
  final border = dark ? const Color(0xFF26374D) : line;
  final ink = dark ? Colors.white : palette.backgroundInk;
  final panelInk = dark ? Colors.white : palette.panelInk;
  final muted = dark
      ? const Color(0xFF9FB0C6)
      : palette.original
      ? Pal.muted
      : palette.panelInk;
  final fieldAction = palette.original ? action : palette.accentOn(paper);
  final panelAction = palette.original ? action : palette.accentOn(surface);
  final backdropAction = palette.original
      ? action
      : palette.accentOn(palette.background);
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Baloo2',
  );

  final textTheme = base.textTheme
      .apply(bodyColor: ink, displayColor: ink)
      .copyWith(
        displaySmall: const TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.w700,
          letterSpacing: -.6,
          height: 1.15,
        ),
        headlineMedium: const TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w700,
          letterSpacing: -.5,
          height: 1.2,
        ),
        headlineSmall: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -.3,
          height: 1.25,
        ),
        titleLarge: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -.2,
        ),
        titleMedium: const TextStyle(
          fontSize: 15.5,
          fontWeight: FontWeight.w600,
        ),
        titleSmall: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        bodyLarge: const TextStyle(fontSize: 15, height: 1.45),
        bodyMedium: const TextStyle(fontSize: 14, height: 1.45),
        bodySmall: TextStyle(fontSize: 12.5, height: 1.4, color: muted),
        labelLarge: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          letterSpacing: .1,
        ),
        labelMedium: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
        ),
        labelSmall: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: .2,
        ),
      )
      // copyWith sostituisce gli stili e perde la famiglia: la rimetto a tutti.
      .apply(fontFamily: 'Baloo2', bodyColor: ink, displayColor: ink)
      .copyWith(
        bodySmall: TextStyle(
          fontFamily: 'Baloo2',
          fontSize: 12.5,
          height: 1.4,
          color: palette.original ? muted : ink,
        ),
      );

  final fieldBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(palette.corner(13)),
    borderSide: BorderSide(color: border),
  );

  return ThemeData(
    extensions: [palette],
    useMaterial3: true,
    fontFamily: 'Baloo2',
    colorScheme: scheme,
    textTheme: textTheme,
    scaffoldBackgroundColor: Colors.transparent,
    canvasColor: surface,
    dividerColor: border,
    dividerTheme: DividerThemeData(color: border, thickness: 1, space: 1),
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (context) => Icon(
        Icons.chevron_left,
        color: dark ? Colors.white : backdropAction,
        size: 32,
      ),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
      },
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      foregroundColor: ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      toolbarHeight: 58,
      iconTheme: IconThemeData(color: dark ? Colors.white : backdropAction),
      actionsIconTheme: IconThemeData(color: backdropAction),
      titleTextStyle: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: ink,
        letterSpacing: -.1,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: surface,
      elevation: 0,
      height: 68,
      surfaceTintColor: Colors.transparent,
      indicatorColor: dark ? const Color(0xFF24374D) : tint,
      indicatorShape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(14)),
      ),
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          size: 24,
          color: s.contains(WidgetState.selected) ? panelAction : muted,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontSize: 12,
          fontWeight: s.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? panelAction : muted,
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Pal.brown,
      elevation: 3,
      insetPadding: const EdgeInsets.all(16),
      contentTextStyle: TextStyle(
        color: palette.original ? cream : BauPalette.foregroundFor(Pal.brown),
        fontSize: 13.5,
        height: 1.35,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: stitch,
      dragHandleSize: const Size(42, 4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      elevation: 8,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(palette.corner(26)),
        side: BorderSide(color: stitch.withValues(alpha: .55), width: 2),
      ),
      titleTextStyle: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: panelInk,
      ),
      contentTextStyle: TextStyle(fontSize: 14.5, height: 1.45, color: muted),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: surface,
      selectedColor: dark ? const Color(0xFF24374D) : tint,
      checkmarkColor: action,
      side: BorderSide(color: line),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      labelStyle: TextStyle(
        fontSize: 13,
        color: dark
            ? Colors.white
            : palette.original
            ? Pal.navy
            : panelInk,
        fontWeight: FontWeight.w500,
      ),
      secondaryLabelStyle: TextStyle(
        fontSize: 13,
        color: dark
            ? Colors.white
            : palette.original
            ? Pal.navy
            : panelInk,
        fontWeight: FontWeight.w700,
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(999)),
      ),
    ),
    cardTheme: CardThemeData(
      color: surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shadowColor: Colors.transparent,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(palette.corner(26)),
        side: const BorderSide(color: Colors.white, width: 2),
      ),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: panelAction,
      titleTextStyle: TextStyle(
        fontFamily: 'Baloo2',
        fontSize: 14.5,
        fontWeight: FontWeight.w600,
        color: panelInk,
      ),
      subtitleTextStyle: TextStyle(
        fontFamily: 'Baloo2',
        fontSize: 12.5,
        height: 1.35,
        color: muted,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: blue,
      foregroundColor: palette.accentInk,
      elevation: 2,
      focusElevation: 2,
      hoverElevation: 3,
      highlightElevation: 4,
      extendedSizeConstraints: const BoxConstraints.tightFor(height: 52),
      extendedTextStyle: const TextStyle(
        fontSize: 14.5,
        fontWeight: FontWeight.w700,
        letterSpacing: .2,
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(16)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? const Color(0xFF172433) : paper,
      isDense: false,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      hintStyle: TextStyle(fontSize: 14, color: muted),
      labelStyle: TextStyle(fontSize: 13.5, color: muted),
      floatingLabelStyle: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: fieldAction,
      ),
      prefixIconColor: muted,
      suffixIconColor: palette.original ? Pal.cyan : fieldAction,
      border: fieldBorder,
      enabledBorder: fieldBorder,
      disabledBorder: fieldBorder,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(palette.corner(13)),
        borderSide: BorderSide(color: action, width: 1.8),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(palette.corner(13)),
        borderSide: const BorderSide(color: Pal.red, width: 1.2),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(palette.corner(13)),
        borderSide: const BorderSide(color: Pal.red, width: 1.6),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: action,
        foregroundColor: palette.accentInk,
        elevation: 0,
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
        textStyle: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          letterSpacing: .1,
        ),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(13)),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: palette.original ? Pal.brown : panelInk,
        side: BorderSide(color: stitch, width: 1.6),
        minimumSize: const Size(0, 46),
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 18),
        textStyle: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(13)),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: panelAction,
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(10)),
        ),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        textStyle: const WidgetStatePropertyAll(
          TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
        ),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        ),
        shape: const WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
        ),
        side: WidgetStatePropertyAll(BorderSide(color: border)),
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(5)),
      ),
      side: BorderSide(
        color: dark ? const Color(0xFF9FB0C6) : Pal.muted,
        width: 1.6,
      ),
      checkColor: WidgetStatePropertyAll(palette.accentInk),
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? action : Colors.transparent,
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: action,
      linearTrackColor: dark ? const Color(0xFF24374D) : tint,
      linearMinHeight: 6,
      circularTrackColor: dark ? const Color(0xFF24374D) : tint,
    ),
  );
}

/// Barra sottile verde-acqua sotto l'header, come in TernaPlace.
class AccentLine extends StatelessWidget {
  const AccentLine({super.key});
  @override
  Widget build(BuildContext context) => Container(
    height: 3,
    decoration: const BoxDecoration(
      gradient: LinearGradient(colors: [Color(0xFF2E7D6B), Color(0xFFB8E0CF)]),
    ),
  );
}

/// Intestazione di sezione: titolo, sottotitolo e azione opzionale.
class SectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;
  const SectionHeader(
    this.title, {
    super.key,
    this.subtitle,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(16, 22, 16, 12),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr(title),
                  style: BauDesign.title.copyWith(
                    fontFamily: 'Baloo2',
                    fontSize: 19,
                  ),
                ),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      tr(subtitle!),
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.35,
                        color: Theme.of(context).hintColor,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ],
      ),
    );
  }
}

/// Contenitore standard: fondo, angoli morbidi, ombra leggera e, se richiesto,
/// una banda colorata a sinistra (come le card dei servizi).
class SurfaceCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final Color? accent;
  final Color? color;
  final double radius;
  final VoidCallback? onTap;

  const SurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.margin,
    this.accent,
    this.color,
    this.radius = _radiusCard,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(radius);
    final innerRadius = (radius - 2).clamp(0, double.infinity).toDouble();
    final innerBorderRadius = BorderRadius.circular(innerRadius);
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: color ?? BauDesign.cream,
        borderRadius: borderRadius,
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: BauPalette.of(context).shadows(const [BauDesign.shadow]),
      ),
      child: ClipRRect(
        borderRadius: innerBorderRadius,
        child: Stack(
          children: [
            if (accent != null)
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: 4,
                child: ColoredBox(color: accent!),
              ),
            Material(
              color: Colors.transparent,
              borderRadius: innerBorderRadius,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: Padding(padding: padding, child: child),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: BauStitchPainter(radius: innerRadius),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Icona tonda con sfondo colorato tenue.
class IconBadge extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  const IconBadge(this.icon, this.color, {super.key, this.size = 42});

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: color.withValues(alpha: .12),
      shape: BoxShape.circle,
    ),
    child: Icon(icon, color: color, size: size * .52),
  );
}

/// Pillola con icona e testo: statistiche, filtri, badge.
class StatPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  const StatPill(this.icon, this.label, {super.key, this.color = Pal.blue});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .10),
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: color.withValues(alpha: .18)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

/// Gruppo di campi dentro una card, usato nei form.
class FormSection extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> children;
  const FormSection(
    this.title, {
    super.key,
    this.subtitle,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: BauPalette.of(context).panel,
        borderRadius: BorderRadius.circular(BauPalette.of(context).corner(22)),
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: BauPalette.of(context).shadows(const [BauDesign.shadow]),
      ),
      child: CustomPaint(
        painter: BauStitchPainter(
          radius: BauPalette.of(context).corner(22) - 2,
          inset: 5,
          color: BauPalette.of(context).outline(BauDesign.stitch),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.pets,
                    size: 16,
                    color: Pal.blue.withValues(alpha: .9),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: BauDesign.brown,
                        letterSpacing: .2,
                      ),
                    ),
                  ),
                ],
              ),
              if (subtitle != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4, left: 15),
                  child: Text(
                    subtitle!,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.35,
                      color: theme.hintColor,
                    ),
                  ),
                ),
              const SizedBox(height: 14),
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) const SizedBox(height: 14),
                children[i],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Stato vuoto: icona, titolo, messaggio e azione opzionale.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(16),
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        borderRadius: BorderRadius.circular(_radiusCard),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: BauPalette.of(context).surfaceTint(Pal.tint),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 30, color: Pal.blue.withValues(alpha: .8)),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Pal.ink,
            ),
          ),
          if (message != null) ...[
            const SizedBox(height: 6),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                color: Theme.of(context).hintColor,
              ),
            ),
          ],
          if (action != null) ...[const SizedBox(height: 16), action!],
        ],
      ),
    ),
  );
}

/// Fascia navy con titolo bianco e contenuto sopra (sezioni alternate).
class NavyBand extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget child;
  const NavyBand({
    super.key,
    required this.title,
    this.subtitle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: BauPalette.of(context).actionGradient(Pal.gradient),
        borderRadius: BorderRadius.circular(20),
        boxShadow: cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr(title),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (subtitle != null)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                tr(subtitle!),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: .78),
                  fontSize: 12.5,
                ),
              ),
            ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    ),
  );
}

class NavyBadge extends StatelessWidget {
  final String text;
  const NavyBadge(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(
      color: Pal.navy.withValues(alpha: .07),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      text,
      style: const TextStyle(
        color: Pal.navy,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: .2,
      ),
    ),
  );
}

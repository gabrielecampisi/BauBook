import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoPageTransitionsBuilder;
import 'package:material_ui/material_ui.dart';

import 'l10n.dart';

import 'bau_design.dart';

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

ThemeData buildTheme(bool dark) {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: Pal.action,
        primary: dark ? const Color(0xFF6CA8F5) : Pal.action,
        secondary: Pal.cyan,
        brightness: dark ? Brightness.dark : Brightness.light,
      ).copyWith(
        surface: dark ? const Color(0xFF172433) : Pal.cream,
        onSurface: dark ? Colors.white : Pal.ink,
        surfaceContainerHighest: dark ? const Color(0xFF26374D) : Pal.tint,
      );
  final surface = dark ? const Color(0xFF172433) : Pal.cream;
  final border = dark ? const Color(0xFF26374D) : Pal.line;
  final ink = dark ? Colors.white : Pal.ink;
  final muted = dark ? const Color(0xFF9FB0C6) : Pal.muted;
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
      .apply(fontFamily: 'Baloo2');

  final fieldBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(13),
    borderSide: BorderSide(color: border),
  );

  return ThemeData(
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
        color: dark ? Colors.white : Pal.blue,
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
      iconTheme: IconThemeData(color: dark ? Colors.white : Pal.action),
      actionsIconTheme: const IconThemeData(color: Pal.action),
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
      indicatorColor: dark ? const Color(0xFF24374D) : Pal.tint,
      indicatorShape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(14)),
      ),
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          size: 24,
          color: s.contains(WidgetState.selected) ? Pal.blue : muted,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontSize: 12,
          fontWeight: s.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? Pal.blue : muted,
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Pal.brown,
      elevation: 3,
      insetPadding: const EdgeInsets.all(16),
      contentTextStyle: const TextStyle(
        color: Pal.cream,
        fontSize: 13.5,
        height: 1.35,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: Pal.stitch,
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
        borderRadius: BorderRadius.circular(26),
        side: BorderSide(color: Pal.stitch.withValues(alpha: .55), width: 2),
      ),
      titleTextStyle: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: ink,
      ),
      contentTextStyle: TextStyle(fontSize: 14.5, height: 1.45, color: muted),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: surface,
      selectedColor: dark ? const Color(0xFF24374D) : Pal.tint,
      checkmarkColor: Pal.action,
      side: BorderSide(color: Pal.line),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      labelStyle: TextStyle(
        fontSize: 13,
        color: dark ? Colors.white : Pal.navy,
        fontWeight: FontWeight.w500,
      ),
      secondaryLabelStyle: TextStyle(
        fontSize: 13,
        color: dark ? Colors.white : Pal.navy,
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
        borderRadius: BorderRadius.circular(26),
        side: const BorderSide(color: Colors.white, width: 2),
      ),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: Pal.blue,
      titleTextStyle: const TextStyle(
        fontFamily: 'Baloo2',
        fontSize: 14.5,
        fontWeight: FontWeight.w600,
        color: Pal.ink,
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
      backgroundColor: Pal.blue,
      foregroundColor: Colors.white,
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
      fillColor: dark ? const Color(0xFF172433) : Pal.paper,
      isDense: false,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      hintStyle: TextStyle(fontSize: 14, color: muted),
      labelStyle: TextStyle(fontSize: 13.5, color: muted),
      floatingLabelStyle: const TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: Pal.action,
      ),
      prefixIconColor: dark ? const Color(0xFF9FB0C6) : Pal.muted,
      suffixIconColor: Pal.cyan,
      border: fieldBorder,
      enabledBorder: fieldBorder,
      disabledBorder: fieldBorder,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: Pal.action, width: 1.8),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: Pal.red, width: 1.2),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: Pal.red, width: 1.6),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Pal.action,
        foregroundColor: Colors.white,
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
        foregroundColor: Pal.brown,
        side: const BorderSide(color: Pal.stitch, width: 1.6),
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
        foregroundColor: Pal.action,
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
      fillColor: WidgetStateProperty.resolveWith(
        (s) =>
            s.contains(WidgetState.selected) ? Pal.action : Colors.transparent,
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: Pal.action,
      linearTrackColor: dark ? const Color(0xFF24374D) : Pal.tint,
      linearMinHeight: 6,
      circularTrackColor: dark ? const Color(0xFF24374D) : Pal.tint,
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
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: color ?? BauDesign.cream,
        borderRadius: borderRadius,
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: const [BauDesign.shadow],
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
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
              borderRadius: borderRadius,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: Padding(padding: padding, child: child),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: BauStitchPainter(
                    radius: radius > 8 ? radius - 2 : 2,
                  ),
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
        color: BauDesign.cream,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: const [BauDesign.shadow],
      ),
      child: CustomPaint(
        painter: const BauStitchPainter(radius: 18, inset: 5),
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
            decoration: const BoxDecoration(
              color: Pal.tint,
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
        gradient: Pal.gradient,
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

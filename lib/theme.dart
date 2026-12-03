import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoPageTransitionsBuilder;
import 'package:material_ui/material_ui.dart';

// Palette ispirata a TernaPlace (valori stimati dagli screenshot).
class Pal {
  static const navy = Color(0xFF14305E);
  static const blue = Color(0xFF0560AE);
  static const blueLight = Color(0xFF2B7FD0);
  static const cyan = Color(0xFF0E9AA7);
  static const green = Color(0xFF2E9B5B);
  static const darkGreen = Color(0xFF0B4D1C);
  static const orange = Color(0xFFE08A00);
  static const red = Color(0xFFB3261E);
  static const pink = Color(0xFFE0608F);
  static const sky = Color(0xFF3FA9DD);
  static const bg = Color(0xFFF2F5FA);
  static const tint = Color(0xFFE8F0FA);
  static const tintStrong = Color(0xFFD8E6F7);
  static const warnBg = Color(0xFFFFF4D1);
  static const warn = Color(0xFFA67C00);
  static const ink = Color(0xFF12203A);
  static const muted = Color(0xFF6B7A93);
  static const line = Color(0xFFE1E8F2);
  static const gradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0F2F63), blue],
  );
  static const softGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFF7FAFF), bg],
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

const _radiusCard = 18.0;

const cardShadow = [
  BoxShadow(color: Color(0x12102A56), blurRadius: 20, offset: Offset(0, 8)),
];

ThemeData buildTheme(bool dark) {
  final scheme = ColorScheme.fromSeed(
    seedColor: Pal.blue,
    primary: dark ? const Color(0xFF6CA8F5) : Pal.blue,
    secondary: Pal.cyan,
    brightness: dark ? Brightness.dark : Brightness.light,
  );
  final surface = dark ? const Color(0xFF172433) : Colors.white;
  final border = dark ? const Color(0xFF26374D) : Pal.line;
  final ink = dark ? Colors.white : Pal.ink;
  final muted = dark ? const Color(0xFF9FB0C6) : Pal.muted;
  final base = ThemeData(useMaterial3: true, colorScheme: scheme, fontFamily: 'Roboto');

  final textTheme = base.textTheme.apply(bodyColor: ink, displayColor: ink).copyWith(
        displaySmall: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, letterSpacing: -.6, height: 1.15),
        headlineMedium: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -.5, height: 1.2),
        headlineSmall: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -.3, height: 1.25),
        titleLarge: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: -.2),
        titleMedium: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600),
        titleSmall: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        bodyLarge: const TextStyle(fontSize: 15, height: 1.45),
        bodyMedium: const TextStyle(fontSize: 14, height: 1.45),
        bodySmall: TextStyle(fontSize: 12.5, height: 1.4, color: muted),
        labelLarge: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: .1),
        labelMedium: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
        labelSmall: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: .2),
      );

  final fieldBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(13),
    borderSide: BorderSide(color: border),
  );

  return ThemeData(
    useMaterial3: true,
    fontFamily: 'Roboto',
    colorScheme: scheme,
    textTheme: textTheme,
    scaffoldBackgroundColor: dark ? const Color(0xFF0E1621) : Pal.bg,
    canvasColor: surface,
    dividerColor: border,
    dividerTheme: DividerThemeData(color: border, thickness: 1, space: 1),
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (context) => Icon(Icons.chevron_left,
          color: dark ? Colors.white : Pal.blue, size: 32),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
    }),
    appBarTheme: AppBarTheme(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      foregroundColor: ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      toolbarHeight: 58,
      iconTheme: IconThemeData(color: dark ? Colors.white : Pal.blue),
      actionsIconTheme: const IconThemeData(color: Pal.blue),
      titleTextStyle: TextStyle(
          fontSize: 17.5, fontWeight: FontWeight.w700, color: ink, letterSpacing: -.2),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: surface,
      elevation: 0,
      height: 68,
      surfaceTintColor: Colors.transparent,
      indicatorColor: dark ? const Color(0xFF24374D) : Pal.tint,
      indicatorShape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
          size: 24, color: s.contains(WidgetState.selected) ? Pal.blue : muted)),
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
            fontSize: 12,
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
            color: s.contains(WidgetState.selected) ? Pal.blue : muted,
          )),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Pal.navy,
      elevation: 3,
      insetPadding: const EdgeInsets.all(16),
      contentTextStyle: const TextStyle(color: Colors.white, fontSize: 13.5, height: 1.35),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: border,
      dragHandleSize: const Size(42, 4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      elevation: 6,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      titleTextStyle: TextStyle(fontSize: 17.5, fontWeight: FontWeight.w700, color: ink),
      contentTextStyle: TextStyle(fontSize: 14, height: 1.45, color: muted),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: surface,
      selectedColor: dark ? const Color(0xFF24374D) : Pal.tint,
      checkmarkColor: Pal.blue,
      side: BorderSide(color: border),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      labelStyle: TextStyle(fontSize: 13, color: dark ? Colors.white : Pal.navy, fontWeight: FontWeight.w500),
      secondaryLabelStyle: TextStyle(
          fontSize: 13, color: dark ? Colors.white : Pal.navy, fontWeight: FontWeight.w700),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(999))),
    ),
    cardTheme: CardThemeData(
      color: surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shadowColor: Colors.transparent,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(_radiusCard),
        side: BorderSide(color: border),
      ),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: Pal.blue,
      titleTextStyle: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: Pal.ink),
      subtitleTextStyle: TextStyle(fontSize: 12.5, height: 1.35, color: muted),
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
      extendedTextStyle: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, letterSpacing: .2),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(16))),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? const Color(0xFF172433) : Colors.white,
      isDense: false,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      hintStyle: TextStyle(fontSize: 14, color: muted),
      labelStyle: TextStyle(fontSize: 13.5, color: muted),
      floatingLabelStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Pal.blue),
      prefixIconColor: dark ? const Color(0xFF9FB0C6) : Pal.muted,
      suffixIconColor: Pal.cyan,
      border: fieldBorder,
      enabledBorder: fieldBorder,
      disabledBorder: fieldBorder,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: Pal.blue, width: 1.6),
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
        backgroundColor: Pal.blue,
        foregroundColor: Colors.white,
        elevation: 0,
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: .1),
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(13))),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Pal.blue,
        side: const BorderSide(color: Pal.blue, width: 1.5),
        minimumSize: const Size(0, 46),
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 18),
        textStyle: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(13))),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: Pal.blue,
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(10))),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        textStyle: const WidgetStatePropertyAll(TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
        padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 14, vertical: 12)),
        shape: const WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(12)))),
        side: WidgetStatePropertyAll(BorderSide(color: border)),
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(5))),
      side: BorderSide(color: dark ? const Color(0xFF9FB0C6) : Pal.muted, width: 1.6),
      fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Pal.blue : Colors.transparent),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: Pal.blue,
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
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontSize: 19)),
              if (subtitle != null)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(subtitle!,
                      style: TextStyle(fontSize: 12.5, height: 1.35, color: Theme.of(context).hintColor)),
                ),
            ]),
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
    this.padding = const EdgeInsets.all(16),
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
        color: color ?? Theme.of(context).cardTheme.color,
        borderRadius: borderRadius,
        boxShadow: cardShadow,
      ),
      child: ClipRRect(borderRadius: borderRadius, child: Stack(children: [
        if (accent != null) Positioned(left: 0, top: 0, bottom: 0, width: 4, child: ColoredBox(color: accent!)),
        Material(
        color: Colors.transparent,
        borderRadius: borderRadius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
      ])),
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
        decoration: BoxDecoration(color: color.withValues(alpha: .12), shape: BoxShape.circle),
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
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 6),
          Text(label, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700)),
        ]),
      );
}

/// Gruppo di campi dentro una card, usato nei form.
class FormSection extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> children;
  const FormSection(this.title, {super.key, this.subtitle, required this.children});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      decoration: BoxDecoration(
        color: theme.cardTheme.color,
        borderRadius: BorderRadius.circular(_radiusCard),
        border: Border.all(color: theme.dividerColor),
        boxShadow: cardShadow,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.circle, size: 7, color: Pal.blue.withValues(alpha: .8)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(title,
                style: TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w700, color: Pal.blue, letterSpacing: .2)),
          ),
        ]),
        if (subtitle != null)
          Padding(
            padding: const EdgeInsets.only(top: 4, left: 15),
            child: Text(subtitle!,
                style: TextStyle(fontSize: 12, height: 1.35, color: theme.hintColor)),
          ),
        const SizedBox(height: 14),
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(height: 14),
          children[i],
        ],
      ]),
    );
  }
}

/// Stato vuoto: icona, titolo, messaggio e azione opzionale.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;
  const EmptyState({super.key, required this.icon, required this.title, this.message, this.action});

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
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(color: Pal.tint, shape: BoxShape.circle),
              child: Icon(icon, size: 30, color: Pal.blue.withValues(alpha: .8)),
            ),
            const SizedBox(height: 14),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Pal.ink)),
            if (message != null) ...[
              const SizedBox(height: 6),
              Text(message!,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, height: 1.4, color: Theme.of(context).hintColor)),
            ],
            if (action != null) ...[const SizedBox(height: 16), action!],
          ]),
        ),
      );
}

/// Fascia navy con titolo bianco e contenuto sopra (sezioni alternate).
class NavyBand extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget child;
  const NavyBand({super.key, required this.title, this.subtitle, required this.child});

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
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title,
                style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700)),
            if (subtitle != null)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(subtitle!,
                    style: TextStyle(color: Colors.white.withValues(alpha: .78), fontSize: 12.5)),
              ),
            const SizedBox(height: 14),
            child,
          ]),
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
        child: Text(text,
            style: const TextStyle(
                color: Pal.navy, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: .2)),
      );
}

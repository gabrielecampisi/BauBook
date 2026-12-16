import '../vet_maps.dart';

import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/services.dart' show SystemNavigator;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_file_image.dart';
import '../app_files.dart';
import '../bau_design.dart';
import '../appearance.dart';
import '../premium_purchases.dart';
import 'expenses_screen.dart';
import '../models.dart';
import '../store.dart';
import '../theme.dart';
import 'assistant_screen.dart';
import 'backup_screen.dart';
import 'dog_detail_screen.dart';
import 'dog_form_screen.dart';
import 'wizard_screen.dart';
import 'more_sheet.dart';
import 'home_boxes.dart';
import 'home_plus_shortcuts.dart';
import '../home_layout.dart';
import 'plus_home_layout_screen.dart';
import 'muffin_content_screen.dart';
import 'widget_overview_screen.dart';
import '../l10n.dart';
import '../review_prompt.dart';

class DogListScreen extends StatefulWidget {
  const DogListScreen({super.key});

  @override
  State<DogListScreen> createState() => _DogListScreenState();
}

class _DogListScreenState extends State<DogListScreen> {
  bool _reviewDialogOpen = false;
  bool _reviewPreviewShown = false;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: PremiumPurchases.instance,
    builder: (context, _) => _buildHome(context),
  );

  void _maybeAskReview(AppStore store) {
    if (_reviewDialogOpen) return;
    if (reviewPreviewEnabled) {
      if (_reviewPreviewShown) return;
    } else {
      if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
      if (!store.reviewPromptDue) return;
    }
    _reviewDialogOpen = true;
    if (reviewPreviewEnabled) _reviewPreviewShown = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) {
        _reviewDialogOpen = false;
        return;
      }
      await showReviewDialog(context);
      if (!reviewPreviewEnabled && mounted) {
        await store.markReviewPromptDone();
      }
      _reviewDialogOpen = false;
    });
  }

  Widget _buildHome(BuildContext context) {
    final store = context.watch<AppStore>();
    _maybeAskReview(store);
    if (!store.wizardCompleted &&
        (store.dogs.isEmpty || store.wizardInProgress)) {
      return const WizardScreen();
    }
    final today = DateTime.now();
    final d0 = DateTime(today.year, today.month, today.day);
    final overdue = store.dogs.fold<int>(0, (s, d) => s + d.overdue.length);
    final soon = store.dogs.fold<int>(
      0,
      (s, d) =>
          s +
          d.upcoming
              .where((e) => calendarDaysBetween(d0, e.nextDate!) <= 7)
              .length,
    );
    final plus = PremiumPurchases.instance.plusAccess;
    final confirmExit = !kIsWeb && store.confirmExit;
    final stats = _StatsStrip(store: store, soon: soon, overdue: overdue);
    Widget customize() => TextButton.icon(
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const PlusHomeLayoutScreen()),
      ),
      icon: const Icon(Icons.tune, size: 18),
      label: Text(l10n.homeLayoutTitle),
    );
    final home = Scaffold(
      backgroundColor: BauPalette.of(context).background,
      floatingActionButton: Semantics(
        button: true,
        label: 'Agent',
        child: _AgentButton(onTap: () => openAssistant(context)),
      ),
      body: Stack(
        children: [
          const Positioned.fill(child: BauBackdrop()),
          SafeArea(
            bottom: false,
            child: DefaultTextStyle(
              style: const TextStyle(
                fontFamily: 'Baloo2',
                color: BauDesign.brown,
                height: 1.2,
              ),
              child: LayoutBuilder(
                builder: (context, page) {
                  final pad = page.maxWidth >= 700 ? 24.0 : 10.0;
                  return ListView(
                    padding: EdgeInsets.fromLTRB(pad, 0, pad, 96),
                    children: [
                      BauHeaderBlock(
                        panel: stats,
                        onSettings: () => showMoreSheet(context),
                      ),
                      if (plus) ...[
                        if (store.backupDue) _backupReminder(context),
                        for (final section in store.homeLayout.order)
                          if (store.homeLayout.visible(section))
                            KeyedSubtree(
                              key: ValueKey(section),
                              child: _homeSection(
                                context,
                                store,
                                section,
                                page.maxWidth >= 760,
                              ),
                            ),
                        const SizedBox(height: 12),
                        Align(
                          alignment: Alignment.centerRight,
                          child: customize(),
                        ),
                      ] else ...[
                        const SizedBox(height: 18),
                        _FriendsHeader(
                          onAdd: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const DogFormScreen(),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        _FriendsList(dogs: store.dogs),
                        if (store.backupDue) _backupReminder(context),
                        HomeBoxes(
                          store: store,
                          wide: page.maxWidth >= 760,
                          onExpenses: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const ExpensesScreen(),
                            ),
                          ),
                        ),
                        if (store.dogs.isNotEmpty)
                          _QuickActions(
                            onParasite: () => showEntrySheet(
                              context,
                              null,
                              EntryType.parasite,
                              forAll: true,
                            ),
                            onContacts: () => _contacts(context),
                            onExpenses: () => _expenses(context),
                            onTherapies: () => _todayTherapies(context),
                          ),
                        const HomeMuffinContent(),
                      ],
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
    return PopScope(
      canPop: !confirmExit,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && confirmExit) _confirmExit(context);
      },
      child: home,
    );
  }

  Future<void> _confirmExit(BuildContext context) async {
    if (!context.mounted) return;
    final exit = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.msgVuoiUscireDaBauBook),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.msgAnnulla),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.msgEsci),
          ),
        ],
      ),
    );
    if (exit == true) await SystemNavigator.pop();
  }

  void _todayTherapies(BuildContext context) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => const WidgetOverviewScreen.todayTherapies(),
    ),
  );

  Widget _backupReminder(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 4),
    child: BauPanel(
      color: const Color(0xfffff6e2),
      radius: 20,
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      child: _BackupCard(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const BackupScreen()),
        ),
      ),
    ),
  );

  Widget _homeSection(
    BuildContext context,
    AppStore store,
    HomeSection section,
    bool wide,
  ) {
    switch (section) {
      case HomeSection.animals:
        return Column(
          children: [
            const SizedBox(height: 18),
            _FriendsHeader(
              onAdd: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const DogFormScreen()),
              ),
            ),
            const SizedBox(height: 10),
            _FriendsList(dogs: store.dogs),
          ],
        );
      case HomeSection.reminder:
      case HomeSection.activities:
      case HomeSection.expenses:
        return HomeBoxes(
          store: store,
          wide: wide,
          section: section,
          onExpenses: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const ExpensesScreen()),
          ),
        );
      case HomeSection.journal:
      case HomeSection.sitter:
      case HomeSection.advancedExpenses:
      case HomeSection.healthReport:
        return HomePlusShortcut(section: section);
      case HomeSection.quick:
        return store.dogs.isEmpty
            ? const SizedBox.shrink()
            : _QuickActions(
                onParasite: () => showEntrySheet(
                  context,
                  null,
                  EntryType.parasite,
                  forAll: true,
                ),
                onContacts: () => _contacts(context),
                onExpenses: () => _expenses(context),
                onTherapies: () => _todayTherapies(context),
              );
      case HomeSection.curiosity:
        return const HomeMuffinContent(showQuiz: false);
      case HomeSection.quiz:
        return const HomeMuffinContent(showCuriosity: false);
    }
  }
}

// ---------------------------------------------------------------------------
// Sfondo: acquerello azzurro, impronte e onda in basso.
// ---------------------------------------------------------------------------

// ---------------------------------------------------------------------------
// Testata: Muffin, wordmark, sottotitolo, impostazioni.
// ---------------------------------------------------------------------------

/// Testata + pannello statistiche: Muffin e' disegnato sopra il pannello e
/// le zampe lo sormontano leggermente.
class BauHeaderBlock extends StatelessWidget {
  final Widget panel;
  final VoidCallback? onSettings;
  const BauHeaderBlock({super.key, required this.panel, this.onSettings});

  /// Quanto le zampe affondano nel bordo superiore del pannello (frazione
  /// della dimensione di Muffin).
  static const pawOverlap = .045;

  /// Il PNG di Muffin ha ~4% di trasparenza sotto le zampe: la testata si
  /// dimensiona sul bordo visibile, cosi' le zampe appoggiano sul pannello.
  static const _muffinVisible = .96;

  static double muffinSize(double width) => width >= 900
      ? 210.0
      : width >= 600
      ? 184.0
      : (width * .40).clamp(136.0, 172.0);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final width = box.maxWidth;
      final muffin = muffinSize(width);
      final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
      final headerHeight =
          muffin * (_muffinVisible - pawOverlap) +
          12 * (scale - 1).clamp(0.0, 1.5);
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Column(
            children: [
              _Header(
                height: headerHeight,
                muffin: muffin,
                onSettings: onSettings,
              ),
              panel,
            ],
          ),
          Positioned(
            left: -width * .012,
            top: 0,
            width: muffin,
            height: muffin,
            child: IgnorePointer(
              child: Image.asset(
                'assets/muffin_home.webp',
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

class _Header extends StatelessWidget {
  final double height;
  final double muffin;
  final VoidCallback? onSettings;
  const _Header({
    required this.height,
    required this.muffin,
    required this.onSettings,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final width = box.maxWidth;
      final subtitleSize = width >= 600
          ? 14.5
          : width < 380
          ? 12.0
          : 13.0;
      return SizedBox(
        height: height,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: muffin - 2,
              right: 42,
              top: 2,
              bottom: 0,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 400),
                      child: const _Wordmark(),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: (width - muffin - 40).clamp(80.0, 520.0),
                        ),
                        child: _HeaderSubtitle(size: subtitleSize),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (onSettings != null)
              Positioned(
                right: 0,
                top: 4,
                child: _SettingsButton(onTap: onSettings!),
              ),
          ],
        ),
      );
    },
  );
}

/// Contorno bianco multiplo + ombra soffice, come nel template approvato.
List<Shadow> _outlineShadows({
  double spread = 1.6,
  double blur = 1.2,
  Color color = Colors.white,
  bool drop = true,
}) => [
  for (final o in const [
    Offset(-1, 0),
    Offset(1, 0),
    Offset(0, -1),
    Offset(0, 1),
    Offset(-.7, -.7),
    Offset(.7, -.7),
    Offset(-.7, .7),
    Offset(.7, .7),
  ])
    Shadow(
      color: color,
      offset: Offset(o.dx * spread, o.dy * spread),
      blurRadius: blur,
    ),
  if (drop)
    Shadow(
      color: const Color(0x33000000),
      offset: const Offset(0, 2.5),
      blurRadius: 3.5,
    ),
];

class _HeaderSubtitle extends StatelessWidget {
  final double size;
  const _HeaderSubtitle({required this.size});

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, box) => _build(context, box.maxWidth));

  Widget _build(BuildContext context, double maxWidth) {
    final full = l10n.msgIlLibrettoDigitaleDeiTuoiAmiciA;
    var text = full;
    final cut = full.indexOf(' digitale ');
    final probe = TextPainter(
      text: TextSpan(
        text: full,
        style: TextStyle(
          fontFamily: 'Baloo2',
          fontSize: size,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    // Con spazio sufficiente il sottotitolo sta su una riga sola.
    final fitsOneLine = probe.width + 26 <= maxWidth;
    if (cut >= 0 && !fitsOneLine) {
      text =
          '${full.substring(0, cut + ' digitale'.length)}\n'
          '${full.substring(cut + ' digitale '.length)}';
    }
    final boldIndex = text.indexOf('4 zampe');
    final spans = <InlineSpan>[];
    if (boldIndex >= 0) {
      spans.add(TextSpan(text: text.substring(0, boldIndex)));
      spans.add(
        TextSpan(
          text: text.substring(boldIndex, boldIndex + '4 zampe'.length),
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            color: Color(0xff4d230c),
          ),
        ),
      );
      spans.add(TextSpan(text: text.substring(boldIndex + 7)));
    } else {
      spans.add(TextSpan(text: text));
    }
    spans.add(
      const WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: Padding(
          padding: EdgeInsets.only(left: 4),
          child: Icon(
            Icons.favorite_border,
            size: 18,
            color: BauDesign.brown,
            shadows: [
              Shadow(
                color: Colors.white,
                offset: Offset(-1.2, 0),
                blurRadius: 1,
              ),
              Shadow(
                color: Colors.white,
                offset: Offset(1.2, 0),
                blurRadius: 1,
              ),
              Shadow(
                color: Colors.white,
                offset: Offset(0, -1.4),
                blurRadius: 1,
              ),
              Shadow(
                color: Colors.white,
                offset: Offset(0, 1.4),
                blurRadius: 1,
              ),
              Shadow(
                color: Color(0x33000000),
                offset: Offset(0, 2.5),
                blurRadius: 3,
              ),
            ],
          ),
        ),
      ),
    );
    return Text.rich(
      TextSpan(children: spans),
      textAlign: TextAlign.center,
      style: TextStyle(
        fontFamily: 'Baloo2',
        color: BauDesign.brown,
        fontSize: size,
        fontWeight: FontWeight.w700,
        height: 1.12,
        shadows: _outlineShadows(spread: 1.4, blur: 1),
      ),
    );
  }
}

/// Titolo con contorno bianco per restare leggibile sul cielo.
class _Outlined extends StatelessWidget {
  final String text;
  final double size;
  final FontWeight weight;
  const _Outlined(
    this.text, {
    required this.size,
    this.weight = FontWeight.w800,
  });

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontFamily: 'Baloo2',
      color: BauDesign.brown,
      fontSize: size,
      fontWeight: weight,
      height: 1.12,
      letterSpacing: -.2,
      shadows: _outlineShadows(spread: 1.7, blur: 1.1),
    ),
  );
}

class _Wordmark extends StatelessWidget {
  const _Wordmark();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final width = box.maxWidth;
      final wordmark = Image.asset(
        'assets/logo_baubook.png',
        width: width,
        fit: BoxFit.contain,
        semanticLabel: 'BauBook',
        excludeFromSemantics: false,
      );
      return Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Transform.translate(
            offset: const Offset(0, 4),
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 3.5, sigmaY: 3.5),
              child: ColorFiltered(
                colorFilter: const ColorFilter.mode(
                  Color(0x40000000),
                  BlendMode.srcIn,
                ),
                child: Image.asset(
                  'assets/logo_baubook.png',
                  width: width,
                  fit: BoxFit.contain,
                  excludeFromSemantics: true,
                ),
              ),
            ),
          ),
          wordmark,
        ],
      );
    },
  );
}

class _SettingsButton extends StatelessWidget {
  final VoidCallback onTap;
  const _SettingsButton({required this.onTap});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 40,
    height: 40,
    child: Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      child: Ink(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: BauPalette.of(context).surface(const Color(0xfff9efdd)),
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: const [
            BoxShadow(
              color: Color(0x33000000),
              blurRadius: 6,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: CustomPaint(
          painter: const _DashedCirclePainter(
            color: Color(0xffc9a375),
            inset: 5,
          ),
          child: Tooltip(
            message: l10n.msgImpostazioni,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: const Center(
                child: Icon(
                  Icons.settings_outlined,
                  size: 22,
                  color: BauDesign.brown,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _DashedCirclePainter extends CustomPainter {
  final Color color;
  final double inset;
  const _DashedCirclePainter({required this.color, required this.inset});

  @override
  void paint(Canvas canvas, Size size) {
    final radius = (size.shortestSide - inset * 2) / 2;
    final path = Path()
      ..addOval(
        Rect.fromCircle(center: size.center(Offset.zero), radius: radius),
      );
    final paint = Paint()
      ..color = color.withValues(alpha: .85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    for (final metric in path.computeMetrics()) {
      for (double d = 0; d < metric.length; d += 7) {
        canvas.drawPath(metric.extractPath(d, d + 3.6), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedCirclePainter old) =>
      old.color != color || old.inset != inset;
}

/// Elenco degli animali: una colonna sui telefoni, due sui display larghi.
class _FriendsList extends StatelessWidget {
  final List<Dog> dogs;
  const _FriendsList({required this.dogs});

  @override
  Widget build(BuildContext context) {
    if (dogs.isEmpty) return const _EmptyCard();
    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth < 760) {
          return Column(children: [for (final d in dogs) _FriendCard(dog: d)]);
        }
        final cols = box.maxWidth >= 1180 ? 3 : 2;
        final cellWidth = (box.maxWidth - 12 * (cols - 1)) / cols;
        return Wrap(
          spacing: 12,
          children: [
            for (final d in dogs)
              SizedBox(
                width: cellWidth,
                child: _FriendCard(dog: d),
              ),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Striscia statistiche: 4 riquadri tratteggiati.
// ---------------------------------------------------------------------------

class _StatsStrip extends StatelessWidget {
  final AppStore store;
  final int soon;
  final int overdue;
  const _StatsStrip({
    required this.store,
    required this.soon,
    required this.overdue,
  });

  int get _dogs => store.dogs.where((d) => d.type == AnimalType.dog).length;
  int get _cats => store.dogs.where((d) => d.type == AnimalType.cat).length;

  @override
  Widget build(BuildContext context) {
    final chips = <Widget>[
      if (_dogs > 0)
        _StatChip(
          image: 'assets/paw_dog.png',
          value: _dogs,
          label: l10n.dogCount(_dogs),
          background: BauPalette.of(context)
              .surfaceTint(const Color(0xffdff2fd)),
        ),
      if (_cats > 0)
        _StatChip(
          image: 'assets/paw_cat.png',
          value: _cats,
          label: l10n.catCount(_cats),
          background: BauPalette.of(context)
              .surfaceTint(const Color(0xffffe3ee)),
        ),
      if (soon > 0)
        _StatChip(
          icon: Icons.calendar_month,
          iconColor: BauDesign.action,
          value: soon,
          label: l10n.dueCount(soon),
          background: BauPalette.of(context)
              .surfaceTint(const Color(0xffd8f3ee)),
        ),
      if (overdue > 0)
        _StatChip(
          icon: Icons.warning_amber_rounded,
          iconColor: BauToastKind.warning.border,
          value: overdue,
          label: l10n.overdueCount(overdue),
          background: BauToastKind.warning.background,
        ),
    ];
    return SizedBox(
      width: double.infinity,
      child: BauPanel(
        color: const Color(0xfff7ead4),
        radius: 26,
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
        child: chips.isEmpty
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.msgBenvenutoInBauBook,
                    textAlign: TextAlign.center,
                    style: BauDesign.title.copyWith(
                      fontFamily: 'Baloo2',
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.msgAggiungiIlTuoPrimoAnimalePerIniziare,
                    textAlign: TextAlign.center,
                    style: BauDesign.body.copyWith(fontSize: 14),
                  ),
                ],
              )
            : LayoutBuilder(
                builder: (context, c) {
                  const gap = 8.0;
                  final half = (c.maxWidth - gap) / 2;
                  final big = MediaQuery.textScalerOf(context).scale(10) > 15;
                  final stacked = half < 104 || big;
                  final odd = chips.length.isOdd;
                  return Wrap(
                    alignment: WrapAlignment.center,
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (var i = 0; i < chips.length; i++)
                        SizedBox(
                          width:
                              stacked ||
                                  chips.length == 1 ||
                                  (odd && i == chips.length - 1)
                              ? c.maxWidth
                              : half,
                          child: chips[i],
                        ),
                    ],
                  );
                },
              ),
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  final IconData? icon;
  final Color? iconColor;
  final String? image;
  final int value;
  final String label;
  final Color background;
  const _StatChip({
    this.icon,
    this.iconColor,
    this.image,
    required this.value,
    required this.label,
    required this.background,
  });

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 54),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: Colors.white, width: 2),
      boxShadow: const [
        BoxShadow(
          color: Color(0x14000000),
          blurRadius: 4,
          offset: Offset(0, 2),
        ),
      ],
    ),
    child: Row(
      children: [
        Container(
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Color(0x1f000000),
                blurRadius: 4,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: image != null
              ? Image.asset(image!, width: 24, height: 24)
              : Icon(icon, size: 22, color: iconColor),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$value',
                maxLines: 1,
                style: const TextStyle(
                  fontFamily: 'Baloo2',
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                  color: BauDesign.brown,
                  height: 1,
                ),
              ),
              Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Color(0xff3e2a1c),
                  height: 1.1,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------
// Intestazione elenco animali e pulsante aggiungi.
// ---------------------------------------------------------------------------

class _FriendsHeader extends StatelessWidget {
  final VoidCallback onAdd;
  const _FriendsHeader({required this.onAdd});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final narrow =
          box.maxWidth < 345 || MediaQuery.textScalerOf(context).scale(12) > 15;
      final title = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset('assets/paw_dog.png', width: 35, height: 35),
          const SizedBox(width: 6),
          Flexible(
            child: _Outlined(
              l10n.msgIMieiAmici,
              size: 24,
              weight: FontWeight.w800,
            ),
          ),
        ],
      );
      if (narrow) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            title,
            const SizedBox(height: 8),
            _AddButton(onTap: onAdd, stretch: true),
          ],
        );
      }
      return Row(
        children: [
          Expanded(child: title),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 190),
            child: _AddButton(onTap: onAdd),
          ),
        ],
      );
    },
  );
}

class _AddButton extends StatelessWidget {
  final VoidCallback onTap;
  final bool stretch;
  const _AddButton({required this.onTap, this.stretch = false});

  @override
  Widget build(BuildContext context) {
    final child = Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: BauPalette.of(context).original
                ? const [Color(0xff4199ea), Color(0xff0d55a6)]
                : [
                    BauPalette.of(context).accent,
                    BauPalette.of(context).accentEnd,
                  ],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white, width: 2.5),
          boxShadow: const [
            BoxShadow(
              color: Color(0x40000000),
              blurRadius: 8,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisSize: stretch ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.add, size: 25, color: Colors.white),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    l10n.msgAggiungiAnimale,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Baloo2',
                      color: Colors.white,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      height: 1.1,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return stretch
        ? SizedBox(width: double.infinity, child: child)
        : ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: child,
          );
  }
}

// ---------------------------------------------------------------------------
// Card animale.
// ---------------------------------------------------------------------------

class DogAvatar extends StatelessWidget {
  final Dog dog;
  final double radius;
  const DogAvatar(this.dog, {super.key, this.radius = 30});

  @override
  Widget build(BuildContext context) {
    final side = radius * 2;
    final hasPhoto = dog.photoPath != null && appFileExists(dog.photoPath!);
    return Container(
      width: side,
      height: side,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(side * .30),
        boxShadow: const [
          BoxShadow(
            color: Color(0x22000000),
            blurRadius: 5,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(side * .26),
        child: Container(
          color: dog.type == AnimalType.cat
              ? const Color(0xffe4effb)
              : const Color(0xfff8e6df),
          child: !hasPhoto
              ? Padding(
                  padding: EdgeInsets.all(side * .13),
                  child: Image.asset(
                    dog.type == AnimalType.cat
                        ? 'assets/paw_cat.png'
                        : 'assets/paw_dog.png',
                    fit: BoxFit.contain,
                  ),
                )
              : AppFileImage(
                  path: dog.photoPath!,
                  fit: BoxFit.cover,
                  width: side,
                  height: side,
                ),
        ),
      ),
    );
  }
}

class _FriendCard extends StatelessWidget {
  final Dog dog;
  const _FriendCard({required this.dog});

  @override
  Widget build(BuildContext context) {
    // Prossima attività solo se entro 10 giorni (le scadute restano sempre).
    final now = DateTime.now();
    final limit = DateTime(
      now.year,
      now.month,
      now.day,
    ).add(const Duration(days: 10));
    final next = dog.upcoming
        .where((e) => !e.nextDate!.isAfter(limit))
        .firstOrNull;
    final expired = dog.overdue.firstOrNull;
    String label(Entry e) => e.displayTitle;
    final age = dog.age;
    // Regola colori della banda: rossa per le scadute, celeste per i maschi,
    // rosa per le femmine; neutra quando il sesso non è indicato.
    final accent = expired != null
        ? Pal.red
        : dog.sex == 'Maschio'
        ? const Color(0xff56b9ea)
        : dog.sex == 'Femmina'
        ? Pal.pink
        : const Color(0xffd8c3a5);
    return LayoutBuilder(
      builder: (context, box) {
        final scale = MediaQuery.textScalerOf(context).scale(12);
        final narrow = box.maxWidth < 350 || scale > 14.6;
        final badge = expired != null
            ? _StatusBadge(
                kind: _StatusKind.late,
                title: label(expired),
                detail: _distance(expired.nextDate!),
              )
            : next != null
            ? _StatusBadge(
                kind: _StatusKind.soon,
                title: label(next),
                detail: _distance(next.nextDate!),
              )
            : const _StatusBadge(kind: _StatusKind.ok, title: '', detail: '');
        final identity = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              children: [
                Flexible(
                  child: Text(
                    dog.displayName,
                    maxLines: narrow ? 2 : 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xff5e2b10),
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      height: 1.05,
                      letterSpacing: -.1,
                    ),
                  ),
                ),
                if (dog.sex == 'Maschio' || dog.sex == 'Femmina') ...[
                  const SizedBox(width: 5),
                  Icon(
                    dog.sex == 'Maschio' ? Icons.male : Icons.female,
                    size: 21,
                    color: dog.sex == 'Maschio'
                        ? const Color(0xff2b7fd0)
                        : const Color(0xffe0559a),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 2),
            Text(
              dog.breed.isEmpty ? l10n.msgMeticcio : dog.breed,
              maxLines: narrow ? 2 : 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xff4b3a2a),
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                height: 1.15,
              ),
            ),
            const SizedBox(height: 3),
            Row(
              children: [
                const Icon(
                  Icons.calendar_month,
                  size: 18,
                  color: BauDesign.action,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    age,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xff43362a),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      height: 1.1,
                    ),
                  ),
                ),
              ],
            ),
            if (narrow)
              Padding(
                padding: const EdgeInsets.only(top: 8, right: 4),
                child: Align(alignment: Alignment.centerLeft, child: badge),
              ),
          ],
        );
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: BauPalette.of(context).original
                ? const Color(0xfffdf6e7)
                : BauPalette.of(context).panel,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.white, width: 2.5),
            boxShadow: const [
              BoxShadow(
                color: Color(0x1f000000),
                blurRadius: 12,
                offset: Offset(0, 5),
              ),
              BoxShadow(
                color: Color(0x14000000),
                blurRadius: 2,
                offset: Offset(0, 1),
              ),
            ],
          ),
          child: CustomPaint(
            painter: BauStitchPainter(
              color: BauPalette.of(context).outline(const Color(0xffc9a375)),
              radius: 19.5,
              inset: 5.5,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(19.5),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  splashColor: accent.withValues(alpha: .22),
                  highlightColor: accent.withValues(alpha: .10),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => DogDetailScreen(dogId: dog.id),
                    ),
                  ),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          width: 8,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Color.lerp(accent, Colors.white, .25)!,
                                accent,
                              ],
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(9, 9, 10, 9),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: DogAvatar(
                              dog,
                              radius: box.maxWidth < 290 || scale > 20
                                  ? 30
                                  : 36,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: identity,
                          ),
                        ),
                        if (!narrow)
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 150),
                            child: Center(child: badge),
                          ),
                        const Padding(
                          padding: EdgeInsets.only(right: 4, left: 2),
                          child: BauChevron(),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

enum _StatusKind { late, soon, ok }

class _StatusBadge extends StatelessWidget {
  final _StatusKind kind;
  final String title;
  final String detail;
  const _StatusBadge({
    required this.kind,
    required this.title,
    required this.detail,
  });

  @override
  Widget build(BuildContext context) {
    final (bg, border, fg, icon, iconColor) = switch (kind) {
      _StatusKind.late => (
        BauToastKind.error.background,
        BauToastKind.error.border,
        BauToastKind.error.foreground,
        Icons.event_busy,
        const Color(0xffe01f1f),
      ),
      _StatusKind.soon => (
        const Color(0xffe2effc),
        const Color(0xffa7cdef),
        const Color(0xff0f5c9f),
        Icons.calendar_month,
        const Color(0xff1d7ac7),
      ),
      _StatusKind.ok => (
        BauToastKind.success.background,
        BauToastKind.success.border,
        BauToastKind.success.foreground,
        Icons.check_circle,
        const Color(0xff3da432),
      ),
    };
    final text = kind == _StatusKind.ok ? l10n.msgTuttoInRegola : title;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border, width: 1.6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 22, color: iconColor),
          const SizedBox(width: 5),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Baloo2',
                    fontSize: 12.5,
                    height: 1.12,
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
                if (kind != _StatusKind.ok)
                  Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Baloo2',
                      fontSize: 12.5,
                      height: 1.12,
                      fontWeight: FontWeight.w700,
                      color: fg,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard();

  @override
  Widget build(BuildContext context) {
    return BauPanel(
      color: const Color(0xfffdf6e7),
      radius: 20,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          const CircleAvatar(
            backgroundColor: Color(0xffffffff),
            child: Icon(Icons.pets, color: BauDesign.action),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.msgNessunAnimaleAncora,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: Color(0xff3e2a1c),
                  ),
                ),
                Text(
                  l10n.msgCreaIlLibrettoConAnagraficaVacciniTerapie,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xff4a4a4a),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const BackupScreen()),
                  ),
                  icon: const Icon(Icons.cloud_download_outlined, size: 18),
                  label: Text(l10n.msgRipristinaUnBackupEsistente),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Backup (dopo l'elenco) e azioni rapide.
// ---------------------------------------------------------------------------

class _BackupCard extends StatelessWidget {
  final VoidCallback onTap;
  const _BackupCard({required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      child: Row(
        children: [
          const IconBadge(Icons.cloud_upload_outlined, Pal.orange, size: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.msgFaiUnBackup,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: BauDesign.brown,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.msgNonPerdereFotoEDatiToccaPer,
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.35,
                    color: Pal.warn,
                  ),
                ),
              ],
            ),
          ),
          BauChevron(),
        ],
      ),
    ),
  );
}

class _QuickActions extends StatelessWidget {
  final VoidCallback onParasite;
  final VoidCallback onContacts;
  final VoidCallback onExpenses;
  final VoidCallback onTherapies;
  const _QuickActions({
    required this.onParasite,
    required this.onContacts,
    required this.onExpenses,
    required this.onTherapies,
  });

  @override
  Widget build(BuildContext context) {
    final tiles = [
      _Tile(
        icon: Icons.bug_report_outlined,
        label: l10n.msgAntiparassitarioATutti,
        onTap: onParasite,
      ),
      _Tile(
        icon: Icons.contacts_outlined,
        label: l10n.msgDatiProprietarioEVeterinario,
        onTap: onContacts,
      ),
      _Tile(icon: Icons.paid_outlined, label: l10n.msgSpese, onTap: onExpenses),
      _Tile(
        icon: Icons.medication_outlined,
        label: l10n.widgetTherapy,
        onTap: onTherapies,
      ),
    ];
    return BauPanel(
      margin: const EdgeInsets.fromLTRB(2, 8, 2, 0),
      color: const Color(0xffdff2fd),
      stitch: const Color(0xff7fbbe0),
      radius: 24,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.bolt_rounded,
                color: Color(0xfff0a500),
                size: 26,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  l10n.msgAzioniRapide,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xff3e2a1c),
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            l10n.msgRegistraQualcosaPerTuttiGliAnimali,
            style: const TextStyle(
              color: Color(0xff6b5a49),
              fontSize: 12.5,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 11),
          LayoutBuilder(
            builder: (context, box) {
              final narrow =
                  box.maxWidth < 300 ||
                  MediaQuery.textScalerOf(context).scale(12) > 14;
              if (narrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final tile in tiles)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 7),
                        child: tile,
                      ),
                  ],
                );
              }
              final columns = box.maxWidth < 520 ? 2 : 4;
              return Column(
                children: [
                  for (var start = 0; start < tiles.length; start += columns)
                    Padding(
                      padding: EdgeInsets.only(top: start == 0 ? 0 : 7),
                      child: IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final tile in tiles.skip(start).take(columns))
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 3,
                                  ),
                                  child: tile,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _Tile({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: BauPalette.of(context).surface(const Color(0xfffffdf7)),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Colors.white, width: 1.5),
      boxShadow: const [
        BoxShadow(
          color: Color(0x22000000),
          blurRadius: 4,
          offset: Offset(0, 2),
        ),
      ],
    ),
    child: CustomPaint(
      painter: BauStitchPainter(
        color: BauPalette.of(context).outline(const Color(0xffe0a96a)),
        radius: 14.5,
        inset: 4,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14.5),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 5),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: BauDesign.action, size: 28),
                const SizedBox(height: 6),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xff3e2a1c),
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _AgentButton extends StatelessWidget {
  final VoidCallback onTap;
  const _AgentButton({required this.onTap});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(3),
    decoration: const BoxDecoration(
      shape: BoxShape.circle,
      color: Colors.white,
      boxShadow: [
        BoxShadow(
          color: Color(0x33000000),
          blurRadius: 9,
          offset: Offset(0, 4),
        ),
      ],
    ),
    child: Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      child: Ink(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: BauPalette.of(context).actionGradient(
            const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xff2e88da), Color(0xff0a54a3)],
            ),
          ),
          border: Border.all(color: const Color(0xffc9ebff), width: 2),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: const SizedBox(
            width: 60,
            height: 60,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(
                      Icons.chat_bubble_outline,
                      color: Colors.white,
                      size: 24,
                    ),
                    Positioned(
                      right: -5,
                      top: -3,
                      child: Icon(
                        Icons.auto_awesome,
                        color: Color(0xffffd447),
                        size: 10,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 1),
                Text(
                  'Agent',
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    fontFamily: 'Baloo2',
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    height: 1.05,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// Dialoghi e azioni.
// ---------------------------------------------------------------------------

Future<void> _contacts(BuildContext context) async {
  final store = context.read<AppStore>();
  await Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => _ContactsScreen(store: store)),
  );
}

class _ContactsScreen extends StatefulWidget {
  final AppStore store;
  const _ContactsScreen({required this.store});
  @override
  State<_ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends State<_ContactsScreen> {
  late final List<String> initial;
  late final List<TextEditingController> fields;

  @override
  void initState() {
    super.initState();
    final last = widget.store.dogs.lastOrNull;
    initial = [
      last?.ownerName ?? widget.store.defaultOwnerName,
      last?.ownerPhone ?? widget.store.defaultOwnerPhone,
      last?.vetName ?? widget.store.defaultVetName,
      last?.vetPhone ?? widget.store.defaultVetPhone,
      last?.vetMobile ?? widget.store.defaultVetMobile,
      last?.vetAddress ?? widget.store.defaultVetAddress,
    ];
    fields = initial.map((v) => TextEditingController(text: v)).toList();
  }

  bool saving = false;
  @override
  void dispose() {
    for (final c in fields) {
      c.dispose();
    }
    super.dispose();
  }

  Widget field(int i, String label) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: TextField(
      controller: fields[i],
      keyboardType: i == 5
          ? TextInputType.streetAddress
          : i == 0 || i == 2
          ? TextInputType.name
          : TextInputType.phone,
      textCapitalization: TextCapitalization.words,
      decoration: InputDecoration(labelText: tr(label)),
    ),
  );
  Future<void> save() async {
    if (saving) return;
    setState(() => saving = true);
    try {
      final values = fields.map((c) => c.text.trim()).toList();
      // Se una sezione non è stata modificata, non sovrascrivere i dati individuali.
      final ownerChanged = values[0] != initial[0] || values[1] != initial[1];
      final vetChanged =
          values[2] != initial[2] ||
          values[3] != initial[3] ||
          values[4] != initial[4] ||
          values[5] != initial[5];
      await widget.store.setContactsForAll(
        owner: ownerChanged ? (values[0], values[1]) : null,
        vet: vetChanged ? (values[2], values[3], values[4]) : null,
        vetAddress: vetChanged ? values[5] : null,
      );
      if (!mounted) return;
      Navigator.pop(context);
    } catch (error) {
      if (mounted) {
        showSaveError(context, error);
        setState(() => saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: BauAppBar(title: l10n.msgDatiProprietarioEVeterinario),
    body: Stack(
      children: [
        const Positioned.fill(child: BauBackdrop()),
        SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: BauDesign.maxWidth),
              child: ListView(
                padding: const EdgeInsets.all(14),
                children: [
                  BauPanel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l10n.msgDatiProprietario, style: BauDesign.title),
                        field(0, 'Proprietario'),
                        field(1, 'Telefono (fisso)'),
                        const SizedBox(height: 20),
                        const Divider(),
                        const SizedBox(height: 10),
                        Text(l10n.msgDatiVeterinario, style: BauDesign.title),
                        field(2, 'Veterinario'),
                        field(3, 'Telefono (fisso)'),
                        field(4, 'Telefono (mobile)'),
                        field(5, 'Indirizzo veterinario'),
                        OutlinedButton.icon(
                          onPressed: () =>
                              openVetNavigation(context, fields[5].text),
                          icon: const Icon(Icons.directions),
                          label: Text(l10n.msgNavigazione),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          l10n.msgLeSezioniModificateSarannoAggiornatePerTutti,
                          style: BauDesign.body.copyWith(fontSize: 13),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: saving ? null : save,
                            child: BauSavingLabel(
                              saving: saving,
                              label: l10n.msgApplicaATutti,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

Future<void> _expenses(BuildContext context) async {
  final plus = PremiumPurchases.instance.plusAccess;
  final store = context.read<AppStore>();
  final dogs = List<Dog>.of(store.dogs);
  if (dogs.isEmpty) return;
  const all = '__all__';
  final id = dogs.length == 1 && !plus
      ? dogs.single.id
      : await showModalBottomSheet<String>(
          context: context,
          useSafeArea: true,
          builder: (c) => SafeArea(
            child: ListView(
              shrinkWrap: true,
              children: [
                if (plus) ...[
                  ListTile(
                    leading: const Icon(
                      Icons.pie_chart_outline,
                      color: BauDesign.action,
                    ),
                    title: Text(
                      l10n.msgTotale,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: Text(
                      l10n.msgTuttiGliAnimaliSpeseRaggruppatePerTipologia,
                    ),
                    onTap: () => Navigator.pop(c, all),
                  ),
                  const Divider(height: 1),
                ],
                for (final dog in dogs)
                  ListTile(
                    leading: DogAvatar(dog, radius: 20),
                    title: Text(dog.displayName),
                    subtitle: Text(dog.breed),
                    onTap: () => Navigator.pop(c, dog.id),
                  ),
              ],
            ),
          ),
        );
  if (!context.mounted || id == null) return;
  if (id == all) {
    if (!PremiumPurchases.instance.plusAccess) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ExpensesScreen()),
    );
    return;
  }
  final dog = store.dogs.where((d) => d.id == id).firstOrNull;
  if (dog != null) {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ExpensesScreen(dog: dog)),
    );
  }
}

/// Quanto manca (o da quanto è scaduto): "oggi", "domani", "tra 9 giorni".
String _distance(DateTime date) {
  final now = DateTime.now();
  final days = calendarDaysBetween(now, date);
  if (days == 0) return l10n.msgOggi_7efe2090;
  if (days == 1) return l10n.msgDomani;
  if (days == -1) return l10n.msgIeri;
  return days < 0 ? l10n.overdueDays(-days) : l10n.dueInDays(days);
}

import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import '../widget_bridge.dart';

import '../appearance.dart';
import '../bau_design.dart';
import '../l10n.dart';
import '../premium_purchases.dart';
import 'settings_layout.dart';
import 'plus_comparison_screen.dart';
import 'plus_expenses_screen.dart';
import 'plus_appearance_screen.dart';
import 'plus_health_screen.dart';
import 'plus_journal_screen.dart';
import 'plus_pet_sitter_screen.dart';
import 'plus_widget_settings_screen.dart';
import 'plus_home_layout_screen.dart';

/// Schermata di BauBook Plus: prezzo e acquisto dallo store prima dell'acquisto,
/// vetrina delle funzioni sbloccate dopo l'acquisto.
class PremiumScreen extends StatefulWidget {
  const PremiumScreen({super.key});

  @override
  State<PremiumScreen> createState() => _PremiumScreenState();
}

class _PremiumScreenState extends State<PremiumScreen> {
  final purchases = PremiumPurchases.instance;

  @override
  void initState() {
    super.initState();
    // Su iOS il prodotto Plus non è ancora configurato; sul web non esiste
    // uno store: in entrambi i casi nessuna query.
    if (storeSupported && !plusAndroidOnly && !purchases.plusAccess) {
      purchases.refresh();
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: purchases,
    builder: (context, _) => SettingsPageLayout(
      title: 'BauBook Plus',
      children: (width, scale) =>
          purchases.plusAccess ? _unlocked(scale) : _store(scale),
    ),
  );

  /// Vetrina delle funzioni attive: testata Plus e schede delle funzioni.
  List<Widget> _unlocked(double scale) => [
    SettingsHero(
      asset: 'assets/muffin_plus.webp',
      size: 122 * scale,
      visibleBottom: .99,
      muffinOffset: 6,
      child: _PlusHero(scale: scale),
    ),
    SizedBox(height: 16 * scale),
    Padding(
      padding: EdgeInsets.symmetric(horizontal: 4 * scale),
      child: Row(
        children: [
          Icon(
            Icons.auto_awesome_rounded,
            size: 19 * scale,
            color: const Color(0xffd9930b),
          ),
          SizedBox(width: 7 * scale),
          Expanded(
            child: Text(
              l10n.plusHubTitle,
              style: BauDesign.title.copyWith(
                fontFamily: 'Baloo2',
                fontSize: 19 * scale,
                fontWeight: FontWeight.w800,
                height: 1.15,
                color: BauPalette.of(context).original
                    ? BauDesign.brown
                    : BauPalette.of(context).backgroundInk,
              ),
            ),
          ),
        ],
      ),
    ),
    SizedBox(height: 8 * scale),
    _grid(_features(), scale),
  ];

  /// Una colonna sui telefoni, due sui tablet e nel browser.
  Widget _grid(List<_PlusFeature> features, double scale) => LayoutBuilder(
    builder: (context, box) {
      final columns = box.maxWidth >= 700 ? 2 : 1;
      return Column(
        children: [
          for (var i = 0; i < features.length; i += columns)
            Padding(
              padding: EdgeInsets.only(bottom: 10 * scale),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (
                      var j = i;
                      j < i + columns && j < features.length;
                      j++
                    ) ...[
                      if (j > i) SizedBox(width: 10 * scale),
                      Expanded(
                        child: _PlusFeatureCard(
                          key: ValueKey('plus-feature-${features[j].id}'),
                          feature: features[j],
                          scale: scale,
                        ),
                      ),
                    ],
                    // L'ultima riga resta larga come le altre.
                    for (var k = features.length; k < i + columns; k++) ...[
                      SizedBox(width: 10 * scale),
                      const Expanded(child: SizedBox()),
                    ],
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );

  /// Schermata d'acquisto: prezzo dello store, acquisto, ripristino.
  List<Widget> _store(double scale) => [
    SettingsHero(
      asset: 'assets/muffin_plus.webp',
      size: 118 * scale,
      visibleBottom: .99,
      muffinOffset: 6,
      child: BauPanel(
        color: const Color(0xffdff2fd),
        stitch: const Color(0xff7fbbe0),
        radius: 24,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              plusPreview
                  ? l10n.plusWebPreview
                  : !storeSupported
                  ? l10n.premiumOnlyMobile
                  : premiumTestVisible
                  ? l10n.premiumTestNotice
                  : plusAndroidOnly
                  ? l10n.plusAvailableAndroidOnly
                  : l10n.plusInfoOneTime,
              style: BauDesign.body,
            ),
            if (purchases.loading)
              const Center(child: CircularProgressIndicator()),
            if (purchases.product case final product?) ...[
              Text(product.title, style: BauDesign.title),
              Text(product.description, style: BauDesign.body),
              Text(product.price, style: BauDesign.title),
            ],
            if (purchases.owned) Text(l10n.premiumOwned),
            if (purchases.pending) Text(l10n.premiumPending),
            if (purchases.cancelled) Text(l10n.premiumCancelled),
            if (purchases.failed && purchases.product != null)
              Text(l10n.premiumError),
            if (storeSupported &&
                !plusPreview &&
                !plusAndroidOnly &&
                !purchases.loading &&
                purchases.product == null)
              Text(l10n.premiumUnavailable),
            const SizedBox(height: 10),
            const CompareVersionsButton(key: ValueKey('premium-compare')),
          ],
        ),
      ),
    ),
    const SizedBox(height: 12),
    for (final feature in _features()) ...[
      BauPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(feature.title, style: BauDesign.title),
            const SizedBox(height: 6),
            Text(feature.description, style: BauDesign.body),
            const SizedBox(height: 6),
            Text(l10n.plusAccessRequired, style: BauDesign.body),
          ],
        ),
      ),
      const SizedBox(height: 12),
    ],
    if (storeSupported && !plusPreview && !plusAndroidOnly) ...[
      if (!purchases.owned && purchases.product != null && !purchases.pending)
        BauPrimaryButton(
          label: l10n.premiumBuy,
          leading: Icons.shopping_cart_outlined,
          onTap: purchases.busy || purchases.loading ? null : purchases.buy,
        ),
      TextButton(
        onPressed: purchases.busy || purchases.loading
            ? null
            : purchases.restore,
        child: Text(l10n.premiumRestore),
      ),
      TextButton(
        onPressed: purchases.busy || purchases.loading
            ? null
            : purchases.refresh,
        child: Text(l10n.premiumRetry),
      ),
    ],
  ];

  /// Funzioni sbloccate, nell'ordine in cui compaiono nella vetrina.
  List<_PlusFeature> _features() => [
    _PlusFeature(
      id: 'expenses',
      icon: Icons.bar_chart_rounded,
      title: l10n.plusExpenseTitle,
      description: l10n.plusExpenseDescription,
      screen: (_) => const PlusExpensesScreen(),
    ),
    _PlusFeature(
      id: 'appearance',
      icon: Icons.palette_outlined,
      title: l10n.plusAppearanceTitle,
      description: l10n.plusAppearanceDescription,
      screen: (_) => const PlusAppearanceScreen(),
    ),
    _PlusFeature(
      id: 'health',
      icon: Icons.monitor_heart_outlined,
      title: l10n.healthReportTitle,
      description: l10n.healthReportDescription,
      screen: (_) => const PlusHealthScreen(),
    ),
    _PlusFeature(
      id: 'journal',
      icon: Icons.menu_book_outlined,
      title: l10n.journalTitle,
      description: l10n.journalDescription,
      screen: (_) => const PlusJournalScreen(),
    ),
    _PlusFeature(
      id: 'sitter',
      icon: Icons.assignment_ind_outlined,
      title: l10n.sitterTitle,
      description: l10n.sitterDescription,
      screen: (_) => const PlusPetSitterScreen(),
    ),
    if (WidgetBridge.supported || kIsWeb)
      _PlusFeature(
        id: 'widgets',
        icon: Icons.widgets_outlined,
        title: l10n.widgetSettingsTitle,
        description: l10n.widgetSettingsDescription,
        screen: (_) => const PlusWidgetSettingsScreen(),
      ),
    _PlusFeature(
      id: 'home',
      icon: Icons.tune,
      title: l10n.homeLayoutTitle,
      description: l10n.homeLayoutHint,
      screen: (_) => const PlusHomeLayoutScreen(),
    ),
  ];
}

class _PlusFeature {
  const _PlusFeature({
    required this.id,
    required this.icon,
    required this.title,
    required this.description,
    required this.screen,
  });

  final String id;
  final IconData icon;
  final String title;
  final String description;
  final WidgetBuilder screen;
}

/// Testata della vetrina: sigillo Plus, stato attivo e Muffin.
class _PlusHero extends StatelessWidget {
  const _PlusHero({required this.scale});

  final double scale;

  static const _gold = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xffffd874), Color(0xfff0b02c)],
  );

  @override
  Widget build(BuildContext context) => BauPanel(
    key: const ValueKey('plus-hub-hero'),
    color: const Color(0xffdff2fd),
    stitch: const Color(0xff7fbbe0),
    radius: 28 * scale,
    padding: EdgeInsets.all(16 * scale),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6 * scale,
          runSpacing: 6 * scale,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: 10 * scale,
                vertical: 3 * scale,
              ),
              decoration: BoxDecoration(
                gradient: _gold,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: Colors.white, width: 1.5),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x33b87a00),
                    blurRadius: 6,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.workspace_premium_rounded,
                    size: 15 * scale,
                    color: BauDesign.brown,
                  ),
                  SizedBox(width: 4 * scale),
                  Text(
                    'Plus',
                    style: TextStyle(
                      fontFamily: 'Baloo2',
                      fontSize: 14 * scale,
                      fontWeight: FontWeight.w800,
                      height: 1.15,
                      color: BauDesign.brown,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: 9 * scale,
                vertical: 3 * scale,
              ),
              decoration: BoxDecoration(
                color: const Color(0xffe7f6da),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: const Color(0xffaed891), width: 1.5),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.check_circle_rounded,
                    size: 14 * scale,
                    color: const Color(0xff2d7b1d),
                  ),
                  SizedBox(width: 4 * scale),
                  Text(
                    l10n.plusActive,
                    style: TextStyle(
                      fontFamily: 'Baloo2',
                      fontSize: 13.5 * scale,
                      fontWeight: FontWeight.w800,
                      height: 1.15,
                      color: const Color(0xff2d7b1d),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: 8 * scale),
        Text(
          l10n.plusHubThanks,
          style: BauDesign.title.copyWith(
            fontFamily: 'Baloo2',
            fontSize: 24 * scale,
            fontWeight: FontWeight.w800,
            height: 1.15,
            color: BauDesign.brown,
          ),
        ),
        SizedBox(height: 4 * scale),
        Text(
          plusPreview ? l10n.plusWebPreview : l10n.plusHubHint,
          style: BauDesign.body.copyWith(fontSize: 13.5 * scale, height: 1.3),
        ),
      ],
    ),
  );
}

/// Scheda di una funzione attiva: icona, titolo, descrizione e invito ad aprire.
class _PlusFeatureCard extends StatelessWidget {
  const _PlusFeatureCard({
    super.key,
    required this.feature,
    required this.scale,
  });

  final _PlusFeature feature;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final palette = BauPalette.of(context);
    final surface = palette.surface(BauDesign.cream);
    final corner = palette.corner(24 * scale);
    final hint = Color.lerp(surface, palette.accent, .12)!;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(corner),
        boxShadow: palette.shadows(const [BauDesign.shadow]),
      ),
      child: Material(
        color: surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(corner),
          side: const BorderSide(color: Colors.white, width: 2),
        ),
        child: InkWell(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: feature.screen),
          ),
          child: CustomPaint(
            painter: BauStitchPainter(
              radius: corner,
              color: palette.surfaceOutline(BauDesign.cream, BauDesign.stitch),
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                12 * scale,
                12 * scale,
                10 * scale,
                12 * scale,
              ),
              child: Row(
                children: [
                  Container(
                    width: 52 * scale,
                    height: 52 * scale,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [palette.accent, palette.accentEnd],
                      ),
                      borderRadius: BorderRadius.circular(17 * scale),
                      border: Border.all(color: Colors.white, width: 2),
                      boxShadow: palette.shadows(const [BauDesign.shadow]),
                    ),
                    child: Icon(
                      feature.icon,
                      size: 26 * scale,
                      color: palette.accentInk,
                    ),
                  ),
                  SizedBox(width: 12 * scale),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          feature.title,
                          style: BauDesign.title.copyWith(
                            fontFamily: 'Baloo2',
                            fontSize: 17 * scale,
                            fontWeight: FontWeight.w800,
                            height: 1.15,
                          ),
                        ),
                        SizedBox(height: 3 * scale),
                        Text(
                          feature.description,
                          style: BauDesign.body.copyWith(
                            fontSize: 13.5 * scale,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: 8 * scale),
                  Container(
                    width: 32 * scale,
                    height: 32 * scale,
                    decoration: BoxDecoration(
                      color: hint,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: Icon(
                      Icons.chevron_right_rounded,
                      size: 22 * scale,
                      color: palette.accent,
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
}

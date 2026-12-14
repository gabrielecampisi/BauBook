import 'package:material_ui/material_ui.dart';

import '../appearance.dart';
import '../bau_design.dart';
import '../l10n.dart';
import '../premium_purchases.dart';
import 'premium_screen.dart';
import 'plus_comparison_screen.dart';
import 'settings_layout.dart';

/// Pagina informativa per chi non ha ancora acquistato BauBook Plus.
///
/// Elenca le funzioni aggiuntive con alcune anteprime reali delle schermate e
/// apre la schermata di acquisto dello store. Le funzioni Free restano invariate.
class PlusInfoScreen extends StatelessWidget {
  const PlusInfoScreen({super.key});

  static const _previews = [
    ('assets/plus/plus_expenses.png', Icons.bar_chart_rounded),
    ('assets/plus/plus_health.png', Icons.monitor_heart_outlined),
    ('assets/plus/plus_journal.png', Icons.menu_book_outlined),
    ('assets/plus/plus_sitter.png', Icons.assignment_ind_outlined),
    ('assets/plus/plus_appearance.png', Icons.palette_outlined),
    ('assets/plus/plus_home.png', Icons.tune),
  ];

  void _openPurchase(BuildContext context) => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const PremiumScreen()),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: PremiumPurchases.instance,
    builder: (context, _) {
      final purchases = PremiumPurchases.instance;
      final active = purchases.plusAccess || purchases.owned;
      final androidOnly = plusAndroidOnly;
      final notice = active
          ? null
          : androidOnly
          ? l10n.plusAvailableAndroidOnly
          : !storeSupported
          ? l10n.premiumOnlyMobile
          : null;
      return SettingsPageLayout(
        title: l10n.plusInfoTitle,
        children: (width, scale) {
          final previewWidth = (width * .36).clamp(126.0, 172.0) * scale;
          final features = <(IconData, String, String)>[
            (
              Icons.bar_chart_rounded,
              l10n.plusExpenseTitle,
              l10n.plusExpenseDescription,
            ),
            (
              Icons.monitor_heart_outlined,
              l10n.healthReportTitle,
              l10n.healthReportDescription,
            ),
            (
              Icons.menu_book_outlined,
              l10n.journalTitle,
              l10n.journalDescription,
            ),
            (
              Icons.assignment_ind_outlined,
              l10n.sitterTitle,
              l10n.sitterDescription,
            ),
            (
              Icons.palette_outlined,
              l10n.plusAppearanceTitle,
              l10n.plusAppearanceDescription,
            ),
            (
              Icons.widgets_outlined,
              l10n.widgetSettingsTitle,
              l10n.widgetSettingsDescription,
            ),
            (Icons.tune, l10n.homeLayoutTitle, l10n.homeLayoutHint),
          ];
          final previewLabels = [
            l10n.plusExpenseTitle,
            l10n.healthReportTitle,
            l10n.journalTitle,
            l10n.sitterTitle,
            l10n.plusAppearanceTitle,
            l10n.homeLayoutTitle,
          ];
          return [
            SettingsHero(
              asset: 'assets/muffin_plus.webp',
              size: 128 * scale,
              visibleBottom: .99,
              muffinOffset: 7,
              child: BauPanel(
                key: const ValueKey('plus-info-intro'),
                color: const Color(0xffffefd3),
                stitch: const Color(0xffed971f),
                radius: 24 * scale,
                padding: EdgeInsets.all(16 * scale),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.auto_awesome_rounded,
                          color: const Color(0xfff6ad00),
                          size: 22 * scale,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            l10n.plusInfoOneTime,
                            style: BauDesign.title.copyWith(
                              fontSize: 15 * scale,
                              color: BauDesign.brown,
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 8 * scale),
                    Text(
                      l10n.plusInfoIntro,
                      style: BauDesign.body.copyWith(
                        fontSize: 14.5 * scale,
                        height: 1.3,
                      ),
                    ),
                    SizedBox(height: 12 * scale),
                    if (active)
                      Text(
                        purchases.owned
                            ? l10n.premiumOwned
                            : l10n.plusWebPreview,
                        key: const ValueKey('plus-info-owned'),
                        style: BauDesign.title,
                      )
                    else if (notice != null)
                      Row(
                        key: const ValueKey('plus-info-android-only'),
                        children: [
                          Icon(
                            androidOnly
                                ? Icons.phone_android
                                : Icons.open_in_browser,
                            size: 20 * scale,
                            color: const Color(0xff0f7bd4),
                          ),
                          SizedBox(width: 8 * scale),
                          Expanded(
                            child: Text(
                              notice,
                              style: BauDesign.body.copyWith(
                                fontSize: 13.5 * scale,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xff0b5f9e),
                              ),
                            ),
                          ),
                        ],
                      )
                    else ...[
                      BauPrimaryButton(
                        key: const ValueKey('plus-info-buy'),
                        label: l10n.plusInfoBuy,
                        leading: Icons.shopping_bag_outlined,
                        onTap: () => _openPurchase(context),
                      ),
                      SizedBox(height: 4 * scale),
                      Center(
                        child: TextButton(
                          key: const ValueKey('plus-info-restore'),
                          onPressed: () => _openPurchase(context),
                          child: Text(l10n.plusInfoRestore),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    const CompareVersionsButton(
                      key: ValueKey('plus-info-compare'),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: 10 * scale),
            Padding(
              padding: EdgeInsets.fromLTRB(6 * scale, 0, 6 * scale, 8 * scale),
              child: Text(
                l10n.plusInfoPreview,
                style: BauDesign.title.copyWith(fontSize: 18 * scale),
              ),
            ),
            SizedBox(
              height: previewWidth * 16 / 9 + 34 * scale,
              child: ListView.separated(
                key: const ValueKey('plus-info-previews'),
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.symmetric(horizontal: 2 * scale),
                itemCount: _previews.length,
                separatorBuilder: (_, _) => SizedBox(width: 10 * scale),
                itemBuilder: (context, index) {
                  final (asset, icon) = _previews[index];
                  return SizedBox(
                    width: previewWidth,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16 * scale),
                              border: Border.all(
                                color: BauDesign.stitch,
                                width: 2,
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Image.asset(
                              asset,
                              fit: BoxFit.cover,
                              alignment: Alignment.topCenter,
                              excludeFromSemantics: true,
                              errorBuilder: (_, _, _) => ColoredBox(
                                color: BauDesign.cream,
                                child: Center(
                                  child: Icon(
                                    icon,
                                    color: BauDesign.brown,
                                    size: 34 * scale,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(height: 4 * scale),
                        Text(
                          previewLabels[index],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: BauDesign.body.copyWith(
                            fontSize: 11.5 * scale,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            SizedBox(height: 12 * scale),
            Padding(
              padding: EdgeInsets.fromLTRB(6 * scale, 0, 6 * scale, 8 * scale),
              child: Text(
                l10n.plusInfoIncluded,
                style: BauDesign.title.copyWith(fontSize: 18 * scale),
              ),
            ),
            BauPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (index, feature) in features.indexed) ...[
                    if (index > 0)
                      Padding(
                        padding: EdgeInsets.symmetric(vertical: 10 * scale),
                        child: const Divider(height: 1),
                      ),
                    _FeatureRow(
                      icon: feature.$1,
                      title: feature.$2,
                      description: feature.$3,
                      scale: scale,
                    ),
                  ],
                ],
              ),
            ),
            SizedBox(height: 14 * scale),
            if (!active && notice == null)
              BauPrimaryButton(
                key: const ValueKey('plus-info-buy-bottom'),
                label: l10n.plusInfoBuy,
                leading: Icons.shopping_bag_outlined,
                onTap: () => _openPurchase(context),
              ),
            SizedBox(height: 10 * scale),
            Text(
              l10n.plusInfoFreeNote,
              textAlign: TextAlign.center,
              style: BauDesign.body.copyWith(
                fontSize: 12.5 * scale,
                color: BauDesign.brown.withValues(alpha: .8),
              ),
            ),
          ];
        },
      );
    },
  );
}

class _FeatureRow extends StatelessWidget {
  const _FeatureRow({
    required this.icon,
    required this.title,
    required this.description,
    required this.scale,
  });

  final IconData icon;
  final String title;
  final String description;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final palette = BauPalette.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38 * scale,
          height: 38 * scale,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [palette.accent, palette.accentEnd],
            ),
            borderRadius: BorderRadius.circular(12 * scale),
          ),
          child: Icon(icon, color: Colors.white, size: 21 * scale),
        ),
        SizedBox(width: 12 * scale),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: BauDesign.title.copyWith(fontSize: 15.5 * scale),
              ),
              SizedBox(height: 2 * scale),
              Text(
                description,
                style: BauDesign.body.copyWith(fontSize: 13 * scale),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

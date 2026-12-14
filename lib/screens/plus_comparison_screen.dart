import 'package:material_ui/material_ui.dart';

import '../appearance.dart';
import '../bau_design.dart';
import '../l10n.dart';
import '../premium_purchases.dart';
import 'settings_layout.dart';

/// Secondary action available without starting a purchase or requiring Plus.
class CompareVersionsButton extends StatelessWidget {
  const CompareVersionsButton({super.key});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      ),
      icon: const Icon(Icons.compare_arrows_rounded),
      label: Text(l10n.plusCompareVersions, textAlign: TextAlign.center),
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const PlusComparisonScreen()),
      ),
    ),
  );
}

class PlusComparisonScreen extends StatelessWidget {
  const PlusComparisonScreen({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: PremiumPurchases.instance,
    builder: (context, _) {
      final price = PremiumPurchases.instance.product?.price;
      final features = <(String, bool)>[
        (l10n.plusCompareUnlimitedPets, true),
        (l10n.plusCompareHealthBook, true),
        (l10n.widgetTherapy, true),
        (l10n.plusCompareWeightAttachments, true),
        (l10n.msgEsportaLibrettoPDF, true),
        (l10n.msgBackupERipristino, true),
        (l10n.msgQRDiEmergenza, true),
        (l10n.msgAssistenteAIOpzionale, true),
        (l10n.muffinCuriosities, true),
        (l10n.muffinQuiz, true),
        (l10n.plusCompareIndividualExpenses, true),
        (l10n.msgSpeseRecenti, false),
        (l10n.plusCompareAllExpenses, false),
        (l10n.plusCompareExpenseDetails, false),
        (l10n.healthReportTitle, false),
        (l10n.journalTitle, false),
        (l10n.sitterTitle, false),
        (l10n.plusCompareThemes, false),
        (l10n.homeLayoutTitle, false),
        (l10n.plusCompareAndroidWidgets, false),
      ];
      return SettingsPageLayout(
        title: l10n.plusCompareVersions,
        children: (width, scale) => [
          SettingsHero(
            asset: 'assets/muffin_home.webp',
            size: 128 * scale,
            visibleBottom: .99,
            muffinOffset: 7,
            child: BauPanel(
              color: const Color(0xffdff2fd),
              stitch: const Color(0xff7fbbe0),
              padding: EdgeInsets.all(12 * scale),
              child: _ComparisonRow(
                label: Text(
                  l10n.plusCompareFeature,
                  style: BauDesign.title.copyWith(fontSize: 15 * scale),
                ),
                free: _VersionHeading(
                  name: 'Free',
                  details: l10n.plusCompareFreePrice,
                  scale: scale,
                ),
                plus: _VersionHeading(
                  name: 'Plus',
                  details: [?price, l10n.plusInfoOneTime].join('\n'),
                  scale: scale,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          BauPanel(
            padding: EdgeInsets.all(12 * scale),
            child: Column(
              children: [
                for (final (index, feature) in features.indexed) ...[
                  if (index > 0) const Divider(height: 1),
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 8 * scale),
                    child: _ComparisonRow(
                      label: Text(
                        feature.$1,
                        style: BauDesign.body.copyWith(
                          fontSize: 14 * scale,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      free: _Included(included: feature.$2, version: 'Free'),
                      plus: const _Included(included: true, version: 'Plus'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      );
    },
  );
}

class _ComparisonRow extends StatelessWidget {
  const _ComparisonRow({
    required this.label,
    required this.free,
    required this.plus,
  });

  final Widget label;
  final Widget free;
  final Widget plus;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(flex: 5, child: label),
      const SizedBox(width: 6),
      Expanded(flex: 2, child: free),
      const SizedBox(width: 6),
      Expanded(flex: 2, child: plus),
    ],
  );
}

class _VersionHeading extends StatelessWidget {
  const _VersionHeading({
    required this.name,
    required this.details,
    required this.scale,
  });

  final String name;
  final String details;
  final double scale;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        name,
        textAlign: TextAlign.center,
        style: BauDesign.title.copyWith(fontSize: 17 * scale),
      ),
      const SizedBox(height: 2),
      Text(
        details,
        textAlign: TextAlign.center,
        style: BauDesign.body.copyWith(fontSize: 12 * scale),
      ),
    ],
  );
}

class _Included extends StatelessWidget {
  const _Included({required this.included, required this.version});
  final bool included;
  final String version;

  @override
  Widget build(BuildContext context) {
    final palette = BauPalette.of(context);
    final ink = palette.original ? BauDesign.brown : palette.panelInk;
    final status = included
        ? l10n.plusCompareIncluded
        : l10n.plusCompareNotIncluded;
    return Semantics(
      label: '$version: $status',
      child: ExcludeSemantics(
        child: Icon(
          included ? Icons.check_circle_outline : Icons.remove_circle_outline,
          color: included && palette.original ? const Color(0xff267b46) : ink,
          size: 23,
        ),
      ),
    );
  }
}

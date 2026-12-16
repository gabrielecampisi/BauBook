import 'package:material_ui/material_ui.dart';

import '../appearance.dart';
import '../bau_design.dart';
import '../l10n.dart';
import 'settings_layout.dart';
import 'family_account_screen.dart';

/// Explicit build-time preview only. Never grants entitlements or enables sync.
const familyPreviewEnabled = bool.fromEnvironment('BAUBOOK_FAMILY_PREVIEW');

class FamilyInfoScreen extends StatelessWidget {
  const FamilyInfoScreen({super.key});

  static const violet = Color(0xff7546a9);
  static const lavender = Color(0xfff0e2fc);
  static const stitch = Color(0xffb391d8);

  @override
  Widget build(BuildContext context) => SettingsPageLayout(
    title: 'BauBook Family',
    children: (width, scale) => [
      SettingsHero(
        asset: 'assets/muffin_family.webp',
        size: 170 * scale,
        visibleBottom: .99,
        child: BauPanel(
          key: const ValueKey('family-info-intro'),
          color: lavender,
          stitch: stitch,
          padding: EdgeInsets.all(18 * scale),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.familyPreviewLabel,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: BauPalette.of(context).original
                      ? violet
                      : BauPalette.of(context).accent,
                  fontSize: 13 * scale,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(height: 4 * scale),
              Text(
                l10n.familyIntro,
                textAlign: TextAlign.center,
                style: BauDesign.title.copyWith(
                  fontFamily: 'Baloo2',
                  fontSize: 24 * scale,
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: 8 * scale),
              Text(
                l10n.familyPrice,
                textAlign: TextAlign.center,
                style: BauDesign.title.copyWith(
                  fontSize: 27 * scale,
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: 6 * scale),
              Text(
                l10n.familyPreviewNotice,
                textAlign: TextAlign.center,
                style: BauDesign.body.copyWith(fontSize: 13 * scale),
              ),
            ],
          ),
        ),
      ),
      SizedBox(height: 12 * scale),
      BauPrimaryButton(
        key: const ValueKey('family-account-preview'),
        label: l10n.familyAccountTitle,
        leading: Icons.account_circle_outlined,
        onTap: () => Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const FamilyAccountScreen())),
      ),
      SizedBox(height: 12 * scale),
      SettingsAdaptiveRows(
        children: [
          _FamilyFeature(
            icon: Icons.groups_rounded,
            title: l10n.familyMembersTitle,
            body: l10n.familyMembersBody,
            scale: scale,
          ),
          _FamilyFeature(
            icon: Icons.sync_rounded,
            title: l10n.familySyncTitle,
            body: l10n.familySyncBody,
            scale: scale,
          ),
          _FamilyFeature(
            icon: Icons.pets_rounded,
            title: l10n.familySharingTitle,
            body: l10n.familySharingBody,
            scale: scale,
          ),
          _FamilyFeature(
            icon: Icons.history_rounded,
            title: l10n.familyHistoryTitle,
            body: l10n.familyHistoryBody,
            scale: scale,
          ),
        ],
      ),
      SizedBox(height: 8 * scale),
      _FamilyFeature(
        icon: Icons.cloud_outlined,
        title: l10n.familyStorageTitle,
        body: l10n.familyStorageBody,
        scale: scale,
      ),
      SizedBox(height: 8 * scale),
      _FamilyComparison(scale: scale),
    ],
  );
}

class _FamilyFeature extends StatelessWidget {
  const _FamilyFeature({
    required this.icon,
    required this.title,
    required this.body,
    required this.scale,
  });

  final IconData icon;
  final String title, body;
  final double scale;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: 8 * scale),
    child: BauPanel(
      padding: EdgeInsets.all(14 * scale),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42 * scale,
            height: 42 * scale,
            decoration: BoxDecoration(
              color: FamilyInfoScreen.lavender,
              borderRadius: BorderRadius.circular(14 * scale),
            ),
            alignment: Alignment.center,
            child: Icon(icon, color: FamilyInfoScreen.violet, size: 25 * scale),
          ),
          SizedBox(width: 10 * scale),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: BauDesign.title.copyWith(fontSize: 17 * scale),
                ),
                SizedBox(height: 4 * scale),
                Text(
                  body,
                  style: BauDesign.body.copyWith(fontSize: 14 * scale),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _FamilyComparison extends StatelessWidget {
  const _FamilyComparison({required this.scale});
  final double scale;

  @override
  Widget build(BuildContext context) => BauPanel(
    key: const ValueKey('family-comparison'),
    padding: EdgeInsets.all(14 * scale),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.familyCompareTitle, style: BauDesign.title),
        SizedBox(height: 10 * scale),
        Table(
          columnWidths: const {
            0: FlexColumnWidth(2.35),
            1: FlexColumnWidth(1),
            2: FlexColumnWidth(1),
            3: FlexColumnWidth(1.15),
          },
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          children: [
            TableRow(
              children: [
                const SizedBox.shrink(),
                for (final (label, color, background) in [
                  ('Free', const Color(0xff155f8b), const Color(0xffdff2fd)),
                  ('Plus', const Color(0xff795100), const Color(0xffffe6a5)),
                  (
                    'Family',
                    FamilyInfoScreen.violet,
                    FamilyInfoScreen.lavender,
                  ),
                ])
                  Container(
                    decoration: BoxDecoration(
                      color: background,
                      borderRadius: BorderRadius.circular(7),
                    ),
                    padding: const EdgeInsets.symmetric(
                      vertical: 7,
                      horizontal: 2,
                    ),
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w700,
                        fontSize: 11 * scale,
                      ),
                    ),
                  ),
              ],
            ),
            for (final (label, free, plus, family) in [
              (l10n.familyCompareBasic, true, true, true),
              (l10n.familyComparePlus, false, true, true),
              (l10n.familyCompareSync, false, false, true),
              (l10n.familyCompareMembers, false, false, true),
            ])
              TableRow(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 10,
                      horizontal: 2,
                    ),
                    child: Text(
                      label,
                      style: BauDesign.body.copyWith(fontSize: 13 * scale),
                    ),
                  ),
                  for (final included in [free, plus, family])
                    Semantics(
                      label: included
                          ? l10n.familyCompareIncluded
                          : l10n.familyCompareNotIncluded,
                      child: ExcludeSemantics(
                        child: Icon(
                          included ? Icons.check_circle_outline : Icons.remove,
                          color: included ? const Color(0xff277342) : null,
                          size: 20 * scale,
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ],
    ),
  );
}

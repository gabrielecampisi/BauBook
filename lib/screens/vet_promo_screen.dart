import 'package:material_ui/material_ui.dart';

import '../bau_design.dart';
import '../l10n.dart';
import '../vet_promo_pdf.dart';
import 'settings_layout.dart';

// Same light sky tone used by the other informational panels.
const vetPromoIntroColor = Color(0xffdff2fd);

class VetPromoScreen extends StatefulWidget {
  const VetPromoScreen({super.key});

  @override
  State<VetPromoScreen> createState() => _VetPromoScreenState();
}

class _VetPromoScreenState extends State<VetPromoScreen> {
  bool _busy = false;

  Future<void> _export() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await exportVetPromoPdf();
    } catch (error, stack) {
      debugPrint('Vet PDF export failed: $error\n$stack');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          muffinToast(
            content: Text(l10n.vetPromoError),
            kind: BauToastKind.warning,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => SettingsPageLayout(
    title: l10n.vetPromoTitle,
    children: (width, scale) => [
      SettingsHero(
        asset: 'assets/muffin_visite.webp',
        size: (width * .34).clamp(110.0, 204.0),
        visibleBottom: .99,
        child: BauPanel(
          key: const ValueKey('vet-promo-intro'),
          color: vetPromoIntroColor,
          child: Column(
            children: [
              Image.asset(
                'assets/logo_baubook.png',
                width: 190 * scale,
                excludeFromSemantics: true,
              ),
              const SizedBox(height: 4),
              Text(
                l10n.vetPromoPageHeadline,
                textAlign: TextAlign.center,
                style: BauDesign.body.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              Text(
                l10n.vetPromoPageIntro,
                textAlign: TextAlign.center,
                style: BauDesign.body,
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 14),
      BauPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.vetPromoPageBenefitsHeading, style: BauDesign.title),
            const SizedBox(height: 6),
            for (final item in [
              l10n.vetPromoPageBenefit1,
              l10n.vetPromoPageBenefit2,
              l10n.vetPromoPageBenefit3,
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('•  '),
                    Expanded(child: Text(item, style: BauDesign.body)),
                  ],
                ),
              ),
            const SizedBox(height: 6),
            Text(
              l10n.vetPromoPageFree,
              style: BauDesign.body.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Text(l10n.vetPromoInvite, style: BauDesign.body),
          ],
        ),
      ),
      const SizedBox(height: 14),
      if (_busy) const LinearProgressIndicator(),
      BauPrimaryButton(
        key: const ValueKey('vet-promo-export'),
        label: l10n.vetPromoDownload,
        leading: Icons.picture_as_pdf_outlined,
        onTap: _busy ? null : _export,
      ),
    ],
  );
}

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../bau_design.dart';
import '../l10n.dart';
import '../models.dart';
import '../pdf_export.dart';
import '../pdf_sections.dart';
import '../store.dart';
import '../theme.dart';
import 'settings_layout.dart';

Future<void> openDogPdfOptions(BuildContext context, Dog dog) => Navigator.of(
  context,
).push<void>(MaterialPageRoute(builder: (_) => PdfOptionsScreen(dog: dog)));

class PdfOptionsScreen extends StatefulWidget {
  const PdfOptionsScreen({super.key, required this.dog});
  final Dog dog;

  @override
  State<PdfOptionsScreen> createState() => _PdfOptionsScreenState();
}

class _PdfOptionsScreenState extends State<PdfOptionsScreen> {
  late Set<PdfSection> _sections = {...context.read<AppStore>().pdfSections};
  bool _busy = false;

  Future<void> _generate() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final store = context.read<AppStore>();
      final chosen = Set<PdfSection>.unmodifiable(_sections);
      await store.setPdfSections(chosen);
      await exportDogPdf(widget.dog, sections: chosen);
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) showSaveError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _option(PdfSection section) {
    final (icon, color) = switch (section) {
      PdfSection.owner => (Icons.person_outline, Pal.blue),
      PdfSection.emergencyQr => (Icons.qr_code_2, Pal.blue),
      PdfSection.vet => (Icons.medical_services_outlined, Pal.cyan),
      PdfSection.allergies => (Icons.favorite_border, Pal.red),
      PdfSection.vaccine => (Icons.vaccines_outlined, Pal.green),
      PdfSection.parasite => (Icons.bug_report_outlined, Pal.warn),
      PdfSection.deworming => (Icons.shield_outlined, Pal.of('deworming')),
      PdfSection.therapy => (Icons.medication_outlined, Pal.of('therapy')),
      PdfSection.visit => (Icons.medical_services_outlined, Pal.blue),
      PdfSection.surgery => (Icons.healing_outlined, Pal.of('surgery')),
      PdfSection.fivfelv => (Icons.coronavirus_outlined, Pal.cyan),
      PdfSection.weight => (Icons.monitor_weight_outlined, Pal.blue),
      PdfSection.analysis => (Icons.science_outlined, Pal.cyan),
    };
    return _PdfTile(
      tileKey: ValueKey('pdf-${section.name}'),
      title: section.label,
      icon: icon,
      color: color,
      checked: _sections.contains(section),
      onChanged: _busy
          ? null
          : (value) => setState(() {
              if (value == true) {
                _sections.add(section);
              } else {
                _sections.remove(section);
              }
            }),
    );
  }

  @override
  Widget build(BuildContext context) => SettingsPageLayout(
    title: l10n.pdfOptionsTitle,
    children: (width, scale) => [
      MuffinPerch(
        size: 100 * scale,
        child: BauPanel(
          color: const Color(0xffdff2fd),
          stitch: const Color(0xff7fbbe0),
          child: Row(
            children: [
              const _PdfIcon(
                icon: Icons.picture_as_pdf_outlined,
                color: Pal.red,
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(l10n.pdfOptionsHint, style: BauDesign.body)),
            ],
          ),
        ),
      ),
      const SizedBox(height: 14),
      if (_busy) const LinearProgressIndicator(),
      BauPrimaryButton(
        label: l10n.pdfGenerate,
        leading: Icons.picture_as_pdf_outlined,
        onTap: _busy ? null : _generate,
      ),
      const SizedBox(height: 12),
      BauPanel(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SettingsAdaptiveRows(
              children: [
                BauSecondaryButton(
                  label: l10n.pdfSelectAll,
                  icon: Icons.select_all,
                  onTap: _busy
                      ? null
                      : () => setState(() => _sections = {...PdfSection.all}),
                ),
                BauSecondaryButton(
                  label: l10n.pdfSelectNone,
                  icon: Icons.deselect,
                  onTap: _busy ? null : () => setState(() => _sections = {}),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _PdfTile(
              title: l10n.msgAnagrafica,
              subtitle: l10n.msgObbligatorio,
              icon: Icons.pets,
              color: BauDesign.brown,
              checked: true,
              requiredSection: true,
              onChanged: null,
            ),
            const SizedBox(height: 12),
            _PdfGroup(
              title: l10n.msgRiepilogo,
              icon: Icons.assignment_outlined,
              children: [
                for (final section in const [
                  PdfSection.owner,
                  PdfSection.vet,
                  PdfSection.emergencyQr,
                ])
                  _option(section),
              ],
            ),
            const SizedBox(height: 12),
            _PdfGroup(
              title: l10n.msgDatiSanitari,
              icon: Icons.health_and_safety_outlined,
              children: [
                for (final section in PdfSection.values)
                  if (!const {
                    PdfSection.owner,
                    PdfSection.vet,
                    PdfSection.emergencyQr,
                  }.contains(section))
                    _option(section),
              ],
            ),
          ],
        ),
      ),
    ],
  );
}

class _PdfGroup extends StatelessWidget {
  const _PdfGroup({
    required this.title,
    required this.icon,
    required this.children,
  });

  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 2, 4, 6),
        child: Row(
          children: [
            Icon(icon, color: BauDesign.brown, size: 22),
            const SizedBox(width: 8),
            Expanded(child: Text(title, style: BauDesign.title)),
          ],
        ),
      ),
      SettingsAdaptiveRows(children: children),
    ],
  );
}

class _PdfIcon extends StatelessWidget {
  const _PdfIcon({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 40,
    height: 40,
    decoration: BoxDecoration(
      color: color.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(13),
      border: Border.all(color: Colors.white),
    ),
    child: Icon(icon, color: color, size: 24),
  );
}

class _PdfTile extends StatelessWidget {
  const _PdfTile({
    this.tileKey,
    required this.title,
    this.subtitle,
    required this.icon,
    required this.color,
    required this.checked,
    required this.onChanged,
    this.requiredSection = false,
  });

  final Key? tileKey;
  final String title;
  final String? subtitle;
  final IconData icon;
  final Color color;
  final bool checked;
  final ValueChanged<bool?>? onChanged;
  final bool requiredSection;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: requiredSection
            ? const Color(0xfff3e7cf)
            : checked
            ? const Color(0xffe5f2fb)
            : BauDesign.paper,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(
          color: requiredSection
              ? Pal.line
              : checked
              ? const Color(0xff8ebfe5)
              : Pal.line,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(17),
        clipBehavior: Clip.antiAlias,
        child: CheckboxListTile(
          key: tileKey,
          value: checked,
          onChanged: onChanged,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(17),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 3,
          ),
          activeColor: BauDesign.action,
          checkColor: Colors.white,
          secondary: _PdfIcon(icon: icon, color: color),
          title: Text(
            title,
            style: BauDesign.body.copyWith(fontWeight: FontWeight.w700),
          ),
          subtitle: subtitle == null
              ? null
              : Row(
                  children: [
                    const Icon(
                      Icons.lock_outline,
                      color: BauDesign.brown,
                      size: 15,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        subtitle!,
                        style: BauDesign.body.copyWith(fontSize: 13),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    ),
  );
}

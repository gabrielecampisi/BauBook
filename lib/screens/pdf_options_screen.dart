import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../bau_design.dart';
import '../l10n.dart';
import '../models.dart';
import '../pdf_export.dart';
import '../pdf_sections.dart';
import '../store.dart';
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

  @override
  Widget build(BuildContext context) => SettingsPageLayout(
    title: l10n.pdfOptionsTitle,
    children: (width, scale) => [
      BauPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.pdfOptionsHint, style: BauDesign.body),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => setState(() => _sections = {...PdfSection.all}),
                  child: Text(l10n.pdfSelectAll),
                ),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => setState(() => _sections = {}),
                  child: Text(l10n.pdfSelectNone),
                ),
              ],
            ),
            CheckboxListTile(
              value: true,
              onChanged: null,
              title: Text(l10n.msgAnagrafica),
              secondary: const Icon(Icons.lock_outline),
            ),
            for (final section in PdfSection.values)
              CheckboxListTile(
                key: ValueKey('pdf-${section.name}'),
                value: _sections.contains(section),
                title: Text(section.label),
                onChanged: _busy
                    ? null
                    : (value) => setState(() {
                        if (value == true) {
                          _sections.add(section);
                        } else {
                          _sections.remove(section);
                        }
                      }),
              ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      if (_busy) const LinearProgressIndicator(),
      BauPrimaryButton(
        label: l10n.pdfGenerate,
        leading: Icons.picture_as_pdf_outlined,
        onTap: _busy ? null : _generate,
      ),
    ],
  );
}

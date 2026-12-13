import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../bau_design.dart';
import '../l10n.dart';
import '../models.dart';
import '../pet_sitter_plan.dart';
import '../pet_sitter_report.dart';
import '../premium_purchases.dart';
import '../store.dart';
import 'settings_layout.dart';

class PlusPetSitterScreen extends StatelessWidget {
  const PlusPetSitterScreen({super.key, this.animalId});
  final String? animalId;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: PremiumPurchases.instance,
    builder: (context, _) => PremiumPurchases.instance.plusAccess
        ? _SitterEditor(initialId: animalId)
        : SettingsPageLayout(
            title: l10n.sitterTitle,
            children: (_, _) => [
              BauPanel(child: Text(l10n.plusAccessRequired)),
            ],
          ),
  );
}

class _SitterEditor extends StatefulWidget {
  const _SitterEditor({this.initialId});
  final String? initialId;
  @override
  State<_SitterEditor> createState() => _SitterEditorState();
}

class _SitterEditorState extends State<_SitterEditor> {
  final _feeding = TextEditingController();
  final _routine = TextEditingController();
  final _care = TextEditingController();
  final _emergency = TextEditingController();
  String? _animalId;
  PetSitterPlan _saved = const PetSitterPlan();
  bool _owner = false, _vet = false, _health = false, _therapies = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final animals = context.read<AppStore>().dogs;
    final animal =
        animals.where((d) => d.id == widget.initialId).firstOrNull ??
        animals.firstOrNull;
    if (animal != null) _load(animal);
  }

  void _load(Dog animal) {
    _animalId = animal.id;
    _saved = animal.petSitter;
    _feeding.text = _saved.feeding;
    _routine.text = _saved.routine;
    _care.text = _saved.care;
    _emergency.text = _saved.emergency;
    _owner = _saved.includeOwner;
    _vet = _saved.includeVet;
    _health = _saved.includeHealth;
    _therapies = _saved.includeTherapies;
  }

  PetSitterPlan get _draft => PetSitterPlan(
    feeding: _feeding.text.trim(),
    routine: _routine.text.trim(),
    care: _care.text.trim(),
    emergency: _emergency.text.trim(),
    includeOwner: _owner,
    includeVet: _vet,
    includeHealth: _health,
    includeTherapies: _therapies,
  );

  bool get _dirty => jsonEncode(_draft.toJson()) != jsonEncode(_saved.toJson());

  @override
  void dispose() {
    for (final c in [_feeding, _routine, _care, _emergency]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _select(Dog animal) async {
    if (_busy || animal.id == _animalId) return;
    if (_dirty) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(l10n.sitterUnsaved),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.msgAnnulla),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.sitterDiscard),
            ),
          ],
        ),
      );
      if (confirm != true || !mounted) return;
    }
    setState(() => _load(animal));
  }

  Future<void> _save(Dog animal) async {
    if (_busy || !PremiumPurchases.instance.plusAccess || !_draft.isValid) {
      return;
    }
    FocusScope.of(context).unfocus();
    final plan = _draft;
    setState(() => _busy = true);
    try {
      await context.read<AppStore>().savePetSitter(animal.id, plan);
      if (mounted) {
        _saved = plan;
        ScaffoldMessenger.of(context).showSnackBar(
          muffinToast(
            kind: BauToastKind.success,
            content: Text(l10n.sitterSaved),
          ),
        );
      }
    } catch (error) {
      if (mounted) showSaveError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _preview(Dog animal) {
    if (_busy || !PremiumPurchases.instance.plusAccess || !_draft.isValid) {
      return;
    }
    FocusScope.of(context).unfocus();
    final report = PetSitterReport.build(animal, _draft, DateTime.now());
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => _SitterPreview(report: report)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final animals = context.watch<AppStore>().dogs;
    final animal = animals.where((d) => d.id == _animalId).firstOrNull;
    return SettingsPageLayout(
      title: l10n.sitterTitle,
      children: (_, _) => [
        MuffinPerch(
          asset: 'assets/muffin_pet_sitter.webp',
          verticalOffset: 4,
          child: BauPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (animals.isEmpty)
                  Text(l10n.msgAggiungiPrimaAlmenoUnAnimale)
                else ...[
                  DropdownButtonFormField<String>(
                    key: ValueKey(animal?.id),
                    initialValue: animal?.id,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: l10n.plusExpenseAnimal,
                    ),
                    items: [
                      for (final d in animals)
                        DropdownMenuItem(
                          value: d.id,
                          child: Text(
                            d.displayName,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: _busy
                        ? null
                        : (id) {
                            final selected = animals
                                .where((d) => d.id == id)
                                .firstOrNull;
                            if (selected != null) _select(selected);
                          },
                  ),
                  const SizedBox(height: 12),
                  Text(l10n.sitterDescription, style: BauDesign.body),
                ],
              ],
            ),
          ),
        ),
        if (animal != null) ...[
          const SizedBox(height: 12),
          BauPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.sitterInstructions, style: BauDesign.title),
                const SizedBox(height: 16),
                _field(l10n.sitterFeeding, _feeding),
                const SizedBox(height: 12),
                _field(l10n.sitterRoutine, _routine),
                const SizedBox(height: 12),
                _field(l10n.sitterCare, _care),
                const SizedBox(height: 12),
                _field(l10n.sitterEmergency, _emergency),
              ],
            ),
          ),
          const SizedBox(height: 12),
          BauPanel(
            color: const Color(0xffdff2fd),
            stitch: const Color(0xff7fbbe0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.sitterInclude, style: BauDesign.title),
                const SizedBox(height: 6),
                Text(l10n.sitterPrivacy, style: BauDesign.body),
                _check(l10n.msgProprietario, _owner, (v) => _owner = v),
                _check(l10n.msgVeterinario, _vet, (v) => _vet = v),
                _check(
                  l10n.msgAllergieEMalattieCroniche,
                  _health,
                  (v) => _health = v,
                ),
                _check(l10n.sitterTherapies, _therapies, (v) => _therapies = v),
                if (_therapies) Text(l10n.sitterTherapyNotice),
              ],
            ),
          ),
          const SizedBox(height: 12),
          BauPrimaryButton(
            label: l10n.msgSalva,
            busy: _busy,
            onTap: _busy || !_draft.isValid ? null : () => _save(animal),
          ),
          const SizedBox(height: 10),
          BauSecondaryButton(
            label: l10n.sitterPreview,
            icon: Icons.visibility_outlined,
            onTap: _busy || !_draft.isValid ? null : () => _preview(animal),
          ),
        ],
      ],
    );
  }

  Widget _field(String label, TextEditingController controller) => TextField(
    controller: controller,
    enabled: !_busy,
    minLines: 2,
    maxLines: 5,
    maxLength: PetSitterPlan.maxLength,
    decoration: InputDecoration(labelText: label),
    onChanged: (_) => setState(() {}),
  );

  Widget _check(String label, bool value, ValueChanged<bool> assign) =>
      Material(
        type: MaterialType.transparency,
        child: CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: value,
          title: Text(label),
          onChanged: _busy ? null : (v) => setState(() => assign(v == true)),
        ),
      );
}

/// The user previews the exact exported snapshot and explicitly chooses
/// whether to copy the text, share it, or save a PDF.
class _SitterPreview extends StatefulWidget {
  const _SitterPreview({required this.report});
  final PetSitterReport report;

  @override
  State<_SitterPreview> createState() => _SitterPreviewState();
}

class _SitterPreviewState extends State<_SitterPreview> {
  bool _busy = false;

  Future<void> _action(Future<void> Function() action) async {
    if (_busy || !PremiumPurchases.instance.plusAccess) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      if (mounted) showSaveError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: PremiumPurchases.instance,
    builder: (context, _) {
      if (!PremiumPurchases.instance.plusAccess) {
        return SettingsPageLayout(
          title: l10n.sitterPreview,
          children: (_, _) => [BauPanel(child: Text(l10n.plusAccessRequired))],
        );
      }
      final report = widget.report;
      return SettingsPageLayout(
        title: l10n.sitterPreview,
        children: (_, _) => [
          MuffinPerch(
            asset: 'assets/muffin_pet_sitter.webp',
            verticalOffset: 4,
            child: BauPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    report.title,
                    style: BauDesign.title.copyWith(fontSize: 24),
                  ),
                  Text(report.date),
                  for (final section in report.sections) ...[
                    const SizedBox(height: 12),
                    const Divider(),
                    Text(section.title, style: BauDesign.title),
                    const SizedBox(height: 5),
                    Text(section.text, style: BauDesign.body),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          BauPrimaryButton(
            label: l10n.sitterSavePdf,
            leading: Icons.picture_as_pdf_outlined,
            busy: _busy,
            onTap: _busy
                ? null
                : () => _action(() async {
                    final bytes = await report.pdf();
                    if (!mounted || !PremiumPurchases.instance.plusAccess) {
                      return;
                    }
                    await FilePicker.saveFile(
                      fileName: 'BauBook-pet-sitter.pdf',
                      bytes: bytes,
                      mimeType: 'application/pdf',
                      dialogTitle: l10n.sitterSavePdf,
                    );
                  }),
          ),
          const SizedBox(height: 10),
          BauSecondaryButton(
            label: l10n.sitterCopy,
            icon: Icons.copy_outlined,
            onTap: _busy
                ? null
                : () => _action(() async {
                    await Clipboard.setData(ClipboardData(text: report.text));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        muffinToast(
                          kind: BauToastKind.success,
                          content: Text(l10n.sitterCopied),
                        ),
                      );
                    }
                  }),
          ),
          const SizedBox(height: 10),
          BauSecondaryButton(
            label: l10n.msgCondividi,
            icon: Icons.share_outlined,
            onTap: _busy
                ? null
                : () => _action(() async {
                    final box = context.findRenderObject();
                    final origin = box is RenderBox && box.hasSize
                        ? box.localToGlobal(Offset.zero) & box.size
                        : null;
                    final result = await SharePlus.instance.share(
                      ShareParams(
                        text: report.text,
                        subject: report.title,
                        sharePositionOrigin: origin,
                      ),
                    );
                    if (result.status == ShareResultStatus.unavailable &&
                        context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        muffinToast(
                          kind: BauToastKind.warning,
                          content: Text(l10n.sitterUseCopy),
                        ),
                      );
                    }
                  }),
          ),
        ],
      );
    },
  );
}

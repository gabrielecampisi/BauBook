import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../bau_design.dart';
import '../family/family_publication.dart';
import '../family/family_records.dart';
import '../l10n.dart';
import '../store.dart';
import 'settings_layout.dart';

/// F4.5a: local archive inspection. No session token, binding, API or upload.
class FamilyArchivePreviewScreen extends StatefulWidget {
  const FamilyArchivePreviewScreen({super.key});

  @override
  State<FamilyArchivePreviewScreen> createState() =>
      _FamilyArchivePreviewScreenState();
}

class _FamilyArchivePreviewScreenState
    extends State<FamilyArchivePreviewScreen> {
  String? _selected;
  Map<String, int>? _counts;
  int _bytes = 0, _batches = 0;
  bool _busy = false, _error = false;

  Future<void> _preview(AppStore store, String id) async {
    setState(() {
      _selected = id;
      _counts = null;
      _busy = true;
      _error = false;
    });
    try {
      final local = await store.readAnimal(id);
      if (local == null) throw StateError('family_local_missing_review');
      final plan = await prepareFamilyPublication(local);
      final current = await store.readAnimal(id);
      final live = store.dogs.where((d) => d.id == id).firstOrNull;
      if (!familyEqual(current, local) || !familyEqual(live?.toJson(), local)) {
        throw StateError('family_publication_local_changed');
      }
      if (!mounted) return;
      setState(() {
        _counts = plan.counts;
        _bytes = plan.payloadBytes;
        _batches = plan.batches.length;
      });
    } catch (_) {
      if (mounted) setState(() => _error = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final labels = {
      'profile': l10n.familyArchiveProfile,
      'entry': l10n.familyArchiveEntries,
      'dose_day': l10n.familyArchiveDoses,
      'journal': l10n.familyArchiveJournal,
      'care_plan': l10n.familyArchiveCare,
    };
    return SettingsPageLayout(
      title: l10n.familyArchiveTitle,
      children: (width, scale) => [
        BauPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.familyArchiveNotice, style: BauDesign.body),
              const SizedBox(height: 12),
              if (store.dogs.isEmpty)
                Text(l10n.familyArchiveEmpty, style: BauDesign.body),
              for (final dog in store.dogs)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(dog.displayName),
                  leading: Icon(
                    _selected == dog.id
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  enabled: !_busy,
                  onTap: _busy ? null : () => _preview(store, dog.id),
                ),
              if (_busy) const LinearProgressIndicator(),
              if (_error) Text(l10n.familyArchiveError, style: BauDesign.body),
            ],
          ),
        ),
        if (_counts != null && store.dogs.any((d) => d.id == _selected))
          BauPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.familyArchiveSummary, style: BauDesign.title),
                for (final e in labels.entries)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(e.value),
                    trailing: Text('${_counts![e.key] ?? 0}'),
                  ),
                Text('${l10n.familyArchivePayload}: $_bytes B'),
                Text('${l10n.familyArchiveBatches}: $_batches'),
                const SizedBox(height: 12),
                Text(l10n.familyArchiveIncluded, style: BauDesign.body),
                const SizedBox(height: 8),
                Text(l10n.familyArchiveExcluded, style: BauDesign.body),
                const SizedBox(height: 8),
                Text(l10n.familyArchiveFreeText, style: BauDesign.body),
                const SizedBox(height: 8),
                BauPrimaryButton(
                  label: l10n.familyGroupRefresh,
                  onTap: _busy ? null : () => _preview(store, _selected!),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

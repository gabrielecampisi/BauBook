import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../bau_design.dart';
import '../l10n.dart';
import '../models.dart';
import '../premium_purchases.dart';
import '../store.dart';
import '../widget_snapshot.dart';
import 'dog_detail_screen.dart';
import 'settings_layout.dart';

/// Complete list reached by the widget's footer, using the real app records.
class WidgetOverviewScreen extends StatefulWidget {
  const WidgetOverviewScreen({super.key, required this.therapy, this.animalId});
  final bool therapy;
  final String? animalId;

  @override
  State<WidgetOverviewScreen> createState() => _WidgetOverviewScreenState();
}

class _WidgetOverviewScreenState extends State<WidgetOverviewScreen> {
  final _busy = <String>{};

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final now = DateTime.now();
    final enabled = PremiumPurchases.instance.plusAccess;
    final snapshot = WidgetSnapshot.build(
      enabled: enabled,
      animals: store.dogs,
      palette: store.appearance.palette,
      details: true,
      selectedId: widget.animalId,
      now: now,
    );
    final section = widget.therapy
        ? ((snapshot['therapyDays'] as Map?)?[snapshot['day']] as Map?)
        : snapshot['deadlines'] as Map?;
    final rows = ((section?['rows'] as List?) ?? const []).cast<Map>();
    final children = <Widget>[];
    for (final row in rows) {
      final animal = store.dogs.where((d) => d.id == row['id']).firstOrNull;
      final entry = animal?.entries
          .where((e) => e.id == row['entryId'])
          .firstOrNull;
      if (animal == null || entry == null) continue;
      final key = '${animal.id}:${entry.id}';
      children.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: BauPanel(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('${animal.displayName} · ${entry.displayTitle}'),
              subtitle: Text(
                widget.therapy
                    ? '${row['badge']} · ${entry.dosage}'
                    : '${row['badge']} · ${row['relative']}',
              ),
              onTap: () =>
                  showEntrySheet(context, animal, entry.type, entry: entry),
              trailing: widget.therapy
                  ? Checkbox(
                      value: entry.doneOn(now),
                      onChanged: _busy.contains(key)
                          ? null
                          : (value) async {
                              if (value == null || value == entry.doneOn(now)) {
                                return;
                              }
                              setState(() => _busy.add(key));
                              try {
                                if (!PremiumPurchases.instance.plusAccess ||
                                    Entry.dayKey(DateTime.now()) !=
                                        Entry.dayKey(now)) {
                                  return;
                                }
                                final freshDog = store.dogs
                                    .where((d) => d.id == animal.id)
                                    .firstOrNull;
                                final fresh = freshDog?.entries
                                    .where((e) => e.id == entry.id)
                                    .firstOrNull;
                                if (freshDog != null &&
                                    fresh != null &&
                                    !fresh.renewed &&
                                    fresh.doneOn(now) != value) {
                                  await store.setDone(
                                    freshDog,
                                    fresh,
                                    now,
                                    value,
                                  );
                                }
                              } finally {
                                if (mounted) setState(() => _busy.remove(key));
                              }
                            },
                    )
                  : const Icon(Icons.chevron_right),
            ),
          ),
        ),
      );
    }
    return SettingsPageLayout(
      title: widget.therapy ? l10n.widgetTherapy : l10n.widgetDeadlines,
      children: (_, _) => [
        if (!enabled)
          BauPanel(child: Text(l10n.plusAccessRequired))
        else if (rows.isEmpty)
          BauPanel(
            child: Text(
              widget.therapy ? l10n.widgetNoTherapies : l10n.widgetNoDeadlines,
            ),
          )
        else ...[
          BauPanel(child: Text(section?['summary'] as String? ?? '')),
          const SizedBox(height: 8),
          ...children,
        ],
      ],
    );
  }
}

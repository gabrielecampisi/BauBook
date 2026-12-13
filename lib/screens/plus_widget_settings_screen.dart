import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../appearance.dart';
import '../bau_design.dart';
import '../l10n.dart';
import '../premium_purchases.dart';
import '../store.dart';
import '../widget_bridge.dart';
import '../widget_snapshot.dart';
import 'settings_layout.dart';

class PlusWidgetSettingsScreen extends StatelessWidget {
  const PlusWidgetSettingsScreen({super.key});

  static const _kinds = <(String, String)>[
    ('deadlines', 'assets/muffin_promemoria.webp'),
    ('therapy', 'assets/muffin_terapie.webp'),
    ('muffin', 'assets/muffin_wizard_5.webp'),
    ('stats', 'assets/muffin_analisi.webp'),
    ('quick', 'assets/muffin_wizard_6.webp'),
  ];

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      WidgetBridge.instance,
      PremiumPurchases.instance,
    ]),
    builder: (context, _) {
      final bridge = WidgetBridge.instance;
      final store = context.watch<AppStore>();
      final dogs = store.dogs;
      final palette = store.appearance.palette;
      final selected = dogs.any((d) => d.id == bridge.animalId)
          ? bridge.animalId
          : null;
      final snapshot = WidgetSnapshot.build(
        enabled: PremiumPurchases.instance.plusAccess,
        animals: dogs,
        palette: palette,
        details: bridge.details,
        selectedId: selected,
        now: DateTime.now(),
      );
      return SettingsPageLayout(
        title: l10n.widgetSettingsTitle,
        children: (width, scale) => [
          BauPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!PremiumPurchases.instance.plusAccess)
                  Text(l10n.plusAccessRequired)
                else ...[
                  Text(l10n.widgetSettingsDescription, style: BauDesign.body),
                  const SizedBox(height: 14),
                  // Mostra tutte le anteprime, senza tagliare quella successiva.
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final columns = constraints.maxWidth >= 520 * scale
                          ? 2
                          : 1;
                      final gap = 10 * scale;
                      final cardWidth =
                          ((constraints.maxWidth - gap * (columns - 1)) /
                                  columns)
                              .clamp(0.0, 360 * scale);
                      return Wrap(
                        key: const ValueKey('widget-previews'),
                        spacing: gap,
                        runSpacing: gap,
                        children: [
                          for (final (kind, muffin) in _kinds)
                            SizedBox(
                              width: cardWidth,
                              height:
                                  (kind == 'deadlines' || kind == 'therapy'
                                      ? 230
                                      : 180) *
                                  scale,
                              child: RepaintBoundary(
                                key: ValueKey('widget-preview-$kind'),
                                child: _WidgetPreview(
                                  kind: kind,
                                  muffin: muffin,
                                  palette: palette,
                                  snapshot: snapshot,
                                  photoPaths: {
                                    for (final dog in dogs)
                                      if (dog.photoPath != null)
                                        dog.id: dog.photoPath!,
                                  },
                                  scale: scale,
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.widgetAddHint,
                    style: BauDesign.body.copyWith(fontSize: 12.5 * scale),
                  ),
                  const SizedBox(height: 12),
                  if (WidgetBridge.supported) ...[
                    DropdownButtonFormField<String>(
                      initialValue: dogs.any((d) => d.id == bridge.animalId)
                          ? bridge.animalId
                          : '',
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: l10n.widgetSelectAnimal,
                      ),
                      items: [
                        DropdownMenuItem(
                          value: '',
                          child: Text(l10n.plusAllAnimals),
                        ),
                        for (final dog in dogs)
                          DropdownMenuItem(
                            value: dog.id,
                            child: Text(dog.displayName),
                          ),
                      ],
                      onChanged: (id) => bridge.setOptions(
                        showDetails: bridge.details,
                        selected: id == '' ? null : id,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Material(
                      color: Colors.transparent,
                      child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(l10n.widgetDetails),
                        subtitle: Text(l10n.widgetDetailsNote),
                        value: bridge.details,
                        onChanged: (value) => bridge.setOptions(
                          showDetails: value,
                          selected: bridge.animalId,
                        ),
                      ),
                    ),
                    if (!bridge.available)
                      Text(l10n.widgetRefresh, style: BauDesign.body),
                  ] else
                    Text(l10n.widgetWebHint, style: BauDesign.body),
                ],
              ],
            ),
          ),
        ],
      );
    },
  );
}

/// Preview with the same visual hierarchy and palette as the Android widget.
class _WidgetPreview extends StatelessWidget {
  const _WidgetPreview({
    required this.kind,
    required this.muffin,
    required this.palette,
    required this.snapshot,
    required this.photoPaths,
    required this.scale,
  });

  final String kind;
  final String muffin;
  final BauPalette palette;
  final Map<String, dynamic> snapshot;
  final Map<String, String> photoPaths;
  final double scale;

  static const _quickActions = [
    ('event', Icons.event_available),
    ('newTherapy', Icons.medication_outlined),
    ('logWeight', Icons.monitor_weight_outlined),
    ('note', Icons.note_alt_outlined),
  ];
  static const _statTiles = [
    ('petsCount', Icons.pets),
    ('activeCount', Icons.medication_outlined),
    ('dueCount', Icons.schedule),
    ('eventsCount', Icons.calendar_month),
  ];

  @override
  Widget build(BuildContext context) {
    final labels = (snapshot['labels'] as Map?) ?? const {};
    String label(String key) => (labels[key] as String?) ?? '';
    final date = snapshot['day'];
    final section = kind == 'therapy'
        ? ((snapshot['therapyDays'] as Map?)?[date] as Map?)
        : (snapshot[kind] as Map?);
    final rows = ((section?['rows'] as List?) ?? const []).cast<Map>();
    final stats =
        ((snapshot['statsDays'] as Map?)?[date] as Map?)?['values'] as List?;
    final scenario =
        ((snapshot['muffinDays'] as Map?)?[date] as Map?)?['scenario'];
    final (message, button) = switch (scenario) {
      'welcome' => ('muffinWelcome', 'newAnimal'),
      'late' => ('muffinLate', 'goTherapy'),
      'overdue' => ('muffinOverdue', 'check'),
      'therapy' => ('muffinTherapy', 'goTherapy'),
      'due' => ('muffinDue', 'goDeadlines'),
      _ => ('muffinOk', 'assistant'),
    };
    final accent = palette.accent;
    final ink = palette.panelInk;
    final details = snapshot['details'] == true;
    final corner = palette.radius.clamp(14.0, 32.0) * scale;
    TextStyle style(double size, Color color, {bool bold = false}) => TextStyle(
      fontFamily: 'Baloo2',
      color: color,
      fontSize: size * scale,
      fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
      height: 1.05,
    );
    Widget cta(String key) => Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(vertical: 5 * scale, horizontal: 5 * scale),
      decoration: BoxDecoration(
        color: accent,
        borderRadius: BorderRadius.circular(18 * scale),
      ),
      child: Text(
        label(key),
        textAlign: TextAlign.center,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: style(12, palette.accentInk, bold: true),
      ),
    );
    Widget tile(int index, bool statistics) {
      final (key, icon) = (statistics ? _statTiles : _quickActions)[index];
      final color = index.isEven ? palette.secondaryPanel : accent;
      final fg = index.isEven ? palette.secondaryInk : palette.accentInk;
      return Expanded(
        child: Container(
          height: 53 * scale,
          padding: EdgeInsets.all(5 * scale),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(12 * scale),
          ),
          child: statistics
              ? Row(
                  children: [
                    Icon(icon, color: fg, size: 22 * scale),
                    SizedBox(width: 5 * scale),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            stats?[index]?.toString() ?? '—',
                            style: style(19, fg, bold: true),
                          ),
                          Flexible(
                            child: Text(
                              label(key),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: style(10, fg),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, color: fg, size: 21 * scale),
                    Flexible(
                      child: Text(
                        label(key),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: style(11, fg, bold: true),
                      ),
                    ),
                  ],
                ),
        ),
      );
    }

    Widget item(Map row) {
      final therapy = kind == 'therapy';
      final minute = DateTime.now().hour * 60 + DateTime.now().minute;
      final days = row['days'] as int? ?? 0;
      final status = therapy
          ? (row['done'] == true
                ? 'completed'
                : minute > (row['lastMinutes'] as int? ?? 1440)
                ? 'late'
                : minute >= (row['minutes'] as int? ?? 1440)
                ? 'scheduled'
                : 'planned')
          : days < 0
          ? 'late'
          : days <= 3
          ? 'scheduled'
          : 'completed';
      final (bg, fg) = switch (status) {
        'late' => (const Color(0xffffdddd), const Color(0xff982621)),
        'scheduled' => (const Color(0xffffe3bd), const Color(0xff884000)),
        'completed' => (const Color(0xffdcefe0), const Color(0xff145a32)),
        _ => (const Color(0xffe8e9eb), const Color(0xff343b44)),
      };
      final badge = row['badge'] as String? ?? '';
      final path = photoPaths[row['id']];
      Widget placeholder() =>
          Icon(Icons.pets, color: palette.secondaryInk, size: 19 * scale);
      return Padding(
        padding: EdgeInsets.symmetric(vertical: 2 * scale),
        child: Row(
          children: [
            Container(
              width: 30 * scale,
              height: 30 * scale,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: palette.secondaryPanel,
              ),
              child: ClipOval(
                child: !kIsWeb && path != null
                    ? Image.file(
                        File(path),
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => placeholder(),
                      )
                    : placeholder(),
              ),
            ),
            SizedBox(width: 5 * scale),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    row['name'] as String? ?? row['title'] as String? ?? '',
                    style: style(13, ink, bold: true),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    [
                      row['description'] as String? ?? '',
                      if (!therapy) row['relative'] as String? ?? '',
                    ].where((s) => s.isNotEmpty).join(' · '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: style(11, ink),
                  ),
                ],
              ),
            ),
            SizedBox(width: 3 * scale),
            Container(
              width: 80 * scale,
              padding: EdgeInsets.all(4 * scale),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(9 * scale),
              ),
              child: Text(
                therapy ? '$badge\n${label(status)}' : badge,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: style(10, fg, bold: true),
              ),
            ),
          ],
        ),
      );
    }

    final content = kind == 'muffin'
        ? Row(
            children: [
              Expanded(
                flex: 2,
                child: Image.asset(muffin, fit: BoxFit.contain),
              ),
              SizedBox(width: 6 * scale),
              Expanded(
                flex: 3,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label(kind), style: style(18, ink, bold: true)),
                    SizedBox(height: 4 * scale),
                    Flexible(
                      child: Container(
                        padding: EdgeInsets.all(6 * scale),
                        decoration: BoxDecoration(
                          color: palette.secondaryPanel,
                          borderRadius: BorderRadius.circular(14 * scale),
                        ),
                        child: Text(
                          label(message),
                          maxLines: 5,
                          overflow: TextOverflow.ellipsis,
                          style: style(13, palette.secondaryInk),
                        ),
                      ),
                    ),
                    SizedBox(height: 6 * scale),
                    cta(button),
                  ],
                ),
              ),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: 8 * scale,
                  vertical: 4 * scale,
                ),
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(12 * scale),
                    topRight: Radius.circular(12 * scale),
                    bottomLeft: Radius.circular(5 * scale),
                    bottomRight: Radius.circular(16 * scale),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        label(kind),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: style(17, palette.accentInk, bold: true),
                      ),
                    ),
                    Icon(
                      switch (kind) {
                        'therapy' => Icons.medication_outlined,
                        'stats' => Icons.pets,
                        _ => Icons.event_available,
                      },
                      color: palette.accentInk,
                      size: 25 * scale,
                    ),
                  ],
                ),
              ),
              SizedBox(height: 4 * scale),
              if (kind == 'quick' || kind == 'stats') ...[
                Row(
                  children: [
                    tile(0, kind == 'stats'),
                    SizedBox(width: 5 * scale),
                    tile(1, kind == 'stats'),
                  ],
                ),
                SizedBox(height: 5 * scale),
                Row(
                  children: [
                    tile(2, kind == 'stats'),
                    SizedBox(width: 5 * scale),
                    tile(3, kind == 'stats'),
                  ],
                ),
              ] else ...[
                Text(
                  section?['summary'] as String? ?? label('refresh'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: style(12, ink),
                ),
                if (kind == 'therapy') ...[
                  SizedBox(height: 4 * scale),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6 * scale),
                    child: LinearProgressIndicator(
                      value: (section?['count'] as int? ?? 0) == 0
                          ? 0
                          : ((section?['done'] as int? ?? 0) /
                                (section?['count'] as int)),
                      minHeight: 5 * scale,
                      color: accent,
                      backgroundColor: palette.secondaryPanel,
                    ),
                  ),
                ],
                SizedBox(height: 3 * scale),
                Expanded(
                  child: !details || rows.isEmpty
                      ? Center(
                          child: Text(
                            label(
                              !details
                                  ? 'privacy'
                                  : kind == 'therapy'
                                  ? 'noTherapies'
                                  : 'noDeadlines',
                            ),
                            style: style(12, ink),
                            textAlign: TextAlign.center,
                          ),
                        )
                      : ListView.separated(
                          primary: false,
                          padding: EdgeInsets.zero,
                          itemCount: rows.length,
                          separatorBuilder: (_, _) => Divider(
                            height: 1,
                            color: ink.withValues(alpha: .15),
                          ),
                          itemBuilder: (_, i) => item(rows[i]),
                        ),
                ),
                SizedBox(height: 3 * scale),
                cta('all'),
              ],
            ],
          );
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
      child: Container(
        decoration: BoxDecoration(
          color: palette.panel,
          borderRadius: BorderRadius.circular(corner),
          border: Border.all(color: Colors.white, width: 2),
        ),
        padding: EdgeInsets.fromLTRB(
          12 * scale,
          8 * scale,
          12 * scale,
          8 * scale,
        ),
        child: content,
      ),
    );
  }
}

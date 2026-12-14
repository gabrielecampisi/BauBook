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
                              height: (kind == 'muffin' ? 200 : 260) * scale,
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
        color: kind == 'muffin' ? accent : palette.secondaryPanel,
        borderRadius: BorderRadius.circular(18 * scale),
      ),
      child: Text(
        label(key),
        textAlign: TextAlign.center,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: style(
          13,
          kind == 'muffin' ? palette.accentInk : palette.secondaryInk,
          bold: true,
        ),
      ),
    );
    Widget tile(int index, bool statistics) {
      final (key, icon) = (statistics ? _statTiles : _quickActions)[index];
      final color = switch (index) {
        0 => palette.secondaryPanel,
        1 => Color.lerp(palette.panel, accent, .17)!,
        2 => Color.lerp(palette.secondaryPanel, palette.panel, .32)!,
        _ => Color.lerp(palette.panel, accent, .09)!,
      };
      final fg = BauPalette.foregroundFor(color, preferred: ink);
      final iconInk = BauPalette.foregroundFor(color, preferred: accent);
      return Expanded(
        child: Container(
          height: double.infinity,
          padding: EdgeInsets.all(5 * scale),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(16 * scale),
          ),
          child: statistics
              ? Row(
                  children: [
                    Icon(icon, color: iconInk, size: 31 * scale),
                    SizedBox(width: 5 * scale),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            stats?[index]?.toString() ?? '—',
                            style: style(24, fg, bold: true),
                          ),
                          Flexible(
                            child: Text(
                              label(key),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: style(11, fg),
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
                    Icon(icon, color: iconInk, size: 32 * scale),
                    Flexible(
                      child: Text(
                        label(key),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: style(13, fg, bold: true),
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
      final statusIcon = switch (status) {
        'completed' => Icons.check_circle_outline,
        'late' => Icons.error_outline,
        _ => Icons.schedule,
      };
      Widget avatar(double size) => Container(
        width: size * scale,
        height: size * scale,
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
      );
      Widget badgeChip(String value, double width) => Container(
        width: width * scale,
        padding: EdgeInsets.symmetric(
          horizontal: 3 * scale,
          vertical: 6 * scale,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(11 * scale),
        ),
        child: Text(
          value,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: style(12, fg, bold: true),
        ),
      );
      Widget description() => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              row['name'] as String? ?? row['title'] as String? ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style(14, ink, bold: true),
            ),
            Text(
              [
                row['description'] as String? ?? '',
                if (!therapy) row['relative'] as String? ?? '',
              ].where((v) => v.isNotEmpty).join(' · '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: style(11, ink),
            ),
          ],
        ),
      );
      return Padding(
        padding: EdgeInsets.symmetric(vertical: 4 * scale),
        child: LayoutBuilder(
          builder: (_, box) {
            final split = therapy && box.maxWidth >= 218 * scale;
            return Row(
              children: [
                if (split) ...[
                  badgeChip(badge, 47),
                  SizedBox(width: 5 * scale),
                ],
                if (therapy)
                  avatar(34)
                else
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      avatar(42),
                      Positioned(
                        bottom: -1,
                        right: -1,
                        child: Container(
                          decoration: BoxDecoration(
                            color: bg,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: palette.panel,
                              width: 1.5,
                            ),
                          ),
                          child: Icon(statusIcon, color: fg, size: 16 * scale),
                        ),
                      ),
                    ],
                  ),
                SizedBox(width: 6 * scale),
                description(),
                SizedBox(width: 4 * scale),
                if (split)
                  SizedBox(
                    width: 66 * scale,
                    child: Column(
                      children: [
                        Icon(statusIcon, color: fg, size: 17 * scale),
                        Text(
                          label(status),
                          style: style(
                            10,
                            BauPalette.foregroundFor(
                              palette.panel,
                              preferred: fg,
                            ),
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  )
                else
                  badgeChip(therapy ? '$badge\n${label(status)}' : badge, 76),
              ],
            );
          },
        ),
      );
    }

    final content = kind == 'muffin'
        ? Row(
            children: [
              Expanded(
                flex: 5,
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Image.asset(muffin, fit: BoxFit.contain),
                ),
              ),
              SizedBox(width: 6 * scale),
              Expanded(
                flex: 6,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.favorite, color: accent, size: 20 * scale),
                        SizedBox(width: 5 * scale),
                        Text(label(kind), style: style(19, ink, bold: true)),
                      ],
                    ),
                    SizedBox(height: 4 * scale),
                    Flexible(
                      child: Container(
                        padding: EdgeInsets.all(9 * scale),
                        decoration: BoxDecoration(
                          color: palette.secondaryPanel,
                          borderRadius: BorderRadius.circular(20 * scale),
                        ),
                        child: Text(
                          label(message),
                          textAlign: TextAlign.center,
                          maxLines: 5,
                          overflow: TextOverflow.ellipsis,
                          style: style(14, palette.secondaryInk),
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
              Row(
                children: [
                  Container(
                    width: 38 * scale,
                    height: 38 * scale,
                    decoration: BoxDecoration(
                      color: palette.secondaryPanel,
                      borderRadius: BorderRadius.circular(12 * scale),
                    ),
                    child: Icon(
                      switch (kind) {
                        'therapy' => Icons.medication_outlined,
                        'stats' => Icons.bar_chart_rounded,
                        'quick' => Icons.bolt_rounded,
                        _ => Icons.calendar_month_rounded,
                      },
                      color: BauPalette.foregroundFor(
                        palette.secondaryPanel,
                        preferred: accent,
                      ),
                      size: 25 * scale,
                    ),
                  ),
                  SizedBox(width: 8 * scale),
                  Expanded(
                    child: Text(
                      label(kind),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: style(17, ink, bold: true),
                    ),
                  ),
                  Image.asset(
                    muffin,
                    width: 31 * scale,
                    height: 34 * scale,
                    fit: BoxFit.contain,
                  ),
                ],
              ),
              SizedBox(height: 4 * scale),
              if (kind == 'quick' || kind == 'stats') ...[
                Expanded(
                  child: Row(
                    children: [
                      tile(0, kind == 'stats'),
                      SizedBox(width: 7 * scale),
                      tile(1, kind == 'stats'),
                    ],
                  ),
                ),
                SizedBox(height: 7 * scale),
                Expanded(
                  child: Row(
                    children: [
                      tile(2, kind == 'stats'),
                      SizedBox(width: 7 * scale),
                      tile(3, kind == 'stats'),
                    ],
                  ),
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
                      minHeight: 7 * scale,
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
          border: Border.all(
            color: Color.lerp(palette.panel, palette.panelInk, .12)!,
            width: 1,
          ),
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

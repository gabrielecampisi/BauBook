import 'package:file_picker/file_picker.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../appearance.dart';
import '../bau_design.dart';
import '../health_report_export.dart';
import '../regional_formats.dart';
import '../l10n.dart';
import '../models.dart';
import '../plus_health_report.dart';
import '../premium_purchases.dart';
import '../store.dart';
import '../utils.dart';
import 'settings_layout.dart';
import 'dog_detail_screen.dart' show showEntrySheet, typeIcon;

class PlusHealthScreen extends StatelessWidget {
  const PlusHealthScreen({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: PremiumPurchases.instance,
    builder: (context, _) => PremiumPurchases.instance.plusAccess
        ? _HealthReportView(animals: context.watch<AppStore>().dogs)
        : SettingsPageLayout(
            title: l10n.healthReportTitle,
            children: (_, _) => [
              BauPanel(child: Text(l10n.plusAccessRequired)),
            ],
          ),
  );
}

class _HealthReportView extends StatefulWidget {
  const _HealthReportView({required this.animals});
  final List<Dog> animals;

  @override
  State<_HealthReportView> createState() => _HealthReportViewState();
}

class _HealthReportViewState extends State<_HealthReportView> {
  String _animal = '';
  int? _year;
  EntryType? _category;
  bool _notes = false, _busy = false;
  bool _allDeadlines = false, _allTimeline = false;
  DateTimeRange? _range;

  Future<void> _export(
    PlusHealthReport report,
    String format,
    Iterable<Dog> animals,
    DateTime now,
  ) async {
    if (_busy || !PremiumPurchases.instance.plusAccess) return;
    setState(() => _busy = true);
    try {
      final data = format == 'pdf'
          ? PlusHealthReport.calculate(
              animals,
              year: report.start.year,
              now: now,
              category: _category,
              from: report.start,
              to: report.end,
              forPdf: true,
            )
          : report;
      final exporter = HealthReportExport(data, includeNotes: _notes);
      final bytes = switch (format) {
        'pdf' => await exporter.pdf(),
        'xlsx' => exporter.xlsx(),
        _ => data.csv(includeNotes: _notes, language: L10n.code),
      };
      if (!PremiumPurchases.instance.plusAccess) return;
      await FilePicker.saveFile(
        fileName:
            'BauBook-health-${Entry.dayKey(report.start)}-${Entry.dayKey(report.end)}.$format',
        bytes: bytes,
        mimeType: switch (format) {
          'pdf' => 'application/pdf',
          'xlsx' =>
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
          _ => 'text/csv',
        },
        dialogTitle: l10n.healthReportTitle,
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          muffinToast(
            kind: BauToastKind.error,
            content: Text(l10n.healthReportExportError),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickRange(int year) async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(year),
      lastDate: DateTime(year, 12, 31),
      initialDateRange: _range?.start.year == year ? _range : null,
    );
    if (range != null && mounted) {
      setState(() {
        _range = range;
        _allTimeline = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final options = {for (final animal in widget.animals) animal.id: animal};
    final animal = options.containsKey(_animal) ? _animal : '';
    final animals = animal.isEmpty ? options.values : [options[animal]!];
    final years = PlusHealthReport.years(animals, now);
    final year = years.contains(_year) ? _year! : years.first;
    final report = PlusHealthReport.calculate(
      animals,
      year: year,
      now: now,
      category: _category,
      from: _range?.start.year == year ? _range?.start : null,
      to: _range?.end.year == year ? _range?.end : null,
    );
    final maxMonth = [
      ...report.monthly,
      ...report.previousMonthly,
    ].fold<int>(1, (a, b) => a > b ? a : b);
    final hasTherapy = _category == null || _category == EntryType.therapy;
    final canExport =
        report.rows.isNotEmpty ||
        report.due.isNotEmpty ||
        report.scheduledDays > 0 ||
        report.activeTherapies > 0 ||
        report.previousTotal > 0;
    final categoryKey = _category?.name ?? '';
    return SettingsPageLayout(
      title: l10n.healthReportTitle,
      children: (_, _) => [
        MuffinPerch(
          asset: 'assets/muffin_salute.webp',
          child: BauPanel(
            color: const Color(0xffdff2fd),
            stitch: const Color(0xff7fbbe0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.plusExpenseFilter, style: BauDesign.title),
                const SizedBox(height: 16),
                _filter(
                  l10n.plusExpenseAnimal,
                  animal,
                  {
                    '': l10n.plusAllAnimals,
                    for (final e in options.entries) e.key: e.value.displayName,
                  },
                  (v) => setState(() {
                    _animal = v;
                    _year = null;
                    _range = null;
                    _allTimeline = false;
                  }),
                ),
                const SizedBox(height: 16),
                _filter(
                  l10n.plusExpenseYear,
                  '$year',
                  {for (final y in years) '$y': '$y'},
                  (v) => setState(() {
                    _year = int.parse(v);
                    _range = null;
                    _allTimeline = false;
                  }),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _busy ? null : () => _pickRange(year),
                  icon: const Icon(Icons.date_range_outlined),
                  label: Text(
                    _range?.start.year == year
                        ? '${fmtDate(report.start)} – ${fmtDate(report.end)}'
                        : l10n.healthReportDateRange,
                  ),
                ),
                if (_range?.start.year == year)
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() => _range = null),
                    child: Text(l10n.healthReportFullYear),
                  ),
                const SizedBox(height: 16),
                _filter(
                  l10n.msgTipo,
                  categoryKey,
                  {
                    '': l10n.healthReportAllCategories,
                    for (final type in EntryType.values) type.name: type.label,
                  },
                  (v) => setState(() {
                    _category = EntryType.values
                        .where((t) => t.name == v)
                        .firstOrNull;
                    _allTimeline = false;
                  }),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        BauPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.msgRiepilogo, style: BauDesign.title),
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, box) {
                  final single =
                      box.maxWidth < 250 ||
                      MediaQuery.textScalerOf(context).scale(14) > 19;
                  final tiles = [
                    (
                      Icons.folder_outlined,
                      l10n.healthReportRecords,
                      report.rows.length,
                    ),
                    if (_category == null || _category == EntryType.vaccine)
                      (
                        typeIcon(EntryType.vaccine),
                        EntryType.vaccine.label,
                        report.byType[EntryType.vaccine]!,
                      ),
                    if (_category == null || _category == EntryType.visit)
                      (
                        typeIcon(EntryType.visit),
                        EntryType.visit.label,
                        report.byType[EntryType.visit]!,
                      ),
                    if (hasTherapy)
                      (
                        typeIcon(EntryType.therapy),
                        l10n.healthReportActiveTherapies,
                        report.activeTherapies,
                      ),
                    if (_category == null || _category == EntryType.surgery)
                      (
                        typeIcon(EntryType.surgery),
                        EntryType.surgery.label,
                        report.byType[EntryType.surgery]!,
                      ),
                    (
                      Icons.event_busy_outlined,
                      l10n.healthReportOverdue,
                      report.overdue(now),
                    ),
                  ];
                  return Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final tile in tiles)
                        SizedBox(
                          width: single ? box.maxWidth : (box.maxWidth - 8) / 2,
                          child: _statTile(tile.$1, tile.$2, tile.$3),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 6),
              Text(
                l10n.healthReportCurrentScope,
                style: BauDesign.body.copyWith(fontSize: 12),
              ),
              if (report.rows.isEmpty) Text(l10n.healthReportEmpty),
            ],
          ),
        ),
        const SizedBox(height: 12),
        BauPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.healthReportComparison, style: BauDesign.title),
              Text(l10n.healthReportPreviousPeriod),
              const SizedBox(height: 8),
              _metric('$year', report.rows.length),
              _metric('${year - 1}', report.previousTotal),
              const Divider(),
              for (final type in EntryType.values)
                if (_category == null || _category == type)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(child: Text(type.label)),
                        Text(
                          '${report.byType[type]} / ${report.previousByType[type]}',
                          style: BauDesign.title.copyWith(fontSize: 15),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        BauPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.healthReportMonthly, style: BauDesign.title),
              const SizedBox(height: 8),
              _monthlyChart(report, maxMonth),
            ],
          ),
        ),
        if (hasTherapy) ...[
          const SizedBox(height: 12),
          BauPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.healthReportTherapyDays, style: BauDesign.title),
                const SizedBox(height: 8),
                _metric(l10n.healthReportTherapyDays, report.scheduledDays),
                _metric(l10n.healthReportConfirmedDays, report.confirmedDays),
                _metric(
                  l10n.healthReportUnconfirmedDays,
                  report.unconfirmedDays,
                ),
                if (report.adherence != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    NumberFormat.percentPattern(L10n.code)
                        .format(report.adherence),
                    style: BauDesign.title.copyWith(fontSize: 28),
                  ),
                  LinearProgressIndicator(
                    value: report.adherence,
                    minHeight: 10,
                    borderRadius: BorderRadius.circular(5),
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  l10n.healthReportAdherenceNote,
                  style: BauDesign.body.copyWith(fontSize: 12),
                ),
              ],
            ),
          ),
        ],
        for (final trend in report.weights) ...[
          const SizedBox(height: 12),
          _weightCard(trend),
        ],
        const SizedBox(height: 12),
        BauPanel(
          color: const Color(0xffdff2fd),
          stitch: const Color(0xff7fbbe0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.healthReportDeadlines, style: BauDesign.title),
              Text(l10n.healthReportDeadlineScope),
              const SizedBox(height: 8),
              _metric(l10n.healthReportOverdue, report.overdue(now)),
              _metric(l10n.healthReportToday, report.today(now)),
              _metric(l10n.healthReportNext7, report.dueWithin(now, 7)),
              _metric(l10n.healthReportNext15, report.dueWithin(now, 15)),
              _metric(l10n.healthReportUpcoming, report.upcoming(now)),
              if (report.due.isEmpty) Text(l10n.healthReportNoDeadlines),
              for (final row
                  in (_allDeadlines ? report.due : report.due.take(12))) ...[
                const Divider(),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(typeIcon(row.entry.type)),
                  title: Text(
                    '${row.animal.displayName} · ${row.entry.displayTitle}',
                  ),
                  subtitle: Text(fmtDate(row.entry.nextDate!)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => showEntrySheet(
                    context,
                    row.animal,
                    row.entry.type,
                    entry: row.entry,
                  ),
                ),
              ],
              if (report.due.length > 12)
                TextButton(
                  onPressed: () =>
                      setState(() => _allDeadlines = !_allDeadlines),
                  child: Text(
                    _allDeadlines
                        ? l10n.healthReportLess
                        : l10n.healthReportMore,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        BauPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.healthReportTimeline, style: BauDesign.title),
              if (report.rows.isEmpty) Text(l10n.healthReportEmpty),
              for (final row
                  in (_allTimeline ? report.rows : report.rows.take(15))) ...[
                const Divider(),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(typeIcon(row.entry.type)),
                  title: Text(row.entry.displayTitle),
                  subtitle: Text(
                    '${fmtDate(row.entry.date)} · ${row.animal.displayName} · ${row.entry.type.label}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => showEntrySheet(
                    context,
                    row.animal,
                    row.entry.type,
                    entry: row.entry,
                  ),
                ),
              ],
              if (report.rows.length > 15)
                TextButton(
                  onPressed: () => setState(() => _allTimeline = !_allTimeline),
                  child: Text(
                    _allTimeline
                        ? l10n.healthReportLess
                        : l10n.healthReportMore,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        BauPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.healthReportTitle, style: BauDesign.title),
              Text(l10n.healthReportExportPrivacy),
              Material(
                type: MaterialType.transparency,
                child: CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _notes,
                  title: Text(l10n.healthReportIncludeNotes),
                  onChanged: _busy
                      ? null
                      : (v) => setState(() => _notes = v ?? false),
                ),
              ),
              for (final (format, label, icon) in [
                (
                  'pdf',
                  l10n.healthReportExportPdf,
                  Icons.picture_as_pdf_outlined,
                ),
                (
                  'xlsx',
                  l10n.healthReportExportExcel,
                  Icons.table_chart_outlined,
                ),
                ('csv', l10n.healthReportExport, Icons.download_outlined),
              ]) ...[
                const SizedBox(height: 8),
                BauPrimaryButton(
                  label: label,
                  leading: icon,
                  onTap:
                      _busy ||
                          !canExport ||
                          (format == 'csv' && report.rows.isEmpty)
                      ? null
                      : () => _export(report, format, animals, now),
                ),
              ],
              if (_busy) const Center(child: CircularProgressIndicator()),
            ],
          ),
        ),
      ],
    );
  }

  Widget _statTile(IconData icon, String label, int value) => BauPanel(
    color: const Color(0xffdff2fd),
    radius: 18,
    padding: const EdgeInsets.all(10),
    shadow: false,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 24),
        Text('$value', style: BauDesign.title.copyWith(fontSize: 26)),
        Text(label, style: BauDesign.body.copyWith(fontSize: 13)),
      ],
    ),
  );

  Widget _monthlyChart(PlusHealthReport report, int maxMonth) {
    final palette = BauPalette.of(context);
    final color = palette.accentOn(palette.panel);
    final previous = color.withValues(alpha: .45);
    return Column(
      children: [
        Wrap(
          spacing: 16,
          children: [
            for (final (year, swatch) in [
              (report.start.year, color),
              (report.start.year - 1, previous),
            ])
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(width: 13, height: 13, color: swatch),
                  const SizedBox(width: 5),
                  Text('$year', style: TextStyle(color: palette.panelInk)),
                ],
              ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 200,
          child: BarChart(
            BarChartData(
              maxY: maxMonth.toDouble() + 1,
              gridData: const FlGridData(drawVerticalLine: false),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: true, reservedSize: 32),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 26,
                    getTitlesWidget: (value, meta) {
                      final month = value.toInt();
                      if (month < 0 || month >= 12 || month.isOdd) {
                        return const SizedBox.shrink();
                      }
                      return Text(
                        DateFormat.MMM(L10n.code)
                            .format(DateTime(report.start.year, month + 1)),
                        style: const TextStyle(fontSize: 10),
                      );
                    },
                  ),
                ),
              ),
              barGroups: [
                for (var m = 0; m < 12; m++)
                  BarChartGroupData(
                    x: m,
                    barsSpace: 2,
                    barRods: [
                      BarChartRodData(
                        toY: report.monthly[m].toDouble(),
                        color: color,
                        width: 6,
                      ),
                      BarChartRodData(
                        toY: report.previousMonthly[m].toDouble(),
                        color: previous,
                        width: 6,
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _weightCard(HealthWeightTrend trend) {
    final formats = RegionalFormats.current;
    final palette = BauPalette.of(context);
    String weight(double n) => formats.weightText(n);
    final spots = [
      for (final p in trend.points)
        FlSpot(
          calendarDaysBetween(trend.points.first.date, p.date).toDouble(),
          p.value!,
        ),
    ];
    final min = trend.minimum;
    final max = trend.maximum;
    final pad = ((max - min) * .15).clamp(.1, double.infinity);
    return BauPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.regionalWeightChart(formats.weight.symbol),
            style: BauDesign.title,
          ),
          Text(
            trend.animal.displayName,
            style: BauDesign.title.copyWith(fontSize: 16),
          ),
          _weightMetric(l10n.msgUltimoPeso, weight(trend.last)),
          _weightMetric(l10n.healthReportWeightMin, weight(min)),
          _weightMetric(l10n.healthReportWeightMax, weight(max)),
          if (trend.changePercent != null)
            _weightMetric(
              l10n.healthReportWeightChange,
              NumberFormat.decimalPercentPattern(
                locale: L10n.code,
                decimalDigits: 1,
              ).format(trend.changePercent! / 100),
            ),
          if (spots.length >= 2 && spots.last.x > spots.first.x)
            SizedBox(
              height: 180,
              child: LineChart(
                LineChartData(
                  minY: (min - pad).clamp(0, double.infinity),
                  maxY: max + pad,
                  gridData: const FlGridData(drawVerticalLine: false),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(),
                    rightTitles: const AxisTitles(),
                    leftTitles: const AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 40,
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 24,
                        interval: (spots.last.x / 3).clamp(1, double.infinity),
                        getTitlesWidget: (v, meta) {
                          final first = trend.points.first.date;
                          return Text(
                            DateFormat.Md(L10n.code).format(
                              DateTime(
                                first.year,
                                first.month,
                                first.day + v.round(),
                              ),
                            ),
                            style: const TextStyle(fontSize: 10),
                          );
                        },
                      ),
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: spots,
                      color: palette.accentOn(palette.panel),
                      isCurved: false,
                      barWidth: 3,
                      dotData: const FlDotData(show: true),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _weightMetric(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: BauDesign.title.copyWith(fontSize: 16),
          ),
        ),
      ],
    ),
  );

  Widget _filter(
    String label,
    String value,
    Map<String, String> choices,
    ValueChanged<String> onChange,
  ) => DropdownButtonFormField<String>(
    key: ValueKey((label, value)),
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: [
      for (final item in choices.entries)
        DropdownMenuItem(
          value: item.key,
          child: Text(item.value, overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: _busy
        ? null
        : (v) {
            if (v != null) onChange(v);
          },
  );

  Widget _metric(String label, int value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        const SizedBox(width: 8),
        Text('$value', style: BauDesign.title.copyWith(fontSize: 17)),
      ],
    ),
  );
}

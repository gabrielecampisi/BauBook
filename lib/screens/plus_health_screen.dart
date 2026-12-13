import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../bau_design.dart';
import '../l10n.dart';
import '../models.dart';
import '../plus_health_report.dart';
import '../premium_purchases.dart';
import '../store.dart';
import '../utils.dart';
import 'settings_layout.dart';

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
  bool _allDeadlines = false;

  Future<void> _export(PlusHealthReport report, int year) async {
    if (_busy || !PremiumPurchases.instance.plusAccess || report.rows.isEmpty) {
      return;
    }
    setState(() => _busy = true);
    try {
      await FilePicker.saveFile(
        fileName: 'BauBook-health-$year.csv',
        bytes: report.csv(includeNotes: _notes, language: L10n.code),
        mimeType: 'text/csv',
        dialogTitle: l10n.healthReportExport,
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
    );
    final maxMonth = report.monthly.reduce((a, b) => a > b ? a : b);
    final categoryKey = _category?.name ?? '';
    return SettingsPageLayout(
      title: l10n.healthReportTitle,
      children: (_, _) => [
        MuffinPerch(
          child: BauPanel(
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
                  }),
                ),
                const SizedBox(height: 16),
                _filter(l10n.plusExpenseYear, '$year', {
                  for (final y in years) '$y': '$y',
                }, (v) => setState(() => _year = int.parse(v))),
                const SizedBox(height: 16),
                _filter(
                  l10n.msgTipo,
                  categoryKey,
                  {
                    '': l10n.healthReportAllCategories,
                    for (final type in EntryType.values) type.name: type.label,
                  },
                  (v) => setState(
                    () => _category = EntryType.values
                        .where((t) => t.name == v)
                        .firstOrNull,
                  ),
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
              Text(l10n.healthReportRecords, style: BauDesign.title),
              Text(
                '${report.rows.length}',
                style: BauDesign.title.copyWith(fontSize: 32),
              ),
              if (report.rows.isEmpty) Text(l10n.healthReportEmpty),
              const Divider(),
              for (final item in report.byType.entries)
                if (_category == null || item.key == _category)
                  _metric(item.key.label, item.value),
            ],
          ),
        ),
        const SizedBox(height: 12),
        BauPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.healthReportMonthly, style: BauDesign.title),
              for (var month = 0; month < 12; month++) ...[
                const SizedBox(height: 8),
                _metric(
                  DateFormat.MMMM(L10n.code).format(DateTime(year, month + 1)),
                  report.monthly[month],
                ),
                Builder(
                  builder: (context) => LinearProgressIndicator(
                    value: maxMonth == 0 ? 0 : report.monthly[month] / maxMonth,
                    color: Theme.of(context).colorScheme.primary,
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
              ],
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
              Text(l10n.healthReportDeadlines, style: BauDesign.title),
              Text(l10n.healthReportDeadlineScope),
              const SizedBox(height: 8),
              _metric(l10n.healthReportOverdue, report.overdue(now)),
              _metric(l10n.healthReportToday, report.today(now)),
              _metric(l10n.healthReportUpcoming, report.upcoming(now)),
              if (report.due.isEmpty) Text(l10n.healthReportNoDeadlines),
              for (final row
                  in (_allDeadlines ? report.due : report.due.take(12))) ...[
                const Divider(),
                Text(
                  '${row.animal.displayName} · ${row.entry.displayTitle}',
                  style: BauDesign.body,
                ),
                Text(fmtDate(row.entry.nextDate!)),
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
              Text(l10n.healthReportExport, style: BauDesign.title),
              Text(l10n.healthReportExportHint),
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
              BauPrimaryButton(
                label: l10n.healthReportExport,
                leading: Icons.download_outlined,
                busy: _busy,
                onTap: _busy || report.rows.isEmpty
                    ? null
                    : () => _export(report, year),
              ),
            ],
          ),
        ),
      ],
    );
  }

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

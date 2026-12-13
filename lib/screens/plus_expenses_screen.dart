import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../bau_design.dart';
import '../l10n.dart';
import '../models.dart';
import '../plus_expense_report.dart';
import '../premium_purchases.dart';
import '../regional_formats.dart';
import '../store.dart';
import 'settings_layout.dart';

/// Re-check access when the purchase state changes while the route is open.
class PlusExpensesScreen extends StatelessWidget {
  const PlusExpensesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final purchases = PremiumPurchases.instance;
    return ListenableBuilder(
      listenable: purchases,
      builder: (context, _) => purchases.plusAccess
          ? PlusExpenseReportView(dogs: context.watch<AppStore>().dogs)
          : SettingsPageLayout(
              title: l10n.plusExpenseTitle,
              children: (_, _) => [
                BauPanel(child: Text(l10n.plusAccessRequired)),
              ],
            ),
    );
  }
}

/// Presentation of real data. Only the guarded route opens this view.
class PlusExpenseReportView extends StatefulWidget {
  const PlusExpenseReportView({super.key, required this.dogs});
  final List<Dog> dogs;

  @override
  State<PlusExpenseReportView> createState() => _PlusExpenseReportViewState();
}

class _PlusExpenseReportViewState extends State<PlusExpenseReportView> {
  String _dogId = '';
  int? _year;
  String? _currency;

  @override
  Widget build(BuildContext context) {
    final animals = {for (final dog in widget.dogs) dog.id: dog};
    final selectedId = animals.containsKey(_dogId) ? _dogId : '';
    final entries = [
      for (final animal in animals.values)
        if (selectedId.isEmpty || animal.id == selectedId) ...animal.entries,
    ];
    final years = PlusExpenseReport.years(entries);
    final expenses = entries.where(PlusExpenseReport.hasExpense);
    final year = years.contains(_year)
        ? _year!
        : (expenses.isEmpty
              ? DateTime.now().year
              : expenses
                    .map((e) => e.date.year)
                    .reduce((a, b) => a > b ? a : b));
    final currencies = PlusExpenseReport.currencies(entries);
    final currency = currencies.contains(_currency)
        ? _currency!
        : (currencies.contains(RegionalFormats.current.currency)
              ? RegionalFormats.current.currency
              : (currencies.isEmpty
                    ? RegionalFormats.current.currency
                    : currencies.first));
    final report = PlusExpenseReport.calculate(
      entries,
      year: year,
      currency: currency,
    );
    return SettingsPageLayout(
      title: l10n.plusExpenseTitle,
      children: (_, _) => [
        MuffinPerch(
          asset: 'assets/muffin_spese.webp',
          child: BauPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.plusExpenseFilter, style: BauDesign.title),
                const SizedBox(height: 8),
                _filter<String>(
                  l10n.plusExpenseAnimal,
                  selectedId,
                  {
                    '': l10n.plusAllAnimals,
                    for (final dog in animals.values) dog.id: dog.displayName,
                  },
                  (v) => setState(() {
                    _dogId = v;
                    _year = null;
                    _currency = null;
                  }),
                ),
                const SizedBox(height: 8),
                _filter<int>(l10n.plusExpenseYear, year, {
                  for (final y in years) y: '$y',
                }, (v) => setState(() => _year = v)),
                const SizedBox(height: 8),
                _filter<String>(l10n.plusExpenseCurrency, currency, {
                  for (final c in currencies.isEmpty ? [currency] : currencies)
                    c: c,
                }, (v) => setState(() => _currency = v)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        BauPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.msgTotaleSpeso, style: BauDesign.title),
              Text(
                formatMoney(report.total, currency),
                style: BauDesign.title.copyWith(
                  fontSize: 30,
                  color: BauDesign.action,
                ),
              ),
              Text(l10n.expenseEntryCount(report.count), style: BauDesign.body),
              const Divider(),
              _metric(
                l10n.plusPreviousYear((year - 1).toString()),
                formatMoney(report.previousYearTotal, currency),
              ),
              const SizedBox(height: 8),
              _metric(
                l10n.plusActiveMonthAverage,
                formatMoney(report.averageActiveMonth, currency),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        BauPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.plusMonthlyExpenses, style: BauDesign.title),
              const SizedBox(height: 8),
              if (report.count == 0)
                Text(l10n.plusNoExpenses, style: BauDesign.body),
              for (var i = 0; i < report.monthly.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _metric(
                        DateFormat.MMMM(L10n.code)
                            .format(DateTime(year, i + 1)),
                        formatMoney(report.monthly[i], currency),
                      ),
                      const SizedBox(height: 4),
                      ExcludeSemantics(
                        child: LinearProgressIndicator(
                          value: report.maxMonth == 0
                              ? 0
                              : report.monthly[i] / report.maxMonth,
                          minHeight: 8,
                          borderRadius: BorderRadius.circular(5),
                          color: BauDesign.action,
                          backgroundColor: BauDesign.action.withValues(
                            alpha: .12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _filter<T>(
    String label,
    T value,
    Map<T, String> choices,
    ValueChanged<T> onChanged,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(label, style: BauDesign.body),
      DropdownButton<T>(
        isExpanded: true,
        value: value,
        items: [
          for (final entry in choices.entries)
            DropdownMenuItem(
              value: entry.key,
              child: Text(
                entry.value,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: (v) {
          if (v != null) onChanged(v);
        },
      ),
    ],
  );

  Widget _metric(String label, String value) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: Text(label, style: BauDesign.body)),
      const SizedBox(width: 8),
      Flexible(
        child: Text(
          value,
          textAlign: TextAlign.end,
          style: BauDesign.title.copyWith(fontSize: 15),
        ),
      ),
    ],
  );
}

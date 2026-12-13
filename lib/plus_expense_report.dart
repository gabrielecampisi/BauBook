import 'models.dart';
import 'regional_formats.dart';

/// Read-only calculations: amounts are never mixed across currencies.
class PlusExpenseReport {
  PlusExpenseReport._(
    this.year,
    this.currency,
    this.monthly,
    this.count,
    this.previousYearTotal,
  );
  final int year;
  final String currency;
  final List<double> monthly;
  final int count;
  final double previousYearTotal;

  static bool hasExpense(Entry e) =>
      e.cost != null && e.cost!.isFinite && e.cost! > 0;

  static List<int> years(Iterable<Entry> entries, {int? currentYear}) => {
    currentYear ?? DateTime.now().year,
    for (final e in entries.where(hasExpense)) e.date.year,
  }.toList()..sort((a, b) => b.compareTo(a));

  static List<String> currencies(Iterable<Entry> entries) => {
    for (final e in entries.where(hasExpense))
      RegionalFormats.validCurrency(e.costCurrency),
  }.toList()..sort();

  factory PlusExpenseReport.calculate(
    Iterable<Entry> entries, {
    required int year,
    required String currency,
  }) {
    final code = RegionalFormats.validCurrency(currency);
    final months = List<double>.filled(12, 0);
    var previous = 0.0;
    var count = 0;
    for (final e in entries) {
      if (!hasExpense(e) ||
          RegionalFormats.validCurrency(e.costCurrency) != code) {
        continue;
      }
      if (e.date.year == year) {
        months[e.date.month - 1] += e.cost!;
        count++;
      } else if (e.date.year == year - 1) {
        previous += e.cost!;
      }
    }
    return PlusExpenseReport._(
      year,
      code,
      List.unmodifiable(months),
      count,
      previous,
    );
  }

  double get total => monthly.fold(0.0, (sum, value) => sum + value);
  int get monthsWithExpenses => monthly.where((amount) => amount > 0).length;
  double get averageActiveMonth =>
      monthsWithExpenses == 0 ? 0 : total / monthsWithExpenses;
  double get maxMonth => monthly.fold(0.0, (a, b) => a > b ? a : b);
}

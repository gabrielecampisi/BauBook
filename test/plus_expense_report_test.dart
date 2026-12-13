import 'package:baubook/models.dart';
import 'package:baubook/plus_expense_report.dart';
import 'package:baubook/premium_purchases.dart';
import 'package:flutter_test/flutter_test.dart';

Entry item(int year, int month, double? cost, {String currency = 'EUR'}) =>
    Entry(
      id: 'entry',
      type: EntryType.visit,
      date: DateTime(year, month),
      cost: cost,
      costCurrency: currency,
    );

void main() {
  test(
    'Plus report filters by year and currency, without mixing currencies',
    () {
      final items = [
        item(2026, 1, 30),
        item(2026, 1, 10),
        item(2026, 3, 60),
        item(2025, 5, 70),
        item(2026, 1, 200, currency: 'USD'),
        item(2026, 1, null),
        item(2026, 1, -10),
        item(2026, 1, double.nan),
      ];
      final r = PlusExpenseReport.calculate(items, year: 2026, currency: 'EUR');
      expect(r.monthly, [40, 0, 60, 0, 0, 0, 0, 0, 0, 0, 0, 0]);
      expect(r.total, 100);
      expect(r.previousYearTotal, 70);
      expect(r.averageActiveMonth, 50);
      expect(r.count, 3);
      expect(r.maxMonth, 60);
      expect(PlusExpenseReport.currencies(items), ['EUR', 'USD']);
      expect(PlusExpenseReport.years(items, currentYear: 2027), [
        2027,
        2026,
        2025,
      ]);
      expect(
        PlusExpenseReport.calculate(items, year: 2026, currency: 'USD').total,
        200,
      );
      expect(items.first.cost, 30);
    },
  );

  test('empty report is zero and does not divide by zero', () {
    final r = PlusExpenseReport.calculate([], year: 2026, currency: 'EUR');
    expect(r.total, 0);
    expect(r.averageActiveMonth, 0);
    expect(r.count, 0);
    expect(r.maxMonth, 0);
    expect(r.monthly, List.filled(12, 0));
  });

  test('Plus uses configured Play ID and is locked in default build', () {
    expect(PremiumPurchases.productId, 'baubook_plus');
    expect(PremiumPurchases.instance.plusAccess, false);
  });
}

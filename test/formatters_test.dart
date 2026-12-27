import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/utils/currency.dart';
import 'package:money_manager/utils/formatters.dart';

void main() {
  test('formats rupees with Indian digit grouping', () {
    expect(formatMoney(0), '₹0');
    expect(formatMoney(250), '₹250');
    expect(formatMoney(14350), '₹14,350');
    expect(formatMoney(1234567), '₹12,34,567');
    expect(formatMoney(250.5), '₹250.50');
  });

  test('csv cells are quoted and formulas defused', () {
    expect(csvText('tea'), '"tea"');
    expect(csvText('say "hi"'), '"say ""hi"""');
    expect(csvText('=SUM(A1)'), '"\'=SUM(A1)"');
    expect(csvText('-5 refund'), '"\'-5 refund"');
  });

  test('month key is zero-padded (the widget compares it as text)', () {
    expect(monthKey(DateTime(2026, 3, 9)), '2026-03');
  });

  test('budget alerts fire once on crossing 80% and 100%', () {
    expect(budgetAlert('Food', 700, 50, null), isNull);
    expect(budgetAlert('Food', 700, 50, 1000), isNull);
    expect(budgetAlert('Food', 700, 100, 1000), contains('80%'));
    expect(budgetAlert('Food', 810, 50, 1000), isNull);
    expect(budgetAlert('Food', 900, 100, 1000), contains('used up'));
    expect(budgetAlert('Food', 900, 300, 1000), contains('over'));
    expect(budgetAlert('Food', 1200, 50, 1000), isNull);
    expect(budgetAlert('Food', 100, 950, 1000), contains('over'));
  });

  test('every currency formats, groups and shortens its own way', () {
    addTearDown(() => currentCurrency = currencies.first);
    for (final c in currencies) {
      currentCurrency = c;
      expect(formatMoney(1234567), contains(c.symbol));
      expect(formatMoney(0), contains('0'));
    }
    currentCurrency = currencyByCode('USD');
    expect(formatMoney(1234567.5), r'$1,234,567.50');
    expect(formatCompact(2500000), '2.5M');
    currentCurrency = currencyByCode('JPY');
    expect(formatMoney(1234.4), '¥1,234');
    currentCurrency = currencyByCode('INR');
    expect(formatMoney(1234567), '₹12,34,567');
    expect(formatCompact(2500000), '25L');
    expect(currencyByCode('nope').code, 'INR');
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:spendsense/utils/formatters.dart';

void main() {
  test('formats rupees with Indian digit grouping', () {
    expect(formatInr(0), '₹0');
    expect(formatInr(250), '₹250');
    expect(formatInr(14350), '₹14,350');
    expect(formatInr(1234567), '₹12,34,567');
    expect(formatInr(250.5), '₹250.50');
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
}

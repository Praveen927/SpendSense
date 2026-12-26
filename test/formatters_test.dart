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

  test('month key is zero-padded (the widget compares it as text)', () {
    expect(monthKey(DateTime(2026, 3, 9)), '2026-03');
  });
}

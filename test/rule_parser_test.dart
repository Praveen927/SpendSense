import 'package:flutter_test/flutter_test.dart';
import 'package:spendsense/ai/rule_parser.dart';

void main() {
  test('parses amount, category and date from a simple sentence', () {
    final r = RuleParser.parse('Paid ₹1,200 for petrol yesterday',
        now: DateTime(2026, 12, 24));
    expect(r.amount, 1200);
    expect(r.categoryName, 'Travel & Fuel');
    expect(r.date, DateTime(2026, 12, 23));
    expect(r.isComplete, isTrue);
  });

  test('parses lunch amount in rupees', () {
    final r = RuleParser.parse('Spent ₹250 on lunch');
    expect(r.amount, 250);
    expect(r.categoryName, 'Food & Dining');
  });

  test('parses a bare number and k suffix', () {
    expect(RuleParser.parse('Coffee 120').amount, 120);
    expect(RuleParser.parse('rent 12k').amount, 12000);
  });

  test('finds category in question text', () {
    expect(RuleParser.categoryIn('how much did i spend on food this month'),
        'Food & Dining');
    expect(RuleParser.categoryIn('any unusual spending'), isNull);
  });
}

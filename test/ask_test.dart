import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/ai/ask.dart';

void main() {
  final now = DateTime(2026, 12, 27); // a Sunday

  Question q(String s) => parseQuestion(s, now)!;

  test('entries and non-questions are left alone', () {
    expect(parseQuestion('dentist 4000', now), isNull);
    expect(parseQuestion('how much 500 for tea', now), isNull); // has an amount
    expect(parseQuestion('spent on dinner', now), isNull);
    expect(parseQuestion('', now), isNull);
  });

  test('kinds', () {
    expect(q('how much did I spend this month?').kind, AskKind.total);
    expect(q('how many times on coffee').kind, AskKind.count);
    expect(q('biggest expense last week').kind, AskKind.biggest);
    expect(q('which category did I spend most on?').kind, AskKind.topCategory);
    expect(q('what is my average per day').kind, AskKind.perDay);
  });

  test('periods', () {
    expect(q('how much today').from, DateTime(2026, 12, 27));
    expect(q('how much yesterday').to, DateTime(2026, 12, 27));
    expect(q('how much this week').from, DateTime(2026, 12, 21)); // Monday
    expect(q('how much last week').from, DateTime(2026, 12, 14));
    expect(q('how much last week').to, DateTime(2026, 12, 21));
    expect(q('how much last month').from, DateTime(2026, 11));
    expect(q('how much in the last 7 days').from, DateTime(2026, 12, 21));
    expect(q('how much this year').to, DateTime(2027));
    expect(q('how much?').label, 'this month'); // default
  });

  test('what it is about', () {
    expect(q('how much on food this week?').term, 'food');
    expect(q('how much did I spend on my coffee').term, 'coffee');
    expect(q('how much in total this month').term, isNull);
    expect(q('how much did I spend').term, isNull);
  });
}

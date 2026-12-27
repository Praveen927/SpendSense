import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/ai/symspell.dart';
import 'package:money_manager/ai/text.dart';

void main() {
  group('parseText', () {
    test('strips UPI rails and transaction ids, keeps the real amount', () {
      final p = parseText('Paid via GPay UPI txn 123456789012 Swiggy 250');
      expect(p.cleaned, 'Paid Swiggy 250');
      expect(p.amount, 250);
      expect(p.description, 'Swiggy');
      final q = parseText('PhonePe ref no AB12CD34EF zomato 300');
      expect(q.cleaned, 'zomato 300');
      expect(q.amount, 300);
    });

    test('amount forms and relative dates', () {
      expect(parseText('Spent ₹1,200 on petrol').amount, 1200);
      expect(parseText('rent 12k').amount, 12000);
      final now = DateTime(2026, 12, 24);
      expect(parseText('lunch 100 yesterday', now: now).date,
          DateTime(2026, 12, 23));
      expect(parseText('lunch 100', now: now).date, DateTime(2026, 12, 24));
    });

    test('description drops amount, date and filler words', () {
      expect(parseText('Paid 4000 for tooth removal yesterday').description,
          'tooth removal');
    });
  });

  group('spell correction', () {
    final dict = <String, int>{
      for (final e
          in jsonDecode(File('assets/dictionary.json').readAsStringSync())
              .entries)
        e.key as String: e.value as int,
      'swiggy': 800,
    };
    final spell = SymSpell(dict, protectedWords: SymSpell.defaultProtected);

    test('fixes typos', () {
      expect(spell.correct('swigy 250'), 'swiggy 250');
      expect(spell.correct('resturant dinnr 400'), 'restaurant dinner 400');
      expect(spell.correct('medcine 200'), 'medicine 200');
    });

    test('does not turn a real word into a different one', () {
      expect(spell.correct('snooker 300'), 'snooker 300');
    });

    test('leaves protected words, short words and numbers alone', () {
      expect(spell.correct('emi 5000'), 'emi 5000');
      expect(spell.correct('bus 40'), 'bus 40');
    });
  });

  test('splitPhrases cleans, lower-cases and removes duplicates', () {
    expect(splitPhrases(' Zerodha, groww\nMutual  Fund; zerodha ,, '),
        ['zerodha', 'groww', 'mutual fund']);
    expect(splitPhrases('   '), isEmpty);
    expect(splitPhrases('x' * 41), isEmpty); // too long to be a phrase
  });

  test('splits several entries only when each has words and an amount', () {
    expect(splitEntries('dentist 4000, taxi 200 and lunch 150'),
        ['dentist 4000', 'taxi 200', 'lunch 150']);
    expect(splitEntries('tea and biscuits 50'), ['tea and biscuits 50']);
    expect(splitEntries('rent 1,000, bus 20'), ['rent 1,000', 'bus 20']);
    expect(splitEntries('bought 2 and 3 shirts 500'),
        ['bought 2 and 3 shirts 500']);
  });

  test('amounts with other currency signs and codes', () {
    expect(parseAmount(r'coffee $4.50'), 4.5);
    expect(parseAmount('lunch €12'), 12);
    expect(parseAmount('taxi usd 20'), 20);
    expect(parseAmount(r'ticket S$15'), 15);
    expect(parseText(r'coffee $4.50').description, 'coffee');
    expect(parseText('tea 20').description, 'tea'); // 3-letter words stay
    expect(parseText('gym 500').description, 'gym');
  });
}

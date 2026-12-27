import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/ai/classifier.dart';
import 'package:money_manager/ai/embedder.dart';
import 'package:money_manager/ai/wordpiece.dart';

/// Words that share letters share meaning: enough to test the matching logic.
class _Fake implements Embedder {
  @override
  Future<Float32List> embed(String text) async {
    final v = Float32List(64);
    for (final w in text.toLowerCase().split(RegExp(r'\s+'))) {
      if (w.isNotEmpty) v[w.hashCode.abs() % 64] += 1;
    }
    final n = sqrt(v.fold<double>(0, (a, b) => a + b * b));
    if (n > 0) {
      for (var i = 0; i < 64; i++) {
        v[i] /= n;
      }
    }
    return v;
  }
}

void main() {
  Future<Classifier> make() async {
    final c = Classifier(_Fake());
    await c.add('doctor fees', 'Health & Medical');
    await c.add('movie tickets', 'Entertainment');
    await c.add('petrol', 'Travel & Fuel');
    return c;
  }

  test('picks the category of the closest example', () async {
    final c = await make();
    final r = await c.classify('doctor visit fees');
    expect(r.category, 'Health & Medical');
    expect(r.matched, 'doctor fees');
  });

  test('falls back to Others when nothing is close enough', () async {
    final c = await make();
    expect((await c.classify('xyzzy plugh')).category, 'Others');
    expect((await c.classify('')).category, 'Others');
  });

  test('a phrase the user taught beats the built-in answer', () async {
    final c = await make();
    expect((await c.classify('petrol')).category, 'Travel & Fuel');
    await c.add('petrol', 'Others'); // one-tap fix
    expect((await c.classify('petrol')).category, 'Others');
  });

  test('keeps the typed word unless the corrected one is clearly closer', () async {
    final c = await make();
    // typo: original matches nothing, corrected matches "petrol"
    expect((await c.classifyEither('petrl', 'petrol')).category, 'Travel & Fuel');
    // known word: original already matches, so the correction is ignored
    expect((await c.classifyEither('doctor fees', 'petrol')).category, 'Health & Medical');
  });

  test('removing a taught phrase makes it unknown again', () async {
    final c = await make();
    await c.add('zerodha', 'Investments');
    expect((await c.classify('zerodha')).category, 'Investments');
    c.remove('Zerodha');
    expect((await c.classify('zerodha')).category, isNot('Investments'));
  });

  test('WordPiece splits unknown words into pieces and adds CLS/SEP', () {
    final tok = WordPiece(['[PAD]', '[UNK]', '[CLS]', '[SEP]', 'tooth', 'remov', '##al']);
    expect(tok.encode('Tooth removal'), [2, 4, 5, 6, 3]);
    expect(tok.encode('zzz'), [2, 1, 3]);
  });
}

import 'dart:typed_data';

import 'embedder.dart';

class Prediction {
  final String category;
  final double similarity;
  final String? matched; // the example phrase it was closest to
  const Prediction(this.category, this.similarity, this.matched);
}

/// Nearest-example classifier: no training. Each category is defined by a
/// list of example phrases; text gets the category of its closest example.
/// One-tap fixes add more examples, so it learns the user's wording.
class Classifier {
  Classifier(this.embedder,
      {Map<String, Float32List>? cache,
      this.threshold = 0.45,
      this.fallback = 'Others'})
      : cache = cache ?? {};

  final Embedder embedder;
  final double threshold; // below this nothing is close enough
  final String fallback;
  final List<(String phrase, String category, Float32List vec)> _bank = [];
  final Map<String, Float32List> cache; // phrase -> vector, reused across runs

  int get size => _bank.length;

  Future<void> add(String phrase, String category) async {
    final p = phrase.trim().toLowerCase();
    if (p.isEmpty) return;
    final vec = cache[p] ??= await embedder.embed(p);
    _bank.removeWhere((e) => e.$1 == p); // newest answer for a phrase wins
    _bank.add((p, category, vec));
  }

  /// Classifies the user's [original] words, using the spell-[corrected]
  /// version only when the original is not recognised or the correction is
  /// clearly closer (a real word like "snooker" stays as typed).
  Future<Prediction> classifyEither(String original, String corrected,
      {double margin = 0.1}) async {
    final a = await classify(original);
    if (corrected.trim().toLowerCase() == original.trim().toLowerCase()) {
      return a;
    }
    final b = await classify(corrected);
    final useCorrected = a.similarity < threshold
        ? b.similarity > a.similarity
        : b.similarity >= a.similarity + margin;
    return useCorrected ? b : a;
  }

  void remove(String phrase) =>
      _bank.removeWhere((e) => e.$1 == phrase.trim().toLowerCase());

  /// Forgets every example of a deleted category.
  void removeCategory(String category) =>
      _bank.removeWhere((e) => e.$2 == category);

  Future<Prediction> classify(String text) async {
    final t = text.trim().toLowerCase();
    if (t.isEmpty || _bank.isEmpty) return Prediction(fallback, 0, null);
    final v = await embedder.embed(t);
    var best = -1.0;
    String? cat, phrase;
    for (final e in _bank) {
      var s = 0.0;
      for (var i = 0; i < v.length; i++) {
        s += v[i] * e.$3[i];
      }
      if (s > best) {
        best = s;
        cat = e.$2;
        phrase = e.$1;
      }
    }
    return best >= threshold
        ? Prediction(cat!, best, phrase)
        : Prediction(fallback, best, phrase);
  }
}

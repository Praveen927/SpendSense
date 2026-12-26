/// Small SymSpell: delete-based spelling correction over a trimmed
/// frequency dictionary. Used only to help the classifier find the intended
/// word; the user's own words are never replaced in what gets saved.
class SymSpell {
  SymSpell(Map<String, int> words,
      {this.maxEdit = 2, Set<String> protectedWords = const {}})
      : _freq = {for (final e in words.entries) e.key.toLowerCase(): e.value},
        _protected = protectedWords.map((w) => w.toLowerCase()).toSet() {
    for (final w in _freq.keys) {
      for (final d in _deletes(w, maxEdit)) {
        (_index[d] ??= []).add(w);
      }
    }
  }

  /// Brands and abbreviations that must never be "corrected".
  static const defaultProtected = {
    'emi', 'upi', 'sip', 'atm', 'gst', 'kfc', 'bsnl', 'hdfc', 'sbi', 'icici',
    'lic', 'ola', 'ev', 'dth', 'lpg', 'dmart', '1mg',
  };

  final int maxEdit;
  final Map<String, int> _freq;
  final Set<String> _protected;
  final Map<String, List<String>> _index = {};

  static Set<String> _deletes(String w, int depth) {
    final out = <String>{w};
    var frontier = {w};
    for (var i = 0; i < depth; i++) {
      final next = <String>{};
      for (final s in frontier) {
        for (var j = 0; j < s.length; j++) {
          next.add(s.substring(0, j) + s.substring(j + 1));
        }
      }
      out.addAll(next);
      frontier = next;
    }
    return out;
  }

  /// Optimal-string-alignment distance (insert, delete, replace, swap).
  static int distance(String a, String b) {
    final d = List.generate(
        a.length + 1, (i) => List<int>.filled(b.length + 1, 0));
    for (var i = 0; i <= a.length; i++) {
      d[i][0] = i;
    }
    for (var j = 0; j <= b.length; j++) {
      d[0][j] = j;
    }
    for (var i = 1; i <= a.length; i++) {
      for (var j = 1; j <= b.length; j++) {
        final cost = a[i - 1] == b[j - 1] ? 0 : 1;
        var v = [d[i - 1][j] + 1, d[i][j - 1] + 1, d[i - 1][j - 1] + cost]
            .reduce((x, y) => x < y ? x : y);
        if (i > 1 && j > 1 && a[i - 1] == b[j - 2] && a[i - 2] == b[j - 1]) {
          final t = d[i - 2][j - 2] + 1;
          if (t < v) v = t;
        }
        d[i][j] = v;
      }
    }
    return d[a.length][b.length];
  }

  /// Best dictionary word for [term], or null. Short words allow fewer edits
  /// so "bus" does not become "bug" and "snooker" does not become "scooter"
  /// (two edits are allowed only from 8 letters).
  String? lookup(String term) {
    final t = term.toLowerCase();
    if (_freq.containsKey(t)) return t;
    final limit = t.length < 4 ? 0 : (t.length < 8 ? 1 : maxEdit);
    if (limit == 0) return null;
    String? best;
    var bestDist = limit + 1;
    for (final c in _deletes(t, limit)) {
      for (final w in _index[c] ?? const <String>[]) {
        final dist = distance(t, w);
        if (dist > limit) continue;
        if (dist < bestDist ||
            (dist == bestDist && _freq[w]! > _freq[best]!)) {
          best = w;
          bestDist = dist;
        }
      }
    }
    return best;
  }

  /// Corrects each alphabetic word of [text]; digits and symbols are kept.
  String correct(String text) => text.replaceAllMapped(
        RegExp(r'[A-Za-z]+'),
        (m) {
          final w = m[0]!;
          final lower = w.toLowerCase();
          if (w.length < 4 || _protected.contains(lower)) return w;
          final fix = lookup(lower);
          if (fix == null || fix == lower) return w;
          return w[0] == w[0].toUpperCase()
              ? fix[0].toUpperCase() + fix.substring(1)
              : fix;
        },
      );
}

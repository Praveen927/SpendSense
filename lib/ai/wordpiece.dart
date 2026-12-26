/// BERT WordPiece tokenizer (uncased), enough for MiniLM sentence embeddings.
class WordPiece {
  WordPiece(List<String> vocab)
      : _id = {for (var i = 0; i < vocab.length; i++) vocab[i].trim(): i};
  final Map<String, int> _id;

  List<int> encode(String text, {int maxLen = 32}) {
    final cls = _id['[CLS]']!, sep = _id['[SEP]']!, unk = _id['[UNK]']!;
    final ids = <int>[cls];
    final words = text
        .toLowerCase()
        .replaceAllMapped(RegExp(r'[^\w\s]'), (m) => ' ${m[0]} ')
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty);
    for (final w in words) {
      final pieces = <int>[];
      var start = 0;
      var ok = true;
      while (start < w.length) {
        var end = w.length;
        int? found;
        while (start < end) {
          found = _id[(start > 0 ? '##' : '') + w.substring(start, end)];
          if (found != null) break;
          end--;
        }
        if (found == null) {
          ok = false;
          break;
        }
        pieces.add(found);
        start = end;
      }
      ids.addAll(ok ? pieces : [unk]);
    }
    if (ids.length > maxLen - 1) ids.removeRange(maxLen - 1, ids.length);
    ids.add(sep);
    return ids;
  }
}

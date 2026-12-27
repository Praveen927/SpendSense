import '../utils/currency.dart';

/// Deterministic text clean-up: payment tokens, amount, date, description.
class ParsedText {
  final String cleaned; // payment-rail tokens and reference numbers removed
  final double? amount;
  final DateTime date;
  const ParsedText(this.cleaned, this.amount, this.date);

  /// The words that describe what was bought (no amount, date or filler).
  String get description => _describe(cleaned);
}

final _refNo = RegExp(
    r'\b(?:ref(?:erence)?|txn|utr)\s*(?:no\.?|id|number)?\s*[:#]?\s*[a-z0-9]{6,}\b',
    caseSensitive: false);
final _rails = RegExp(
    r'\b(?:google\s*pay|gpay|phonepe|paytm|bhim|upi|imps|neft|rtgs|txn|utr|via|using|through)\b',
    caseSensitive: false);
final _longDigits = RegExp(r'\b\d{9,}\b'); // transaction ids
// A currency sign or code in front of an amount: ₹500, rs 500, $20, usd 20, S$15.
final _markers = ([
  for (final c in currencies) ...[c.symbol, c.code],
  'rs.',
  'rs'
]..sort((a, b) => b.length.compareTo(a.length)))
    .map(RegExp.escape)
    .join('|');
final _currencyWords = RegExp(
    '\\b(?:rs\\.?|rupees?|dollars?|euros?|pounds?|dirhams?|yen|${currencies.map((c) => c.code).join('|')})\\b',
    caseSensitive: false);
final _currencyPrefixed = RegExp(
    '(?:$_markers)\\s*([0-9][0-9,]*(?:\\.[0-9]+)?)\\s*([kK])?',
    caseSensitive: false);
final _plainNumber =
    RegExp(r'([0-9][0-9,]*(?:\.[0-9]+)?)\s*([kK])?', caseSensitive: false);

double? parseAmount(String text) {
  final m = _currencyPrefixed.firstMatch(text) ?? _plainNumber.firstMatch(text);
  if (m == null) return null;
  var v = double.tryParse(m.group(1)!.replaceAll(',', ''));
  if (v == null) return null;
  if (m.group(2) != null) v *= 1000;
  return v;
}

DateTime parseDate(String lower, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  if (lower.contains('day before yesterday')) {
    return today.subtract(const Duration(days: 2));
  }
  if (lower.contains('yesterday')) {
    return today.subtract(const Duration(days: 1));
  }
  if (lower.contains('tomorrow')) return today.add(const Duration(days: 1));
  return today;
}

String _describe(String text) => text
    .replaceAll(_currencyPrefixed, ' ')
    .replaceAll(_currencyWords, ' ')
    .replaceAll(
        RegExp(r'\b(today|yesterday|tomorrow|day before yesterday)\b',
            caseSensitive: false),
        ' ')
    .replaceAll(
        RegExp(r'\b(spent|paid|bought|purchase[ds]?|for|on|at|the|a|an|my)\b',
            caseSensitive: false),
        ' ')
    .replaceAll(RegExp(r'\b[0-9][0-9,]*(\.[0-9]+)?[kK]?\b'), ' ')
    .replaceAll(RegExp(r'[₹$€£¥.,!?]'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

ParsedText parseText(String input, {DateTime? now}) {
  final cleaned = input
      .replaceAll(_refNo, ' ')
      .replaceAll(_rails, ' ')
      .replaceAll(_longDigits, ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return ParsedText(cleaned, parseAmount(cleaned),
      parseDate(cleaned.toLowerCase(), now ?? DateTime.now()));
}

/// Splits "zerodha, groww\nmutual fund" into clean lower-case phrases (no duplicates,
/// at most 40 characters each) for teaching a category.
List<String> splitPhrases(String input) {
  final seen = <String>{};
  for (final raw in input.split(RegExp(r'[,\n;]'))) {
    final p = raw.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    if (p.isNotEmpty && p.length <= 40) seen.add(p);
  }
  return seen.toList();
}

/// "dentist 4000, taxi 200 and lunch 150" -> three entries. Splits only when every
/// part has its own amount and words, so "tea and biscuits 50" stays one entry
/// and "1,000" keeps its comma.
List<String> splitEntries(String input) {
  final parts = [
    for (final s in input.split(
        RegExp(r'\n|;|&|\band\b|(?<!\d),|,(?!\d)', caseSensitive: false)))
      if (s.trim().isNotEmpty) s.trim()
  ];
  final each = parts.length > 1 &&
      parts.every((p) {
        final t = parseText(p);
        return t.amount != null && t.description.isNotEmpty;
      });
  return each ? parts : [input.trim()];
}

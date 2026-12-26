import 'text.dart' show parseAmount;

enum AskKind { total, biggest, count, topCategory, perDay }

/// A question typed in the entry bar ("how much on food this week?").
/// [to] is exclusive. [term] is what it is about: a category word or a search word.
class Question {
  const Question(this.kind, this.from, this.to, this.label, this.term);
  final AskKind kind;
  final DateTime from, to;
  final String label; // "this month"
  final String? term;
}

final _opener = RegExp(
    r'^(how|what|which|where|show|total|biggest|largest|highest|average|avg)\b');

/// Reads a question, or returns null when the text is an ordinary entry
/// (it has an amount, or does not read like a question).
/// shortcut: keyword rules, not the model, so it works before the download and
/// is easy to test; upgrade to nearest-example matching if phrasing gets wild.
Question? parseQuestion(String input, DateTime now) {
  final t = input.toLowerCase().trim();
  // "last 7 days" carries a number that is not an amount.
  final noPeriod =
      t.replaceAll(RegExp(r'\b(?:last|past)\s+\d+\s+days?\b'), ' ');
  if (t.isEmpty || parseAmount(noPeriod) != null) return null;
  if (!t.contains('?') && !_opener.hasMatch(t)) return null;

  final AskKind kind;
  if (t.contains('categor')) {
    kind = AskKind.topCategory;
  } else if (t.contains('how many')) {
    kind = AskKind.count;
  } else if (RegExp(r'\b(biggest|largest|highest|costliest|most expensive)\b')
      .hasMatch(t)) {
    kind = AskKind.biggest;
  } else if (RegExp(r'\bmost\b').hasMatch(t)) {
    kind = AskKind.topCategory;
  } else if (RegExp(r'\b(average|avg|per day|daily)\b').hasMatch(t)) {
    kind = AskKind.perDay;
  } else if (RegExp(r'\b(how much|total|spent|spend)\b').hasMatch(t)) {
    kind = AskKind.total;
  } else {
    return null;
  }

  final p = _period(t, now);
  final prep = RegExp(r'\b(?:on|for|at|in|from)\s+(.+)$').firstMatch(p.rest);
  final term = (prep?.group(1) ?? '')
      .replaceAll(
          RegExp(
              r'\b(my|the|a|an|i|did|total|all|overall|expenses?|spending|money|so far)\b|[?.!]'),
          ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return Question(kind, p.from, p.to, p.label, term.isEmpty ? null : term);
}

({DateTime from, DateTime to, String label, String rest}) _period(
    String t, DateTime now) {
  DateTime day(int n) => DateTime(now.year, now.month, now.day + n);
  final monday = day(1 - now.weekday);
  String cut(Pattern r) => t.replaceFirst(r, ' ');
  RegExp r(String s) => RegExp('\\b(?:$s)\\b');

  final rolling = RegExp(r'\b(?:last|past)\s+(\d+)\s+days?\b').firstMatch(t);
  if (rolling != null) {
    final n = int.parse(rolling.group(1)!).clamp(1, 3650);
    return (
      from: day(1 - n),
      to: day(1),
      label: 'last $n days',
      rest: cut(rolling.group(0)!)
    );
  }
  final table = <(RegExp, DateTime, DateTime, String)>[
    (r('yesterday'), day(-1), day(0), 'yesterday'),
    (r('today'), day(0), day(1), 'today'),
    (r('past week'), day(-6), day(1), 'the past 7 days'),
    (r('past month'), day(-29), day(1), 'the past 30 days'),
    (r('this week'), monday, day(8 - now.weekday), 'this week'),
    (r('last week'), day(-6 - now.weekday), monday, 'last week'),
    (
      r('this month'),
      DateTime(now.year, now.month),
      DateTime(now.year, now.month + 1),
      'this month'
    ),
    (
      r('last month'),
      DateTime(now.year, now.month - 1),
      DateTime(now.year, now.month),
      'last month'
    ),
    (r('this year'), DateTime(now.year), DateTime(now.year + 1), 'this year'),
    (r('last year'), DateTime(now.year - 1), DateTime(now.year), 'last year'),
    (
      r('all time|ever|overall'),
      DateTime(2000),
      DateTime(now.year + 100),
      'all time'
    ),
  ];
  for (final e in table) {
    if (e.$1.hasMatch(t)) {
      return (from: e.$2, to: e.$3, label: e.$4, rest: cut(e.$1));
    }
  }
  return (
    from: DateTime(now.year, now.month),
    to: DateTime(now.year, now.month + 1),
    label: 'this month',
    rest: t
  );
}

import '../utils/formatters.dart';

/// The date filters of the dashboard.
enum Period {
  thisMonth('This month'),
  lastMonth('Last month'),
  last7('Last 7 days'),
  last30('Last 30 days'),
  thisYear('This year');

  const Period(this.label);
  final String label;

  /// The year view groups bars by month; the others by day.
  bool get monthly => this == thisYear;

  /// Half-open range: [from, to).
  (DateTime from, DateTime to) range(DateTime now) => switch (this) {
        thisMonth => (DateTime(now.year, now.month), DateTime(now.year, now.month + 1)),
        lastMonth => (DateTime(now.year, now.month - 1), DateTime(now.year, now.month)),
        last7 => (DateTime(now.year, now.month, now.day - 6), DateTime(now.year, now.month, now.day + 1)),
        last30 => (DateTime(now.year, now.month, now.day - 29), DateTime(now.year, now.month, now.day + 1)),
        thisYear => (DateTime(now.year), DateTime(now.year + 1)),
      };

  /// The start of every bar in the chart, including empty ones.
  List<DateTime> buckets(DateTime now) {
    final (from, to) = range(now);
    final out = <DateTime>[];
    for (var d = from; d.isBefore(to);) {
      out.add(d);
      d = monthly ? DateTime(d.year, d.month + 1) : DateTime(d.year, d.month, d.day + 1);
    }
    return out;
  }

  /// Days that have started so far in the range (at least 1), for averages.
  int elapsedDays(DateTime now) {
    final (from, to) = range(now);
    final end = now.isBefore(to) ? DateTime(now.year, now.month, now.day + 1) : to;
    return end.difference(from).inDays.clamp(1, 1 << 20);
  }
}

/// Key a bucket is stored under: `2026-12-27` (daily) or `2026-12` (monthly).
String bucketKey(DateTime d, {required bool monthly}) =>
    monthly ? monthKey(d) : dayKey(d);

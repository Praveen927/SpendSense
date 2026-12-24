import 'dart:convert';

import '../data/app_database.dart';
import '../models/models.dart';
import '../utils/formatters.dart';
import 'local_llm.dart';
import 'rule_parser.dart';

/// Result of parsing one natural-language expense sentence.
class ParsedDraft {
  final int? amount; // rupees; null when the parser found no amount
  final String categoryName; // always a valid category name
  final String description;
  final DateTime date;
  final double confidence;
  final String source; // "rule", "keyword cache", "local AI", "fallback"

  const ParsedDraft({
    required this.amount,
    required this.categoryName,
    required this.description,
    required this.date,
    required this.confidence,
    required this.source,
  });

  bool get hasAmount => amount != null && amount! > 0;
}

/// Answer to a question in the Ask screen.
class AskResult {
  final String answer;
  final bool alert;

  const AskResult({required this.answer, this.alert = false});
}

/// Hybrid AI: deterministic rules + SQL first, local LLM only when needed.
/// The LLM never does math. All totals come from SQLite (via AppDatabase).
class AiService {
  AiService(this.db, this.llm);

  final AppDatabase db;
  final LocalLlm llm;

  static const String _expenseSystemPrompt = '''
You extract one expense from a user sentence.
Reply with ONLY one JSON object. No text before or after it.
Format:
{"amount": 250, "category": "Food & Dining", "description": "Lunch", "relative_date": "today"}
Rules:
- "amount" is a number in Indian rupees. Use 0 if there is no amount.
- "category" must be one of: Food & Dining, Groceries, Travel & Fuel, Shopping, Bills & Utilities, Entertainment, Health & Medical, Subscriptions & EMIs, Miscellaneous.
- "description" is at most 4 words.
- "relative_date" must be one of: today, yesterday, tomorrow.
''';

  static const String _querySystemPrompt = '''
You turn a money question into search parameters.
Reply with ONLY one JSON object. No text before or after it.
Format:
{"category": "Food & Dining", "time_range": "this_month"}
Rules:
- "category" must be one of: Food & Dining, Groceries, Travel & Fuel, Shopping, Bills & Utilities, Entertainment, Health & Medical, Subscriptions & EMIs, Miscellaneous, all.
- "time_range" must be one of: today, yesterday, this_week, last_week, this_month, last_month, this_year.
''';

  static String? _extractJson(String raw) {
    final start = raw.indexOf('{');
    final end = raw.lastIndexOf('}');
    if (start < 0 || end <= start) return null;
    return raw.substring(start, end + 1);
  }

  Future<ParsedDraft> parseExpense(String input) async {
    final text = input.trim();
    final rule = RuleParser.parse(text);
    final lower = text.toLowerCase();

    // 1. Learned keyword cache (from one-tap category fixes).
    // Match whole words only, so "tea" does not match "instead".
    final rules = await db.keywordRules();
    String? cachedCategory;
    for (final r in rules) {
      if (r.keyword.isNotEmpty && _containsWord(lower, r.keyword)) {
        cachedCategory = await _categoryName(r.categoryId);
        break; // rules are sorted by usage_count DESC
      }
    }

    // 2. If the rule parser already has amount and category, skip the LLM.
    if (rule.isComplete && rule.amount != null) {
      return ParsedDraft(
        amount: rule.amount!.round(),
        categoryName: cachedCategory ?? rule.categoryName!,
        description: rule.description,
        date: rule.date,
        confidence: 0.99,
        source: cachedCategory != null ? 'keyword cache' : 'rule',
      );
    }

    // 3. Ask the local model for the missing parts.
    if (llm.isInstalled) {
      try {
        final raw = await llm.generate(
          system: _expenseSystemPrompt,
          user: text,
          maxOutputTokens: 160,
        );
        final jsonText = _extractJson(raw);
        if (jsonText != null) {
          final map = jsonDecode(jsonText) as Map<String, dynamic>;
          final llmAmount = (map['amount'] as num?)?.toDouble();
          final llmCategory = map['category'] as String?;
          final llmDescription = map['description'] as String?;
          final amount = rule.amount ?? llmAmount;
          final category = cachedCategory ??
              _matchCategoryName(llmCategory) ??
              rule.categoryName ??
              'Miscellaneous';
          final description = (llmDescription != null &&
                  llmDescription.trim().isNotEmpty)
              ? llmDescription.trim()
              : rule.description;
          return ParsedDraft(
            amount: (amount != null && amount > 0) ? amount.round() : null,
            categoryName: category,
            description: description,
            date: rule.date,
            confidence: 0.9,
            source: 'local AI',
          );
        }
      } catch (_) {
        // Fall through to the fallback below.
      }
    }

    // 4. Fallback: rules (and the keyword cache) only.
    return ParsedDraft(
      amount: rule.amount?.round(),
      categoryName: cachedCategory ?? rule.categoryName ?? 'Miscellaneous',
      description: rule.description,
      date: rule.date,
      confidence: rule.amount != null ? 0.7 : 0.3,
      source: cachedCategory != null ? 'keyword cache' : 'fallback',
    );
  }

  bool _containsWord(String text, String word) {
    final pattern = RegExp('(^|[^a-z])${RegExp.escape(word)}([^a-z]|\$)');
    return pattern.hasMatch(text);
  }

  Future<String?> _categoryName(int id) async {
    final cats = await db.categories();
    for (final c in cats) {
      if (c.id == id) return c.name;
    }
    return null;
  }

  String? _matchCategoryName(String? raw) {
    if (raw == null) return null;
    final lower = raw.toLowerCase().trim();
    if (lower.isEmpty) return null;
    return RuleParser.categoryIn(lower);
  }

  // ---------------------------------------------------------------------------
  // Ask SpendSense
  // ---------------------------------------------------------------------------

  Future<AskResult> ask(String question) async {
    final lower = question.toLowerCase().trim();

    if (lower.contains('unusual') ||
        lower.contains('anomal') ||
        lower.contains('spike') ||
        lower.contains('alert')) {
      return _answerAnomalies();
    }
    if (lower.contains('budget')) {
      return _answerBudget(lower);
    }

    // Rules first for typical questions. The LLM only fills missing parts.
    String? categoryName = RuleParser.categoryIn(lower);
    var range = _rangeFrom(lower);

    if ((categoryName == null || range == null) && llm.isInstalled) {
      try {
        final raw = await llm.generate(
          system: _querySystemPrompt,
          user: question,
          maxOutputTokens: 120,
        );
        final jsonText = _extractJson(raw);
        if (jsonText != null) {
          final map = jsonDecode(jsonText) as Map<String, dynamic>;
          final llmCat = map['category'] as String?;
          if (categoryName == null &&
              llmCat != null &&
              llmCat.toLowerCase() != 'all') {
            categoryName = _matchCategoryName(llmCat);
          }
          range ??= _rangeFor(map['time_range'] as String?);
        }
      } catch (_) {
        // Keep rule values.
      }
    }

    range ??= _Range('this_month', 'this month', startOfMonth(DateTime.now()),
        endOfMonth(DateTime.now()));

    final expenses = await db.expenses(from: range.from, to: range.to);
    final cats = await db.categories();
    final catById = {for (final c in cats) c.id: c};

    double total = 0;
    final byCategory = <int, double>{};
    for (final e in expenses) {
      total += e.amount;
      byCategory[e.categoryId] = (byCategory[e.categoryId] ?? 0) + e.amount;
    }

    if (categoryName != null) {
      final cat = _findCategory(cats, categoryName);
      if (cat == null) {
        return const AskResult(answer: 'I could not find that category.');
      }
      final catTotal = byCategory[cat.id] ?? 0;
      if (catTotal == 0) {
        return AskResult(
            answer: 'You spent ₹0 on ${cat.name} for ${range.label}.');
      }
      final share = total > 0 ? (catTotal / total * 100).round() : 0;
      final biggest = expenses
          .where((e) => e.categoryId == cat.id)
          .reduce((a, b) => a.amount >= b.amount ? a : b);
      return AskResult(
        answer:
            'You spent ${formatInr(catTotal)} on ${cat.name} for ${range.label} '
            '($share% of total). Top expense: ${formatInr(biggest.amount)} '
            '${biggest.description.isNotEmpty ? 'at ${biggest.description}' : ''}.',
      );
    }

    if (total == 0) {
      return AskResult(
          answer: 'You have no expenses recorded for ${range.label}.');
    }
    final top = byCategory.entries.reduce((a, b) => a.value >= b.value ? a : b);
    final topName = catById[top.key]?.name ?? 'Miscellaneous';
    return AskResult(
      answer:
          'You spent ${formatInr(total)} in total for ${range.label}. '
          'Top category: $topName (${formatInr(top.value)}).',
    );
  }

  Category? _findCategory(List<Category> cats, String name) {
    for (final c in cats) {
      if (c.name == name) return c;
    }
    return null;
  }

  _Range? _rangeFrom(String lower) {
    if (lower.contains('this month')) {
      return _rangeFor('this_month');
    }
    if (lower.contains('last month')) {
      return _rangeFor('last_month');
    }
    if (lower.contains('this week')) {
      return _rangeFor('this_week');
    }
    if (lower.contains('last week')) {
      return _rangeFor('last_week');
    }
    if (lower.contains('today')) {
      return _rangeFor('today');
    }
    if (lower.contains('yesterday')) {
      return _rangeFor('yesterday');
    }
    if (lower.contains('this year')) {
      return _rangeFor('this_year');
    }
    return null;
  }

  _Range _rangeFor(String? key) {
    final now = DateTime.now();
    final today = startOfDay(now);
    // Monday as start of week.
    final weekStart = today.subtract(Duration(days: today.weekday - 1));
    switch (key) {
      case 'today':
        return _Range('today', 'today', today, addDays(today, 1));
      case 'yesterday':
        final y = addDays(today, -1);
        return _Range('yesterday', 'yesterday', y, today);
      case 'this_week':
        return _Range('this_week', 'this week', weekStart, addDays(weekStart, 7));
      case 'last_week':
        final s = addDays(weekStart, -7);
        return _Range('last_week', 'last week', s, addDays(s, 7));
      case 'last_month':
        final s = DateTime(now.year, now.month - 1, 1);
        return _Range('last_month', 'last month', s, startOfMonth(now));
      case 'this_year':
        return _Range('this_year', 'this year', DateTime(now.year, 1, 1),
            DateTime(now.year + 1, 1, 1));
      case 'this_month':
      default:
        return _Range(
            'this_month', 'this month', startOfMonth(now), endOfMonth(now));
    }
  }

  Future<AskResult> _answerBudget(String lower) async {
    final now = DateTime.now();
    final key = monthKey(now);
    final budgets = await db.budgets(key);
    if (budgets.isEmpty) {
      return const AskResult(
          answer: 'You have not set a budget for this month yet. '
              'Open Home > Budgets to add one.');
    }
    final expenses =
        await db.expenses(from: startOfMonth(now), to: endOfMonth(now));
    final cats = await db.categories();

    final categoryName = RuleParser.categoryIn(lower);
    if (categoryName != null) {
      final cat = _findCategory(cats, categoryName);
      if (cat != null) {
        final b = budgets.where((b) => b.categoryId == cat.id).toList();
        if (b.isEmpty) {
          return AskResult(
              answer: 'No budget is set for ${cat.name} this month.');
        }
        final spent = expenses
            .where((e) => e.categoryId == cat.id)
            .fold<double>(0, (s, e) => s + e.amount);
        final left = b.first.monthlyLimit - spent;
        return AskResult(
          answer: left >= 0
              ? '${formatInr(left)} is left for ${cat.name} this month '
                  '(spent ${formatInr(spent)} of ${formatInr(b.first.monthlyLimit)}).'
              : 'You are over the ${cat.name} budget by ${formatInr(-left)} '
                  '(spent ${formatInr(spent)} of ${formatInr(b.first.monthlyLimit)}).',
          alert: left < 0,
        );
      }
    }

    final overall = budgets.where((b) => b.categoryId == null).toList();
    final totalSpent = expenses.fold<double>(0, (s, e) => s + e.amount);
    if (overall.isEmpty) {
      return AskResult(
          answer: 'You spent ${formatInr(totalSpent)} this month. '
              'No overall monthly budget is set.');
    }
    final limit = overall.first.monthlyLimit;
    final left = limit - totalSpent;
    return AskResult(
      answer: left >= 0
          ? '${formatInr(left)} is left this month '
              '(spent ${formatInr(totalSpent)} of ${formatInr(limit)}).'
          : 'You are over your monthly budget by ${formatInr(-left)} '
              '(spent ${formatInr(totalSpent)} of ${formatInr(limit)}).',
      alert: left < 0,
    );
  }

  Future<AskResult> _answerAnomalies() async {
    final now = DateTime.now();
    final today = startOfDay(now);
    final weekStart = addDays(today, -6); // last 7 days
    final baselineStart = addDays(weekStart, -28); // 4 weeks before

    final recent = await db.expenses(from: baselineStart, to: addDays(today, 1));
    final cats = await db.categories();
    final catById = {for (final c in cats) c.id: c};

    final current = <int, double>{};
    final previous = <int, double>{};
    for (final e in recent) {
      if (!e.date.isBefore(weekStart)) {
        current[e.categoryId] = (current[e.categoryId] ?? 0) + e.amount;
      } else {
        previous[e.categoryId] = (previous[e.categoryId] ?? 0) + e.amount;
      }
    }

    final flags = <String>[];
    for (final entry in current.entries) {
      final avgPerWeek = (previous[entry.key] ?? 0) / 4;
      if (avgPerWeek <= 0) continue;
      if (entry.value > avgPerWeek * 2 && entry.value - avgPerWeek > 300) {
        final percent = ((entry.value / avgPerWeek - 1) * 100).round();
        final name = catById[entry.key]?.name ?? 'Miscellaneous';
        flags.add('$name is $percent% higher this week '
            '(${formatInr(entry.value)} vs ${formatInr(avgPerWeek)} usual)');
      }
    }

    if (flags.isEmpty) {
      return const AskResult(
          answer: 'No unusual spending spikes detected this week.');
    }
    return AskResult(
      answer: 'Alert: ${flags.join('. ')}. No other unusual spikes detected.',
      alert: true,
    );
  }
}

class _Range {
  final String key;
  final String label;
  final DateTime from;
  final DateTime to;
  const _Range(this.key, this.label, this.from, this.to);
}

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show ChangeNotifier, kIsWeb;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ai/ai_service.dart';
import '../ai/local_llm.dart';
import '../data/app_database.dart';
import '../models/models.dart';
import '../utils/formatters.dart';

/// App-wide state. Screens listen to it with ListenableBuilder.
class AppController extends ChangeNotifier {
  AppController._();
  static final AppController instance = AppController._();

  final AppDatabase db = AppDatabase.instance;
  final LocalLlm llm = LocalLlm();
  late final AiService ai = AiService(db, llm);

  bool ready = false;
  bool skippedModelSetup = false;

  List<Category> categories = [];
  Map<int, Category> categoryById = {};

  /// Current month data.
  double monthTotal = 0;
  Map<int, double> monthByCategory = {};
  double? overallBudget;
  Map<int, double> categoryBudgets = {};

  /// Day-by-day totals for the current month (index 0 = day 1).
  List<double> dailyTotals = [];

  /// Most recent expenses (all time).
  List<Expense> recentExpenses = [];

  /// All expenses of the current month, newest first.
  List<Expense> monthExpenses = [];

  bool get modelInstalled {
    try {
      return llm.isInstalled;
    } catch (_) {
      return false;
    }
  }

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    skippedModelSetup = prefs.getBool('skipped_model_setup') ?? false;
    categories = await db.categories();
    categoryById = {for (final c in categories) c.id: c};
    await refresh();
    ready = true;
    notifyListeners();
  }

  Future<void> skipModelSetup(bool skip) async {
    skippedModelSetup = skip;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('skipped_model_setup', skip);
    notifyListeners();
  }

  Category categoryByName(String name) {
    for (final c in categories) {
      if (c.name == name) return c;
    }
    // Fall back to Miscellaneous (or the first category).
    for (final c in categories) {
      if (c.name == 'Miscellaneous') return c;
    }
    return categories.first;
  }

  Future<void> refresh() async {
    final now = DateTime.now();
    final from = startOfMonth(now);
    final to = endOfMonth(now);

    monthExpenses = await db.expenses(from: from, to: to);
    final all = await db.expenses();

    monthTotal = 0;
    monthByCategory = {};
    dailyTotals = List<double>.filled(now.day, 0);
    for (final e in monthExpenses) {
      monthTotal += e.amount;
      monthByCategory[e.categoryId] =
          (monthByCategory[e.categoryId] ?? 0) + e.amount;
      final day = e.date.day;
      if (day >= 1 && day <= dailyTotals.length) {
        dailyTotals[day - 1] += e.amount;
      }
    }
    // Make the line chart cumulative (spending pace).
    var running = 0.0;
    for (var i = 0; i < dailyTotals.length; i++) {
      running += dailyTotals[i];
      dailyTotals[i] = running;
    }

    recentExpenses = all.take(8).toList();

    final budgets = await db.budgets(monthKey(now));
    overallBudget = null;
    categoryBudgets = {};
    for (final b in budgets) {
      if (b.categoryId == null) {
        overallBudget = b.monthlyLimit;
      } else {
        categoryBudgets[b.categoryId!] = b.monthlyLimit;
      }
    }
    notifyListeners();
  }

  Future<int?> addExpense({
    required double amount,
    required int categoryId,
    required String description,
    required String rawInput,
    required DateTime date,
  }) async {
    if (amount <= 0) return null;
    final id = await db.insertExpense(Expense(
      amount: amount,
      categoryId: categoryId,
      description: description,
      rawInput: rawInput,
      date: date,
      createdAt: DateTime.now(),
    ));
    await refresh();
    return id;
  }

  Future<void> deleteExpense(int id) async {
    await db.deleteExpense(id);
    await refresh();
  }

  /// Puts back a deleted expense with the same id (used by Undo).
  Future<void> restoreExpense(Expense e) async {
    await db.insertExpense(e);
    await refresh();
  }

  Future<void> updateExpenseCategory(Expense e, int newCategoryId) async {
    await db.updateExpense(Expense(
      id: e.id,
      amount: e.amount,
      categoryId: newCategoryId,
      description: e.description,
      rawInput: e.rawInput,
      date: e.date,
      createdAt: e.createdAt,
    ));
    // Remember the correction: next time this word maps to the new category.
    final word = _keywordFrom(e.description);
    if (word != null) {
      await db.learnKeyword(word, newCategoryId);
    }
    await refresh();
  }

  String? _keywordFrom(String description) {
    final words = description
        .toLowerCase()
        .split(RegExp(r'[^a-z]+'))
        .where((w) => w.length >= 3)
        .toList();
    if (words.isEmpty) return null;
    return words.first;
  }

  Future<void> setOverallBudget(double limit) async {
    await db.setBudget(null, monthKey(DateTime.now()), limit);
    await refresh();
  }

  Future<void> setCategoryBudget(int categoryId, double limit) async {
    await db.setBudget(categoryId, monthKey(DateTime.now()), limit);
    await refresh();
  }

  Future<void> removeCategoryBudget(int categoryId) async {
    await db.deleteBudget(categoryId, monthKey(DateTime.now()));
    await refresh();
  }

  /// Download the on-device model (one time).
  Future<void> downloadModel(void Function(int percent) onProgress) async {
    await llm.downloadModel(onProgress);
    notifyListeners();
  }

  Future<void> removeModel() async {
    await llm.removeModel();
    notifyListeners();
  }

  /// Saves all data as JSON to the app documents folder. Returns the path.
  Future<String> exportBackup() async {
    if (kIsWeb) {
      throw UnsupportedError(
          'Backup export works in the phone app only, not in the web preview.');
    }
    final expenses = await db.expenses();
    final budgets = await db.budgets(monthKey(DateTime.now()));
    final payload = {
      'app': 'SpendSense',
      'version': 1,
      'exported_at': DateTime.now().toIso8601String(),
      'categories': [
        for (final c in categories)
          {'id': c.id, 'name': c.name, 'icon': c.icon, 'color_hex': c.colorHex}
      ],
      'transactions': [
        for (final e in expenses)
          {
            'amount': e.amount,
            'category': categoryById[e.categoryId]?.name ?? 'Miscellaneous',
            'description': e.description,
            'raw_input': e.rawInput,
            'date': e.date.toIso8601String(),
          }
      ],
      'budgets': [
        for (final b in budgets)
          {
            'category': b.categoryId == null
                ? null
                : categoryById[b.categoryId]?.name,
            'monthly_limit': b.monthlyLimit,
            'month_year': b.monthYear,
          }
      ],
    };
    final dir = await getApplicationDocumentsDirectory();
    final stamp = DateTime.now()
        .toIso8601String()
        .replaceAll(':', '-')
        .split('.')
        .first;
    final file = File(p.join(dir.path, 'spendsense_backup_$stamp.json'));
    await file.writeAsString(const JsonEncoder.withIndent('  ').convert(payload));
    return file.path;
  }
}

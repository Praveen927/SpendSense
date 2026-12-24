import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/models.dart';

/// Local SQLite store. All money data stays on the device.
class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  Database? _db;

  Future<Database> get db async => _db ??= await _open();

  Future<Database> _open() async {
    final path = kIsWeb
        ? 'spendsense.db'
        : p.join(await getDatabasesPath(), 'spendsense.db');
    return openDatabase(
      path,
      version: 1,
      onCreate: _onCreate,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT UNIQUE NOT NULL,
        icon TEXT,
        color_hex TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        amount REAL NOT NULL,
        category_id INTEGER NOT NULL,
        description TEXT,
        raw_input TEXT,
        transaction_date TEXT NOT NULL,
        created_at TEXT NOT NULL,
        is_recurring INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (category_id) REFERENCES categories (id)
      )
    ''');
    await db.execute('''
      CREATE TABLE budgets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        category_id INTEGER,
        monthly_limit REAL NOT NULL,
        month_year TEXT NOT NULL,
        FOREIGN KEY (category_id) REFERENCES categories (id)
      )
    ''');
    await db.execute('''
      CREATE TABLE keyword_rules (
        keyword TEXT PRIMARY KEY,
        category_id INTEGER NOT NULL,
        usage_count INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (category_id) REFERENCES categories (id)
      )
    ''');
    await db.execute(
        'CREATE INDEX idx_tx_date ON transactions (transaction_date)');
    await db.execute(
        'CREATE INDEX idx_tx_category ON transactions (category_id)');

    await _seedCategories(db);
  }

  Future<void> _seedCategories(Database db) async {
    const defaults = [
      ['Food & Dining', 'food', '#10B981'],
      ['Groceries', 'groceries', '#3B82F6'],
      ['Travel & Fuel', 'travel', '#F59E0B'],
      ['Shopping', 'shopping', '#A855F7'],
      ['Bills & Utilities', 'bills', '#EF4444'],
      ['Entertainment', 'entertainment', '#EC4899'],
      ['Health & Medical', 'health', '#14B8A6'],
      ['Subscriptions & EMIs', 'subscriptions', '#6366F1'],
      ['Miscellaneous', 'other', '#94A3B8'],
    ];
    for (final c in defaults) {
      await db.insert('categories', {
        'name': c[0],
        'icon': c[1],
        'color_hex': c[2],
      });
    }
  }

  Future<List<Category>> categories() async {
    final d = await db;
    final rows = await d.query('categories', orderBy: 'id ASC');
    return rows.map(Category.fromMap).toList();
  }

  Future<int> insertExpense(Expense e) async {
    final d = await db;
    return d.insert('transactions', e.toMap());
  }

  Future<void> updateExpense(Expense e) async {
    final d = await db;
    await d.update('transactions', e.toMap(),
        where: 'id = ?', whereArgs: [e.id]);
  }

  Future<void> deleteExpense(int id) async {
    final d = await db;
    await d.delete('transactions', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<Expense>> expenses({DateTime? from, DateTime? to}) async {
    final d = await db;
    final where = <String>[];
    final args = <Object?>[];
    if (from != null) {
      where.add('transaction_date >= ?');
      args.add(from.toIso8601String());
    }
    if (to != null) {
      where.add('transaction_date <= ?');
      args.add(to.toIso8601String());
    }
    final rows = await d.query(
      'transactions',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'transaction_date DESC, id DESC',
    );
    return rows.map(Expense.fromMap).toList();
  }

  Future<List<Budget>> budgets(String monthYear) async {
    final d = await db;
    final rows = await d.query('budgets',
        where: 'month_year = ?', whereArgs: [monthYear]);
    return rows.map(Budget.fromMap).toList();
  }

  Future<void> setBudget(int? categoryId, String monthYear, double limit) async {
    final d = await db;
    if (categoryId == null) {
      await d.delete('budgets',
          where: 'category_id IS NULL AND month_year = ?',
          whereArgs: [monthYear]);
    } else {
      await d.delete('budgets',
          where: 'category_id = ? AND month_year = ?',
          whereArgs: [categoryId, monthYear]);
    }
    await d.insert('budgets', {
      'category_id': categoryId,
      'monthly_limit': limit,
      'month_year': monthYear,
    });
  }

  Future<void> deleteBudget(int categoryId, String monthYear) async {
    final d = await db;
    await d.delete('budgets',
        where: 'category_id = ? AND month_year = ?',
        whereArgs: [categoryId, monthYear]);
  }

  Future<List<KeywordRule>> keywordRules() async {
    final d = await db;
    final rows = await d
        .query('keyword_rules', orderBy: 'usage_count DESC');
    return rows.map(KeywordRule.fromMap).toList();
  }

  /// Remember that [keyword] belongs to [categoryId]. Used for one-tap fixes.
  Future<void> learnKeyword(String keyword, int categoryId) async {
    final k = keyword.trim().toLowerCase();
    if (k.isEmpty) return;
    final d = await db;
    final existing = await d.query('keyword_rules',
        where: 'keyword = ?', whereArgs: [k], limit: 1);
    if (existing.isEmpty) {
      await d.insert('keyword_rules', {
        'keyword': k,
        'category_id': categoryId,
        'usage_count': 1,
      });
    } else {
      final count = (existing.first['usage_count'] as int?) ?? 0;
      await d.update(
        'keyword_rules',
        {'category_id': categoryId, 'usage_count': count + 1},
        where: 'keyword = ?',
        whereArgs: [k],
      );
    }
  }
}

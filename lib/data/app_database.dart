import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/models.dart';

/// Local SQLite store. All money data stays on the device.
class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  Database? _db;
  Future<Database> get db async => _db ??= await _open();

  Future<Database> _open() async => openDatabase(
        p.join(await getDatabasesPath(), 'spendsense3.db'),
        version: 1,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, _) async {
          await db.execute('''CREATE TABLE categories (
            id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT UNIQUE NOT NULL,
            icon TEXT NOT NULL, color_hex TEXT NOT NULL)''');
          await db.execute('''CREATE TABLE transactions (
            id INTEGER PRIMARY KEY AUTOINCREMENT, amount REAL NOT NULL,
            category_id INTEGER NOT NULL, description TEXT, raw_input TEXT,
            transaction_date TEXT NOT NULL,
            FOREIGN KEY (category_id) REFERENCES categories (id))''');
          await db.execute(
              'CREATE INDEX idx_tx_date ON transactions (transaction_date)');
          // Phrases the user taught us with a one-tap category fix.
          await db.execute('''CREATE TABLE examples (
            phrase TEXT PRIMARY KEY, category_id INTEGER NOT NULL,
            FOREIGN KEY (category_id) REFERENCES categories (id))''');
          const defaults = [
            ['Food & Dining', 'food', '#10B981'],
            ['Travel & Fuel', 'travel', '#F59E0B'],
            ['Shopping', 'shopping', '#A855F7'],
            ['Bills & Utilities', 'bills', '#EF4444'],
            ['Entertainment', 'entertainment', '#EC4899'],
            ['Health & Medical', 'health', '#14B8A6'],
            ['Others', 'other', '#94A3B8'],
          ];
          for (final c in defaults) {
            await db.insert('categories',
                {'name': c[0], 'icon': c[1], 'color_hex': c[2]});
          }
        },
      );

  Future<List<Category>> categories() async => [
        for (final r in await (await db).query('categories', orderBy: 'id'))
          Category.fromMap(r)
      ];

  Future<int> insertExpense(Expense e) async =>
      (await db).insert('transactions', e.toMap());

  Future<void> updateExpense(int id,
          {required double amount, required int categoryId, required String description}) async =>
      (await db).update(
          'transactions',
          {'amount': amount, 'category_id': categoryId, 'description': description},
          where: 'id = ?',
          whereArgs: [id]);

  Future<void> deleteExpense(int id) async =>
      (await db).delete('transactions', where: 'id = ?', whereArgs: [id]);

  Future<List<Expense>> expenses({DateTime? from, DateTime? to, int? limit}) async {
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
    final rows = await (await db).query('transactions',
        where: where.isEmpty ? null : where.join(' AND '),
        whereArgs: args.isEmpty ? null : args,
        orderBy: 'transaction_date DESC, id DESC',
        limit: limit);
    return rows.map(Expense.fromMap).toList();
  }

  Future<double> _sum(DateTime from, DateTime to) async {
    final r = await (await db).rawQuery(
        'SELECT COALESCE(SUM(amount), 0) AS t FROM transactions '
        'WHERE transaction_date >= ? AND transaction_date < ?',
        [from.toIso8601String(), to.toIso8601String()]);
    return (r.first['t'] as num).toDouble();
  }

  /// Total spent in [month]'s calendar month, computed in SQL.
  Future<double> monthTotal(DateTime month) =>
      _sum(DateTime(month.year, month.month), DateTime(month.year, month.month + 1));

  /// Total spent on [day]'s calendar day.
  Future<double> dayTotal(DateTime day) =>
      _sum(DateTime(day.year, day.month, day.day), DateTime(day.year, day.month, day.day + 1));

  static String _marks(int n) => List.filled(n, '?').join(',');

  ({String where, List<Object?> args}) _filter(DateTime from, DateTime to, Set<int>? categoryIds) => (
        where: 'transaction_date >= ? AND transaction_date < ?'
            '${categoryIds == null || categoryIds.isEmpty ? '' : ' AND category_id IN (${_marks(categoryIds.length)})'}',
        args: [from.toIso8601String(), to.toIso8601String(), ...?categoryIds],
      );

  /// Spending per category in [from, to). An empty/null [categoryIds] means all.
  Future<List<({int categoryId, double total, int count})>> spendByCategory(
      DateTime from, DateTime to, {Set<int>? categoryIds}) async {
    final f = _filter(from, to, categoryIds);
    final rows = await (await db).rawQuery(
        'SELECT category_id, SUM(amount) AS t, COUNT(*) AS n FROM transactions '
        'WHERE ${f.where} GROUP BY category_id ORDER BY t DESC',
        f.args);
    return [
      for (final r in rows)
        (categoryId: r['category_id'] as int, total: (r['t'] as num).toDouble(), count: r['n'] as int)
    ];
  }

  /// Spending per day (`2026-12-27`) or month (`2026-12`) in [from, to).
  Future<Map<String, double>> spendByBucket(DateTime from, DateTime to,
      {required bool monthly, Set<int>? categoryIds}) async {
    final f = _filter(from, to, categoryIds);
    final rows = await (await db).rawQuery(
        'SELECT substr(transaction_date, 1, ${monthly ? 7 : 10}) AS k, SUM(amount) AS t '
        'FROM transactions WHERE ${f.where} GROUP BY k',
        f.args);
    return {for (final r in rows) r['k'] as String: (r['t'] as num).toDouble()};
  }

  Future<void> addExample(String phrase, int categoryId) async =>
      (await db).insert('examples',
          {'phrase': phrase.trim().toLowerCase(), 'category_id': categoryId},
          conflictAlgorithm: ConflictAlgorithm.replace);

  Future<Map<String, int>> examples() async => {
        for (final r in await (await db).query('examples'))
          r['phrase'] as String: r['category_id'] as int
      };
}

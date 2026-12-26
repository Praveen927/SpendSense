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

  Future<void> setExpenseCategory(int id, int categoryId) async =>
      (await db).update('transactions', {'category_id': categoryId},
          where: 'id = ?', whereArgs: [id]);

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

  /// Total spent in [month]'s calendar month, computed in SQL.
  Future<double> monthTotal(DateTime month) async {
    final r = await (await db).rawQuery(
        'SELECT COALESCE(SUM(amount), 0) AS t FROM transactions '
        'WHERE transaction_date >= ? AND transaction_date < ?',
        [
          DateTime(month.year, month.month).toIso8601String(),
          DateTime(month.year, month.month + 1).toIso8601String(),
        ]);
    return (r.first['t'] as num).toDouble();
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

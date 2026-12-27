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
        p.join(await getDatabasesPath(), 'money_manager.db'),
        version: 3,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onUpgrade: (db, from, _) async {
          if (from < 2) await _createV2(db);
          if (from < 3) await _createV3(db);
        },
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
          await _createV2(db);
          await _createV3(db);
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
            await db.insert(
                'categories', {'name': c[0], 'icon': c[1], 'color_hex': c[2]});
          }
        },
      );

  // Budgets (category_id 0 = the overall monthly limit) and monthly recurring rules.
  // Small key/value store: user name, onboarding done, model download consent.
  static Future<void> _createV3(Database db) async {
    await db.execute(
        'CREATE TABLE settings (key TEXT PRIMARY KEY, value TEXT NOT NULL)');
  }

  static Future<void> _createV2(Database db) async {
    await db.execute(
        'CREATE TABLE budgets (category_id INTEGER PRIMARY KEY, amount REAL NOT NULL)');
    await db.execute('''CREATE TABLE recurring (
      id INTEGER PRIMARY KEY AUTOINCREMENT, amount REAL NOT NULL,
      category_id INTEGER NOT NULL, description TEXT NOT NULL,
      day INTEGER NOT NULL, last_added TEXT NOT NULL DEFAULT '')''');
  }

  Future<List<Category>> categories() async => [
        for (final r in await (await db).query('categories', orderBy: 'id'))
          Category.fromMap(r)
      ];

  Future<int> addCategory(String name, String icon, String colorHex) async =>
      (await db).insert(
          'categories', {'name': name, 'icon': icon, 'color_hex': colorHex});

  /// Deletes a custom category; its expenses and rules move to [fallbackId].
  Future<void> deleteCategory(int id, int fallbackId) async {
    final d = await db;
    await d.transaction((t) async {
      await t.update('transactions', {'category_id': fallbackId},
          where: 'category_id = ?', whereArgs: [id]);
      await t.update('recurring', {'category_id': fallbackId},
          where: 'category_id = ?', whereArgs: [id]);
      await t.delete('examples', where: 'category_id = ?', whereArgs: [id]);
      await t.delete('budgets', where: 'category_id = ?', whereArgs: [id]);
      await t.delete('categories', where: 'id = ?', whereArgs: [id]);
    });
  }

  Future<int> insertExpense(Expense e) async =>
      (await db).insert('transactions', e.toMap());

  Future<void> updateExpense(int id,
          {required double amount,
          required int categoryId,
          required String description,
          DateTime? date}) async =>
      (await db).update(
          'transactions',
          {
            'amount': amount,
            'category_id': categoryId,
            'description': description,
            if (date != null) 'transaction_date': date.toIso8601String(),
          },
          where: 'id = ?',
          whereArgs: [id]);

  Future<void> deleteExpense(int id) async =>
      (await db).delete('transactions', where: 'id = ?', whereArgs: [id]);

  Future<List<Expense>> expenses(
      {DateTime? from,
      DateTime? to,
      int? limit,
      String search = '',
      int? categoryId,
      bool biggestFirst = false}) async {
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
    if (categoryId != null) {
      where.add('category_id = ?');
      args.add(categoryId);
    }
    final q = search.trim();
    if (q.isNotEmpty) {
      where.add(_searchSql);
      args
        ..add(_like(q))
        ..add(_like(q));
    }
    final rows = await (await db).query('transactions',
        where: where.isEmpty ? null : where.join(' AND '),
        whereArgs: args.isEmpty ? null : args,
        orderBy: biggestFirst
            ? 'amount DESC, id DESC'
            : 'transaction_date DESC, id DESC',
        limit: limit);
    return rows.map(Expense.fromMap).toList();
  }

  static const _searchSql =
      "(description LIKE ? ESCAPE '\\' OR raw_input LIKE ? ESCAPE '\\')";

  static String _like(String q) =>
      '%${q.replaceAll('\\', '\\\\').replaceAll('%', '\\%').replaceAll('_', '\\_')}%';

  /// Total and entry count in [from, to), optionally for one category or a search word.
  Future<({double total, int count})> summary(DateTime from, DateTime to,
      {int? categoryId, String search = ''}) async {
    final where = ['transaction_date >= ?', 'transaction_date < ?'];
    final args = <Object?>[from.toIso8601String(), to.toIso8601String()];
    if (categoryId != null) {
      where.add('category_id = ?');
      args.add(categoryId);
    }
    if (search.trim().isNotEmpty) {
      where.add(_searchSql);
      args
        ..add(_like(search.trim()))
        ..add(_like(search.trim()));
    }
    final r = (await (await db).rawQuery(
            'SELECT COALESCE(SUM(amount), 0) AS t, COUNT(*) AS n '
            'FROM transactions WHERE ${where.join(' AND ')}',
            args))
        .first;
    return (total: (r['t'] as num).toDouble(), count: r['n'] as int);
  }

  Future<double> _sum(DateTime from, DateTime to) async {
    final r = await (await db).rawQuery(
        'SELECT COALESCE(SUM(amount), 0) AS t FROM transactions '
        'WHERE transaction_date >= ? AND transaction_date < ?',
        [from.toIso8601String(), to.toIso8601String()]);
    return (r.first['t'] as num).toDouble();
  }

  /// Total spent in [month]'s calendar month, computed in SQL.
  Future<double> monthTotal(DateTime month) => _sum(
      DateTime(month.year, month.month), DateTime(month.year, month.month + 1));

  /// Total spent on [day]'s calendar day.
  Future<double> dayTotal(DateTime day) => _sum(
      DateTime(day.year, day.month, day.day),
      DateTime(day.year, day.month, day.day + 1));

  static String _marks(int n) => List.filled(n, '?').join(',');

  ({String where, List<Object?> args}) _filter(
          DateTime from, DateTime to, Set<int>? categoryIds) =>
      (
        where: 'transaction_date >= ? AND transaction_date < ?'
            '${categoryIds == null || categoryIds.isEmpty ? '' : ' AND category_id IN (${_marks(categoryIds.length)})'}',
        args: [from.toIso8601String(), to.toIso8601String(), ...?categoryIds],
      );

  /// Spending per category in [from, to). An empty/null [categoryIds] means all.
  Future<List<({int categoryId, double total, int count})>> spendByCategory(
      DateTime from, DateTime to,
      {Set<int>? categoryIds}) async {
    final f = _filter(from, to, categoryIds);
    final rows = await (await db).rawQuery(
        'SELECT category_id, SUM(amount) AS t, COUNT(*) AS n FROM transactions '
        'WHERE ${f.where} GROUP BY category_id ORDER BY t DESC',
        f.args);
    return [
      for (final r in rows)
        (
          categoryId: r['category_id'] as int,
          total: (r['t'] as num).toDouble(),
          count: r['n'] as int
        )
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

  Future<void> deleteExample(String phrase) async =>
      (await db).delete('examples',
          where: 'phrase = ?', whereArgs: [phrase.trim().toLowerCase()]);

  Future<Map<String, int>> examples() async => {
        for (final r in await (await db).query('examples'))
          r['phrase'] as String: r['category_id'] as int
      };

  // ---- budgets ------------------------------------------------------------

  Future<Map<int, double>> budgets() async => {
        for (final r in await (await db).query('budgets'))
          r['category_id'] as int: (r['amount'] as num).toDouble()
      };

  /// Sets the monthly limit for [categoryId] (0 = overall); null or <= 0 removes it.
  Future<void> setBudget(int categoryId, double? amount) async {
    final d = await db;
    if (amount == null || amount <= 0) {
      await d
          .delete('budgets', where: 'category_id = ?', whereArgs: [categoryId]);
    } else {
      await d.insert('budgets', {'category_id': categoryId, 'amount': amount},
          conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  // ---- recurring ----------------------------------------------------------

  Future<List<Recurring>> recurring() async => [
        for (final r in await (await db).query('recurring', orderBy: 'day, id'))
          Recurring.fromMap(r)
      ];

  Future<void> addRecurring(Recurring r) async =>
      (await db).insert('recurring', {
        'amount': r.amount,
        'category_id': r.categoryId,
        'description': r.description,
        'day': r.day,
      });

  Future<void> deleteRecurring(int id) async =>
      (await db).delete('recurring', where: 'id = ?', whereArgs: [id]);

  /// Adds this month's expense for every rule whose day has come and that has not
  /// run this month yet. Months the app was never opened are skipped
  /// (shortcut: no back-fill; add it by hand if needed). Returns how many were added.
  Future<int> applyRecurring(DateTime now) async {
    final d = await db;
    final key = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    final last = DateTime(now.year, now.month + 1, 0).day;
    var added = 0;
    await d.transaction((t) async {
      for (final r in await t
          .query('recurring', where: 'last_added != ?', whereArgs: [key])) {
        final day = (r['day'] as int) > last ? last : r['day'] as int;
        if (now.day < day) continue;
        final text = r['description'] as String;
        await t.insert('transactions', {
          'amount': r['amount'],
          'category_id': r['category_id'],
          'description': text,
          'raw_input': '$text (monthly)',
          'transaction_date':
              DateTime(now.year, now.month, day).toIso8601String(),
        });
        await t.update('recurring', {'last_added': key},
            where: 'id = ?', whereArgs: [r['id']]);
        added++;
      }
    });
    return added;
  }

  // ---- settings -----------------------------------------------------------

  Future<String?> setting(String key) async {
    final r =
        await (await db).query('settings', where: 'key = ?', whereArgs: [key]);
    return r.isEmpty ? null : r.first['value'] as String;
  }

  Future<void> setSetting(String key, String value) async =>
      (await db).insert('settings', {'key': key, 'value': value},
          conflictAlgorithm: ConflictAlgorithm.replace);
}

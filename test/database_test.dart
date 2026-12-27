import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/data/app_database.dart';
import 'package:money_manager/models/models.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  late AppDatabase db;
  late Map<String, int> cat;

  setUpAll(() async {
    databaseFactory = databaseFactoryFfi;
    await databaseFactory
        .setDatabasesPath(Directory.systemTemp.createTempSync('ss').path);
    db = AppDatabase.instance;
    cat = {for (final c in await db.categories()) c.name: c.id};
  });

  test('seeds the 7 categories', () {
    expect(cat.keys, contains('Others'));
    expect(cat.length, 7);
  });

  test('month total is computed in SQL and ignores other months', () async {
    Future<void> add(double a, String c, String day) => db.insertExpense(Expense(
        amount: a, categoryId: cat[c]!, description: c, rawInput: c, date: DateTime.parse(day)));
    await add(1000, 'Food & Dining', '2031-03-05');
    await add(2000, 'Shopping', '2031-03-31T23:00:00');
    await add(999, 'Food & Dining', '2031-04-01');
    expect(await db.monthTotal(DateTime(2031, 3)), 3000);
    expect(await db.monthTotal(DateTime(2031, 4)), 999);
    expect(await db.monthTotal(DateTime(2031, 5)), 0);
  });

  test('editing amount, description and category, then deleting', () async {
    final id = await db.insertExpense(Expense(
        amount: 50, categoryId: cat['Others']!, description: 'x', rawInput: 'x', date: DateTime(2032, 1, 1)));
    await db.updateExpense(id, amount: 75.5, categoryId: cat['Health & Medical']!, description: 'dentist');
    var list = await db.expenses(from: DateTime(2032), to: DateTime(2033));
    expect(list.single.categoryId, cat['Health & Medical']);
    expect(list.single.amount, 75.5);
    expect(list.single.description, 'dentist');
    await db.deleteExpense(id);
    list = await db.expenses(from: DateTime(2032), to: DateTime(2033));
    expect(list, isEmpty);
  });

  test('taught phrases are stored once, newest category wins', () async {
    await db.addExample('Tooth Removal', cat['Others']!);
    await db.addExample('tooth removal', cat['Health & Medical']!);
    expect((await db.examples())['tooth removal'], cat['Health & Medical']);
    await db.deleteExample('Tooth Removal');
    expect((await db.examples()).containsKey('tooth removal'), isFalse);
  });

  test('day total counts only that calendar day', () async {
    Future<void> add(double a, DateTime d) => db.insertExpense(Expense(
        amount: a, categoryId: cat['Others']!, description: 'x', rawInput: 'x', date: d));
    await add(100, DateTime(2033, 6, 10, 0, 0, 1));
    await add(50, DateTime(2033, 6, 10, 23, 59));
    await add(7, DateTime(2033, 6, 11)); // next day, same month
    expect(await db.dayTotal(DateTime(2033, 6, 10)), 150);
    expect(await db.dayTotal(DateTime(2033, 6, 11)), 7);
    expect(await db.monthTotal(DateTime(2033, 6)), 157);
  });

  test('search matches words (and not SQL wildcards) and filters by category', () async {
    Future<void> add(String text, String c) => db.insertExpense(Expense(
        amount: 1, categoryId: cat[c]!, description: text, rawInput: text, date: DateTime(2034, 1, 1)));
    await add('Dentist 100%', 'Health & Medical');
    await add('dentist visit', 'Health & Medical');
    await add('Dinner', 'Food & Dining');
    Future<int> n({String s = '', int? c}) async =>
        (await db.expenses(from: DateTime(2034), to: DateTime(2035), search: s, categoryId: c)).length;
    expect(await n(s: 'DENT'), 2);
    expect(await n(s: '%'), 1); // a literal percent sign, not "match all"
    expect(await n(c: cat['Food & Dining']), 1);
    expect(await n(s: 'dent', c: cat['Food & Dining']), 0);
  });

  test('budgets: set, replace and remove', () async {
    await db.setBudget(0, 5000);
    await db.setBudget(cat['Food & Dining']!, 800);
    await db.setBudget(0, 6000);
    expect(await db.budgets(), {0: 6000, cat['Food & Dining']!: 800});
    await db.setBudget(0, null);
    expect((await db.budgets()).containsKey(0), isFalse);
  });

  test('recurring runs once a month, on its day, clamped to short months', () async {
    await db.addRecurring(Recurring(amount: 500, categoryId: cat['Bills & Utilities']!, description: 'Rent', day: 31));
    Future<double> feb() => db.monthTotal(DateTime(2035, 2));
    expect(await db.applyRecurring(DateTime(2035, 2, 27)), 0); // day 28 not reached yet
    expect(await db.applyRecurring(DateTime(2035, 2, 28)), 1); // 31 clamps to Feb 28
    expect(await db.applyRecurring(DateTime(2035, 2, 28)), 0); // not twice in a month
    expect(await feb(), 500);
    expect(await db.applyRecurring(DateTime(2035, 3, 31)), 1); // next month runs again
    for (final r in await db.recurring()) {
      await db.deleteRecurring(r.id!);
    }
  });

  test('deleting a custom category moves its expenses to Others', () async {
    final id = await db.addCategory('Pets', 'pets', '#7C8AFF');
    expect(Category(id, 'Pets', 'pets', '#7C8AFF').isCustom, isTrue);
    await db.insertExpense(Expense(
        amount: 9, categoryId: id, description: 'food', rawInput: 'food', date: DateTime(2036, 1, 1)));
    await db.addExample('kibble', id);
    await db.setBudget(id, 100);
    await db.deleteCategory(id, cat['Others']!);
    final list = await db.expenses(from: DateTime(2036), to: DateTime(2037));
    expect(list.single.categoryId, cat['Others']);
    expect((await db.examples()).containsKey('kibble'), isFalse);
    expect((await db.budgets()).containsKey(id), isFalse);
    expect((await db.categories()).length, 7);
  });

  test('settings: missing is null, set then replace', () async {
    expect(await db.setting('name'), isNull);
    await db.setSetting('name', 'Asha');
    await db.setSetting('name', 'Ravi');
    expect(await db.setting('name'), 'Ravi');
  });

  test('summary counts a category or a search word in a period', () async {
    Future<void> add(double a, String c, String d, String day) =>
        db.insertExpense(Expense(
            amount: a, categoryId: cat[c]!, description: d, rawInput: d, date: DateTime.parse(day)));
    await add(100, 'Food & Dining', 'Coffee', '2034-05-02');
    await add(250, 'Food & Dining', 'Dinner', '2034-05-03');
    await add(900, 'Shopping', 'Coffee maker', '2034-05-04');
    await add(50, 'Food & Dining', 'Coffee', '2034-06-01');
    final may = DateTime(2034, 5), june = DateTime(2034, 6);
    expect((await db.summary(may, june)).total, 1250);
    final food = await db.summary(may, june, categoryId: cat['Food & Dining']);
    expect((food.total, food.count), (350, 2));
    expect((await db.summary(may, june, search: 'coffee')).count, 2);
    final top = await db.expenses(from: may, to: june.subtract(const Duration(microseconds: 1)), limit: 1, biggestFirst: true);
    expect(top.single.amount, 900);
  });

  test('editing can move an expense to another day', () async {
    final id = await db.insertExpense(Expense(
        amount: 10, categoryId: cat['Others']!, description: 'move me', rawInput: 'x', date: DateTime(2036, 1, 5, 9, 30)));
    await db.updateExpense(id,
        amount: 10, categoryId: cat['Others']!, description: 'move me', date: DateTime(2036, 1, 20, 9, 30));
    final e = (await db.expenses(search: 'move me')).single;
    expect(e.date, DateTime(2036, 1, 20, 9, 30));
    expect(await db.dayTotal(DateTime(2036, 1, 5)), 0);
    expect(await db.dayTotal(DateTime(2036, 1, 20)), 10);
  });
}

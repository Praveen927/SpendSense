import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:spendsense/data/app_database.dart';
import 'package:spendsense/models/models.dart';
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
}

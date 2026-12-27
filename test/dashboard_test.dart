import 'dart:io';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/dashboard/period.dart';
import 'package:money_manager/data/app_database.dart';
import 'package:money_manager/models/models.dart';
import 'package:money_manager/screens/dashboard_screen.dart';
import 'package:money_manager/widgets/glass.dart';
import 'package:money_manager/state/app_state.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  group('Period', () {
    final now = DateTime(2026, 12, 27);

    test('ranges are half-open and handle the year boundary', () {
      expect(Period.thisMonth.range(now), (DateTime(2026, 12), DateTime(2027)));
      expect(Period.lastMonth.range(now), (DateTime(2026, 11), DateTime(2026, 12)));
      expect(Period.lastMonth.range(DateTime(2027, 1, 15)),
          (DateTime(2026, 12), DateTime(2027, 1)));
      expect(Period.last7.range(now), (DateTime(2026, 12, 21), DateTime(2026, 12, 28)));
      expect(Period.thisYear.range(now), (DateTime(2026), DateTime(2027)));
    });

    test('buckets cover the whole range, empty days included', () {
      expect(Period.thisMonth.buckets(now).length, 31);
      expect(Period.lastMonth.buckets(now).length, 30);
      expect(Period.last7.buckets(now).length, 7);
      expect(Period.last30.buckets(now).length, 30);
      expect(Period.thisYear.buckets(now).length, 12);
      expect(Period.thisYear.buckets(now)[1], DateTime(2026, 2));
    });

    test('elapsed days only count days that have started', () {
      expect(Period.thisMonth.elapsedDays(now), 27);
      expect(Period.thisMonth.elapsedDays(DateTime(2026, 12, 1)), 1);
      expect(Period.lastMonth.elapsedDays(now), 30);
      expect(Period.last7.elapsedDays(now), 7);
    });

    test('bucket keys match what SQL groups by', () {
      expect(bucketKey(DateTime(2026, 3, 9), monthly: false), '2026-03-09');
      expect(bucketKey(DateTime(2026, 3, 9), monthly: true), '2026-03');
    });
  });

  group('dashboard data', () {
    late AppDatabase db;
    late Map<String, int> cat;

    setUpAll(() async {
      databaseFactory = databaseFactoryFfi;
      await databaseFactory
          .setDatabasesPath(Directory.systemTemp.createTempSync('ss').path);
      db = AppDatabase.instance;
      cat = {for (final c in await db.categories()) c.name: c.id};
      Future<void> add(double a, String c, DateTime d) => db.insertExpense(Expense(
          amount: a, categoryId: cat[c]!, description: c, rawInput: c, date: d));
      await add(100, 'Food & Dining', DateTime(2034, 5, 1));
      await add(300, 'Food & Dining', DateTime(2034, 5, 1, 21, 30));
      await add(50, 'Shopping', DateTime(2034, 5, 2));
      await add(900, 'Shopping', DateTime(2034, 6, 1)); // next month: out of range
    });

    final from = DateTime(2034, 5);
    final to = DateTime(2034, 6);

    test('sums per category in SQL, largest first, end of range excluded', () async {
      final r = await db.spendByCategory(from, to);
      expect(r.map((e) => (e.categoryId, e.total, e.count)).toList(), [
        (cat['Food & Dining'], 400.0, 2),
        (cat['Shopping'], 50.0, 1),
      ]);
    });

    test('category filter applies to both queries', () async {
      final ids = {cat['Shopping']!};
      expect((await db.spendByCategory(from, to, categoryIds: ids)).single.total, 50);
      expect(await db.spendByBucket(from, to, monthly: false, categoryIds: ids),
          {'2034-05-02': 50.0});
      // An empty set means "all", the same as no filter.
      expect((await db.spendByCategory(from, to, categoryIds: {})).length, 2);
    });

    test('buckets by day and by month', () async {
      expect(await db.spendByBucket(from, to, monthly: false),
          {'2034-05-01': 400.0, '2034-05-02': 50.0});
      expect(await db.spendByBucket(DateTime(2034), DateTime(2035), monthly: true),
          {'2034-05': 450.0, '2034-06': 900.0});
    });
  });

  group('DashboardScreen', () {
    // SQLite answers on real threads, so let real time pass until [until] shows.
    Future<void> settle(WidgetTester tester, Finder until) async {
      for (var i = 0; i < 40; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump();
        if (until.evaluate().isNotEmpty) return;
      }
      fail('never saw ${until.describeMatch(Plurality.one)}');
    }

    testWidgets('draws both charts for this month and filters by category',
        (tester) async {
      await tester.runAsync(() async {
        databaseFactory = databaseFactoryFfi;
        await databaseFactory
            .setDatabasesPath(Directory.systemTemp.createTempSync('ss').path);
        final db = AppDatabase.instance;
        final cats = await db.categories();
        final now = DateTime.now();
        for (final (i, c) in cats.take(3).indexed) {
          await db.insertExpense(Expense(
              amount: 100.0 * (i + 1),
              categoryId: c.id,
              description: c.name,
              rawInput: c.name,
              date: DateTime(now.year, now.month, 1 + i)));
        }
        AppState.instance.categories = cats;
      });

      await tester.binding.setSurfaceSize(const Size(360, 1600));
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: DashboardScreen())));
      await settle(tester, find.byType(PieChart));

      expect(find.byType(PieChart), findsOneWidget);
      expect(find.byType(LineChart), findsOneWidget);
      expect(find.textContaining('₹600', findRichText: true), findsWidgets); // total

      // Picking one category narrows the total.
      await tester.tap(find.widgetWithText(PillChip, AppState.instance.categories[0].name));
      await settle(tester, find.textContaining('₹100', findRichText: true));
      expect(find.textContaining('₹100', findRichText: true), findsWidgets);

      // A period with no data shows the empty state instead of charts.
      await tester.tap(find.text('Last month'));
      await settle(tester, find.text('No expenses for these filters'));
      expect(find.text('No expenses for these filters'), findsOneWidget);
      expect(find.byType(PieChart), findsNothing);
    });
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:spendsense/ai/ai_service.dart';
import 'package:spendsense/ai/local_llm.dart';
import 'package:spendsense/data/app_database.dart';
import 'package:spendsense/models/models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late AppDatabase db;
  late AiService ai;

  setUpAll(() async {
    databaseFactory = databaseFactoryFfi;
    final dir = await getDatabasesPath();
    await databaseFactory.deleteDatabase(p.join(dir, 'spendsense.db'));
  });

  setUp(() async {
    db = AppDatabase.instance;
    ai = AiService(db, LocalLlm());
  });

  test('seeds default categories', () async {
    final cats = await db.categories();
    expect(cats.length, 9);
    expect(cats.first.name, 'Food & Dining');
  });

  test('stores and sums expenses in a date range', () async {
    final cats = await db.categories();
    final food = cats.firstWhere((c) => c.name == 'Food & Dining');
    final travel = cats.firstWhere((c) => c.name == 'Travel & Fuel');
    final now = DateTime.now();
    await db.insertExpense(Expense(
      amount: 250,
      categoryId: food.id,
      description: 'Lunch',
      rawInput: 'Spent 250 on lunch',
      date: now,
      createdAt: now,
    ));
    await db.insertExpense(Expense(
      amount: 1200,
      categoryId: travel.id,
      description: 'Petrol',
      rawInput: 'Paid 1200 for petrol',
      date: now,
      createdAt: now,
    ));
    final list = await db.expenses(
        from: DateTime(now.year, now.month, 1),
        to: DateTime(now.year, now.month + 1, 1));
    expect(list.length, 2);
    expect(list.fold<double>(0, (s, e) => s + e.amount), 1450);
  });

  test('learns keyword rules and applies them in parsing', () async {
    final cats = await db.categories();
    final shopping = cats.firstWhere((c) => c.name == 'Shopping');
    await db.learnKeyword('zara', shopping.id);
    await db.learnKeyword('zara', shopping.id);
    final rules = await db.keywordRules();
    expect(rules.first.keyword, 'zara');
    expect(rules.first.usageCount, 2);

    // Even though "dress" is unknown, the learned keyword picks the category.
    final draft = await ai.parseExpense('Bought a dress at Zara 1800');
    expect(draft.amount, 1800);
    expect(draft.categoryName, 'Shopping');
    expect(draft.source, 'keyword cache');

    // "tea" must not match inside another word like "instead".
    final draft2 = await ai.parseExpense('Paid 90 instead of 100 for auto');
    expect(draft2.categoryName, 'Travel & Fuel');
  });

  test('answers spending and budget questions from SQL', () async {
    final cats = await db.categories();
    final food = cats.firstWhere((c) => c.name == 'Food & Dining');
    final now = DateTime.now();
    final key =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}';
    await db.setBudget(null, key, 25000);
    await db.setBudget(food.id, key, 3000);

    final spending = await ai.ask('How much did I spend on food this month?');
    expect(spending.answer, contains('₹250'));
    expect(spending.answer, contains('Food & Dining'));

    final budget = await ai.ask('How much budget is left for food?');
    expect(budget.answer, contains('₹2,750'));
    expect(budget.alert, isFalse);

    final overall = await ai.ask('How much budget is left?');
    expect(overall.answer, contains('₹23,550'));

    final unusual = await ai.ask('Any unusual spending?');
    expect(unusual.alert, isFalse);
    expect(unusual.answer, contains('No unusual spending'));
  });

  test('updates a budget and deletes it', () async {
    final cats = await db.categories();
    final food = cats.firstWhere((c) => c.name == 'Food & Dining');
    final now = DateTime.now();
    final key =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}';
    await db.setBudget(food.id, key, 3000);
    await db.setBudget(food.id, key, 5000);
    final budgets = await db.budgets(key);
    final foodBudgets = budgets.where((b) => b.categoryId == food.id).toList();
    expect(foodBudgets.length, 1);
    expect(foodBudgets.first.monthlyLimit, 5000);
    await db.deleteBudget(food.id, key);
    final after = await db.budgets(key);
    expect(after.where((b) => b.categoryId == food.id), isEmpty);
  });
}

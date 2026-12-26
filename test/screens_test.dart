import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spendsense/data/app_database.dart';
import 'package:spendsense/models/models.dart';
import 'package:spendsense/screens/home_screen.dart';
import 'package:spendsense/screens/more_screen.dart';
import 'package:spendsense/screens/onboarding_screen.dart';
import 'package:spendsense/screens/splash_screen.dart';
import 'package:spendsense/screens/transactions_screen.dart';
import 'package:spendsense/state/app_state.dart';
import 'package:spendsense/theme.dart';
import 'package:spendsense/widgets/glass.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Smoke test: each screen lays out on a small phone without overflow or errors.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  Widget app(Widget screen) => MaterialApp(
        theme: buildAppTheme(),
        builder: (_, child) => AppBackground(child: child!),
        home: Scaffold(body: screen),
      );

  setUpAll(() async {
    databaseFactory = databaseFactoryFfi;
    await databaseFactory.setDatabasesPath(Directory.systemTemp.createTempSync('ss').path);
    final cats = await AppDatabase.instance.categories();
    final now = DateTime.now();
    final s = AppState.instance;
    s.categories = cats;
    s.expenses = s.recent = [
      for (var i = 0; i < 3; i++)
        Expense(
            id: i + 1,
            amount: 120.5 * (i + 1),
            categoryId: cats[i].id,
            description: 'A rather long description to test ellipsis ${cats[i].name}',
            rawInput: 'x',
            date: DateTime(now.year, now.month, now.day, 8, 30)),
    ];
    s.monthTotal = 123456.5;
    s.dayTotal = 120;
    s.lastMonthTotal = 5000;
    s.monthCount = 3;
    s.monthByCategory = {cats[0].id: 300};
    s.budgets = {0: 150000};
    // The home-screen widget plugin has no native side in tests.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('home_widget'), (_) async => null);
  });

  for (final (name, screen) in [
    ('home', HomeScreen(onViewAll: () {})),
    ('transactions', const TransactionsScreen()),
    ('more', const MoreScreen()),
  ]) {
    testWidgets('$name renders on a 360x740 phone', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 740));
      await tester.pumpWidget(app(screen));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('splash renders', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 740));
    await tester.pumpWidget(app(const SplashScreen()));
    await tester.pump(const Duration(milliseconds: 1000));
    expect(find.text('SpendSense'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('onboarding asks the name, then for download consent', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 740));
    AppState.instance.modelOnDevice = false;
    String? name;
    bool? download;
    await tester.pumpWidget(app(OnboardingScreen(onDone: (n, d) {
      name = n;
      download = d;
    })));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('we call you', findRichText: true), findsOneWidget);

    // Continue does nothing until a name is typed.
    await tester.tap(find.text('Continue'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Download now'), findsNothing);

    await tester.enterText(find.byType(TextField), '  Asha ');
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Download now'), findsOneWidget);
    expect(download, isNull); // nothing decided yet: no download without a yes

    await tester.tap(find.text('Not now'));
    expect(name?.trim(), 'Asha');
    expect(download, isFalse);
    expect(tester.takeException(), isNull);
  });
}

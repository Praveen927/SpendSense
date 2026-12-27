import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/widgets/glass.dart';
import 'package:money_manager/widgets/motion.dart';

void main() {
  Widget host(Widget w) => MaterialApp(home: Scaffold(body: Center(child: w)));

  testWidgets(
      'MoneyText shows the first amount at once and counts to a new one',
      (tester) async {
    await tester.pumpWidget(host(const MoneyText(100)));
    expect(find.textContaining('100', findRichText: true), findsOneWidget);
    await tester.pumpWidget(host(const MoneyText(500)));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.textContaining('500', findRichText: true),
        findsNothing); // on its way
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.textContaining('500', findRichText: true), findsOneWidget);
  });

  testWidgets('Pressable still taps, and FadeSlideIn ends fully visible',
      (tester) async {
    var taps = 0;
    await tester.pumpWidget(host(FadeSlideIn(
        index: 2,
        child: Pressable(onTap: () => taps++, child: const Text('go')))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('go'));
    expect(taps, 1);
    expect(tester.widget<Opacity>(find.byType(Opacity)).opacity, 1);
  });
}

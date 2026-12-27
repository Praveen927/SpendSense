import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/dashboard/month_grid.dart';

void main() {
  test('month grid starts on Monday and has every day once', () {
    final dec = monthGrid(DateTime(2026, 12)); // 1 Dec 2026 is a Tuesday
    expect(dec.length, 1 + 31);
    expect(dec.first, isNull);
    expect(dec[1], DateTime(2026, 12, 1));
    expect(dec.last, DateTime(2026, 12, 31));

    final mon = monthGrid(DateTime(2026, 6)); // 1 Jun 2026 is a Monday
    expect(mon.first, DateTime(2026, 6, 1));
    expect(mon.length, 30);

    expect(
        monthGrid(DateTime(2028, 2)).whereType<DateTime>().length, 29); // leap
    expect(monthGrid(DateTime(2027, 2)).whereType<DateTime>().length, 28);
  });
}

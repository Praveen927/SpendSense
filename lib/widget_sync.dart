import 'package:home_widget/home_widget.dart';

import 'utils/formatters.dart';

/// Pushes today's and this month's totals to the Android home-screen widget.
class WidgetSync {
  static const provider = 'com.spendsense.spendsense.SpendWidgetProvider';

  static Future<void> update(double today, double month) async {
    final now = DateTime.now();
    await HomeWidget.saveWidgetData('today', formatInr(today));
    await HomeWidget.saveWidgetData('month', formatInr(month));
    // The widget shows zero if these no longer match the current day/month.
    await HomeWidget.saveWidgetData('day', _day(now));
    await HomeWidget.saveWidgetData('monthKey', monthKey(now));
    await HomeWidget.updateWidget(qualifiedAndroidName: provider);
  }

  static String _day(DateTime d) =>
      '${monthKey(d)}-${d.day.toString().padLeft(2, '0')}';
}

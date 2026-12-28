import 'package:home_widget/home_widget.dart';

import 'utils/formatters.dart';

/// Pushes today's and this month's totals, and the last 7 days, to the Android home-screen widget.
class WidgetSync {
  static const provider = 'com.pk_solutions.money_manager.SpendWidgetProvider';

  /// [week] maps `yyyy-MM-dd` to that day's spend; missing days count as zero.
  static Future<void> update(
      double today, double month, Map<String, double> week) async {
    final now = DateTime.now();
    await HomeWidget.saveWidgetData('zero', formatMoney(0));
    await HomeWidget.saveWidgetData('today', formatMoney(today));
    await HomeWidget.saveWidgetData('month', formatMoney(month));
    // The widget shows zero if these no longer match the current day/month.
    await HomeWidget.saveWidgetData('day', dayKey(now));
    await HomeWidget.saveWidgetData('monthKey', monthKey(now));
    // Days, not a picture: the widget draws the bars itself and slides the window at midnight.
    await HomeWidget.saveWidgetData('week',
        [for (final e in week.entries) '${e.key}:${e.value}'].join(','));
    await HomeWidget.updateWidget(qualifiedAndroidName: provider);
  }
}

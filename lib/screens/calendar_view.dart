import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:solar_icons/solar_icons.dart';

import '../dashboard/month_grid.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/formatters.dart';
import '../widgets/expense_tile.dart';
import '../widgets/glass.dart';

/// A month grid showing what was spent each day. Tap a day to list its entries.
class CalendarView extends StatefulWidget {
  const CalendarView({super.key});
  @override
  State<CalendarView> createState() => _CalendarViewState();
}

class _CalendarViewState extends State<CalendarView> {
  final _app = AppState.instance;
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  late DateTime _selected = _today;
  Map<String, double> _spend = {};
  List<Expense> _entries = [];
  int _seenVersion = -1;

  static DateTime get _today {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  @override
  void initState() {
    super.initState();
    _app.addListener(_onApp);
    _load();
  }

  @override
  void dispose() {
    _app.removeListener(_onApp);
    super.dispose();
  }

  // Edits and deletes bump dataVersion; reload then.
  void _onApp() {
    if (_app.dataVersion != _seenVersion) _load();
  }

  Future<void> _load() async {
    _seenVersion = _app.dataVersion;
    final month = _month, day = _selected;
    final spend = await _app.db.spendByBucket(
        month, DateTime(month.year, month.month + 1),
        monthly: false);
    final entries = await _app.db.expenses(
        from: day,
        to: DateTime(day.year, day.month, day.day + 1)
            .subtract(const Duration(microseconds: 1)));
    if (!mounted || month != _month || day != _selected) return;
    setState(() {
      _spend = spend;
      _entries = entries;
    });
  }

  void _go(int months) {
    final m = DateTime(_month.year, _month.month + months);
    setState(() {
      _month = m;
      // Land on today in the current month, otherwise on the 1st.
      final now = _today;
      _selected = (m.year == now.year && m.month == now.month) ? now : m;
    });
    _load();
  }

  void _pick(DateTime d) {
    setState(() => _selected = d);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final now = _today;
    final isCurrent = _month.year == now.year && _month.month == now.month;
    final total = _spend.values.fold(0.0, (a, b) => a + b);
    final peak = _spend.values.fold(0.0, (a, b) => a > b ? a : b);
    final dayTotal = _entries.fold(0.0, (a, e) => a + e.amount);
    const weekdays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      GlassCard(
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 12),
        child: Column(children: [
          Row(children: [
            IconButton(
                tooltip: 'Previous month',
                onPressed: () => _go(-1),
                icon: const Icon(SolarIconsOutline.altArrowLeft)),
            Expanded(
              child: Column(children: [
                Text(DateFormat('MMMM yyyy').format(_month),
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w500)),
                const SizedBox(height: 2),
                Text('Spent ${formatMoney(total)}',
                    style:
                        const TextStyle(color: AppColors.muted, fontSize: 13)),
              ]),
            ),
            IconButton(
                tooltip: 'Next month',
                onPressed: isCurrent ? null : () => _go(1),
                icon: const Icon(SolarIconsOutline.altArrowRight)),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            for (final w in weekdays)
              Expanded(
                  child: Center(
                      child: Text(w,
                          style: const TextStyle(
                              color: AppColors.faint, fontSize: 11)))),
          ]),
          const SizedBox(height: 4),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            child: GridView.count(
              key: ValueKey(_month),
              crossAxisCount: 7,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 0.8,
              children: [
                for (final d in monthGrid(_month))
                  if (d == null)
                    const SizedBox.shrink()
                  else
                    _cell(d, _spend[dayKey(d)] ?? 0, peak, now),
              ],
            ),
          ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
        child: Row(children: [
          Expanded(
              child: Text(dateLabel(_selected),
                  style: const TextStyle(color: AppColors.muted))),
          Text(formatMoney(dayTotal),
              style: const TextStyle(fontWeight: FontWeight.w500)),
        ]),
      ),
      if (_entries.isEmpty)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 24),
          child: Center(
              child: Text('Nothing spent this day',
                  style: TextStyle(color: AppColors.muted))),
        )
      else
        for (final e in _entries) ExpenseTile(e),
    ]);
  }

  Widget _cell(DateTime d, double v, double peak, DateTime now) {
    final future = d.isAfter(now);
    final selected = d == _selected;
    final isToday = d == now;
    return GestureDetector(
      onTap: future ? null : () => _pick(d),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          // The more spent, the stronger the tint.
          color: v > 0
              ? AppColors.accent.withValues(alpha: 0.12 + 0.38 * (v / peak))
              : AppColors.glass(0.04),
          border: Border.all(
              color: selected
                  ? AppColors.ink
                  : isToday
                      ? AppColors.accent
                      : Colors.transparent,
              width: 1.5),
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('${d.day}',
              style: TextStyle(
                  fontSize: 13,
                  color: future ? AppColors.faint : AppColors.text)),
          if (v > 0)
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('${currentCurrency.symbol}${formatCompact(v)}',
                  style: const TextStyle(fontSize: 10, color: AppColors.muted)),
            ),
        ]),
      ),
    );
  }
}

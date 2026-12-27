import 'package:flutter/material.dart';

import '../widgets/expense_tile.dart';
import '../widgets/glass.dart';
import '../widgets/motion.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/formatters.dart';
import '../widgets/budget_bar.dart';
import 'package:solar_icons/solar_icons.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.onViewAll});
  final VoidCallback onViewAll; // opens the Transactions tab
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final _app = AppState.instance;
  @override
  void initState() {
    super.initState();
    _app.addListener(_onApp);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _app.removeListener(_onApp);
    super.dispose();
  }

  // Back from the background (maybe after midnight): refresh the day/month
  // totals and the widget.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _app.refresh();
  }

  void _onApp() {
    if (mounted) setState(() {});
  }

  static String _greeting() {
    final h = DateTime.now().hour;
    return h < 12
        ? 'Good morning!'
        : (h < 17 ? 'Good afternoon!' : 'Good evening!');
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 120),
        children: [
          Row(children: [
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_greeting(),
                        style: const TextStyle(
                            color: AppColors.muted, fontSize: 14)),
                    Text(
                        _app.userName.isEmpty ? 'Money Manager' : _app.userName,
                        style: const TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w500)),
                  ]),
            ),
            RoundButton(
                icon: SolarIconsOutline.magnifier,
                tooltip: 'Search expenses',
                onTap: widget.onViewAll),
          ]),
          const SizedBox(height: 24),
          _modelBanner(),
          const TwoToneTitle('Total Spent', 'This month'),
          const SizedBox(height: 16),
          FadeSlideIn(child: _hero()),
          const SizedBox(height: 16),
          const SizedBox(height: 28),
          Row(children: [
            const Expanded(
                child: Text('Overview',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.w500))),
            Text('This month', style: TextStyle(color: AppColors.glass(0.6))),
          ]),
          const SizedBox(height: 12),
          FadeSlideIn(index: 1, child: _stats()),
          const SizedBox(height: 20),
          FadeSlideIn(index: 2, child: _history()),
        ],
      ),
    );
  }

  Widget _hero() {
    final budget = _app.budgets[0];
    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
              child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: MoneyText(_app.monthTotal, size: 42))),
          const SizedBox(width: 12),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            const Text('Last month', style: TextStyle(color: AppColors.muted)),
            Text(formatMoney(_app.lastMonthTotal),
                style: const TextStyle(color: AppColors.faint, fontSize: 12)),
          ]),
        ]),
        const SizedBox(height: 18),
        if (budget != null)
          BudgetBar(spent: _app.monthTotal, limit: budget)
        else
          Container(
            height: 44,
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: LinearGradient(colors: [
                for (final c in AppColors.pastel.colors)
                  c.withValues(alpha: 0.28),
              ]),
            ),
            child: const Text('Set a monthly budget in More to track it here',
                style: TextStyle(color: AppColors.muted, fontSize: 13)),
          ),
      ]),
    );
  }

  Widget _stat(IconData icon, Color color, String label, Widget big,
          Widget caption) =>
      Expanded(
        child: GlassCard(
          padding: const EdgeInsets.all(16),
          radius: 26,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              IconTile(icon: icon, color: color, size: 34),
              const SizedBox(width: 10),
              Expanded(
                  child: Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: AppColors.muted))),
            ]),
            const SizedBox(height: 14),
            FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: big),
            const SizedBox(height: 6),
            caption,
          ]),
        ),
      );

  Widget _stats() {
    final now = DateTime.now();
    final y = _app.yesterdayTotal;
    final change = y > 0 ? (_app.dayTotal - y) / y * 100 : null;
    final up = (change ?? 0) > 0;
    Widget small(String t, {Color color = AppColors.muted}) => Text(t,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: color, fontSize: 12));
    // The biggest category this month, if any.
    final top = _app.monthByCategory.entries.isEmpty
        ? null
        : _app.monthByCategory.entries
            .reduce((a, b) => a.value >= b.value ? a : b);
    final topCat = top == null ? null : _app.categoryById(top.key);
    return Column(children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _stat(
            SolarIconsBold.calendar,
            const Color(0xFF5CC9FB),
            'Today',
            MoneyText(_app.dayTotal, size: 24),
            change == null
                ? small(y == 0 ? 'Nothing spent yesterday' : '')
                : small(
                    '${up ? '↗' : '↘'} ${change.abs().round()}% vs yesterday',
                    color: up ? AppColors.amber : AppColors.green)),
        const SizedBox(width: 12),
        _stat(
            SolarIconsBold.chart,
            const Color(0xFFA98BFA),
            'Avg per day',
            MoneyText(_app.monthTotal / now.day, size: 24),
            small('over ${now.day} ${now.day == 1 ? 'day' : 'days'}')),
      ]),
      const SizedBox(height: 12),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _stat(
            SolarIconsBold.billList,
            const Color(0xFF32D6B9),
            'Entries',
            Text('${_app.monthCount}',
                style: const TextStyle(fontSize: 24, letterSpacing: -0.8)),
            small('this month')),
        const SizedBox(width: 12),
        _stat(
            topCat == null
                ? SolarIconsBold.widget
                : iconForCategoryKey(topCat.icon),
            topCat == null ? AppColors.muted : categoryColor(topCat),
            'Top category',
            Text(topCat?.name ?? '—',
                style: const TextStyle(fontSize: 20, letterSpacing: -0.5)),
            small(top == null ? 'No spending yet' : formatMoney(top.value))),
      ]),
    ]);
  }

  Widget _history() {
    final rows = <Widget>[];
    String? last;
    for (final e in _app.recent) {
      final label = dateLabel(e.date);
      if (label != last) {
        last = label;
        rows.add(Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 2),
          child: Text(label,
              style: const TextStyle(color: AppColors.muted, fontSize: 13)),
        ));
      }
      rows.add(ExpenseRow(e));
    }
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Expanded(
              child: Text('Transaction History',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500))),
          TextButton(
            onPressed: widget.onViewAll,
            child: const Row(mainAxisSize: MainAxisSize.min, children: [
              Text('View all', style: TextStyle(color: AppColors.muted)),
              Icon(SolarIconsOutline.altArrowRight,
                  size: 18, color: AppColors.muted),
            ]),
          ),
        ]),
        if (rows.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 28),
            child: Center(
              child: Text('No expenses yet. Tap + to add one.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.muted)),
            ),
          )
        else
          ...rows,
      ]),
    );
  }

  Widget _modelBanner() {
    Widget wrap(Widget child) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: GlassCard(padding: const EdgeInsets.all(14), child: child));
    switch (_app.status) {
      case ModelStatus.notStarted:
        return wrap(Row(children: [
          const Icon(SolarIconsBold.cloudDownload, color: AppColors.accent),
          const SizedBox(width: 12),
          const Expanded(
              child: Text(
                  'Download the offline model (23 MB, one time) so entries are sorted for you.')),
          TextButton(onPressed: _app.allowModel, child: const Text('Download')),
        ]));
      case ModelStatus.ready:
        return const SizedBox.shrink();
      case ModelStatus.failed:
        return wrap(Row(children: [
          const Icon(SolarIconsBold.cloudCross, color: AppColors.amber),
          const SizedBox(width: 12),
          Expanded(
              child: Text('Offline model not ready\n${_app.error}',
                  maxLines: 3, overflow: TextOverflow.ellipsis)),
          TextButton(onPressed: _app.startModel, child: const Text('Retry')),
        ]));
      case ModelStatus.downloading:
      case ModelStatus.loading:
        final dl = _app.status == ModelStatus.downloading;
        return wrap(
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(dl
              ? 'Downloading the offline model (about 23 MB, one time)…'
              : 'Getting the model ready…'),
          const SizedBox(height: 8),
          LinearProgressIndicator(
              value: _app.progress == 0 ? null : _app.progress,
              borderRadius: BorderRadius.circular(4)),
        ]));
    }
  }
}

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../dashboard/period.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/formatters.dart';
import '../widgets/glass.dart';
import '../widgets/motion.dart';
import 'package:solar_icons/solar_icons.dart';

/// Analytics: spending by category (donut) and over time (area line), with a period filter and a multi-select category filter.
/// Everything is summed in SQL; this screen only draws and filters.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _app = AppState.instance;
  Period _period = Period.thisMonth;
  final Set<int> _cats = {}; // empty = all categories
  int? _touchedSlice;
  int _sweep = 0;
  int _loadId = 0; // drops answers from filters that were changed meanwhile

  List<({int categoryId, double total, int count})> _byCategory = [];
  Map<String, double> _byBucket = {};
  bool _loaded = false;
  int _seenVersion = -1;

  @override
  void initState() {
    super.initState();
    _app.addListener(_onApp);
    currentTab.addListener(_onTab);
    _load();
  }

  @override
  void dispose() {
    currentTab.removeListener(_onTab);
    _app.removeListener(_onApp);
    super.dispose();
  }

  // Coming back to this tab replays the donut's sweep.
  void _onTab() {
    if (currentTab.value == 2 && mounted) setState(() => _sweep++);
  }

  // This tab stays alive next to Home, so reload when an entry is added/edited/deleted.
  void _onApp() {
    if (_app.dataVersion != _seenVersion) _load();
  }

  Future<void> _load() async {
    final id = ++_loadId;
    _seenVersion = _app.dataVersion;
    final now = DateTime.now();
    final (from, to) = _period.range(now);
    final ids = _cats.isEmpty ? null : {..._cats};
    final byCat = await _app.db.spendByCategory(from, to, categoryIds: ids);
    final byBucket = await _app.db
        .spendByBucket(from, to, monthly: _period.monthly, categoryIds: ids);
    if (!mounted || id != _loadId) return;
    setState(() {
      _byCategory = byCat;
      _byBucket = byBucket;
      _touchedSlice = null;
      _loaded = true;
      _sweep++; // new numbers: draw the donut in again
    });
  }

  double get _total => _byCategory.fold(0, (a, c) => a + c.total);
  int get _count => _byCategory.fold(0, (a, c) => a + c.count);

  static Color _shade(Color c, double dl) {
    final h = HSLColor.fromColor(c);
    return h.withLightness((h.lightness + dl).clamp(0.0, 1.0)).toColor();
  }

  // The biggest categories one by one, the rest folded into "Other" (like the list beside the donut).
  List<({String name, IconData icon, Color color, double total})> get _slices {
    final out = <({String name, IconData icon, Color color, double total})>[];
    var other = 0.0;
    for (var i = 0; i < _byCategory.length; i++) {
      final c = _app.categoryById(_byCategory[i].categoryId);
      if (i < 4 || _byCategory.length == 5) {
        out.add((
          name: c.name,
          icon: iconForCategoryKey(c.icon),
          color: categoryColor(c),
          total: _byCategory[i].total
        ));
      } else {
        other += _byCategory[i].total;
      }
    }
    if (other > 0) {
      out.add((
        name: 'Other',
        icon: SolarIconsBold.menuDotsCircle,
        color: const Color(0xFFA5B4CD),
        total: other
      ));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 120),
        children: [
          const TwoToneTitle('Spending', 'Analytics'),
          const SizedBox(height: 16),
          _periodFilter(),
          const SizedBox(height: 10),
          _categoryFilter(),
          const SizedBox(height: 16),
          if (!_loaded)
            const Padding(
                padding: EdgeInsets.all(48),
                child: Center(child: CircularProgressIndicator()))
          else if (_count == 0)
            const Padding(
              padding: EdgeInsets.all(48),
              child: Center(
                  child: Text('No expenses for these filters',
                      style: TextStyle(color: AppColors.muted))),
            )
          else ...[
            _overviewCard(),
            const SizedBox(height: 16),
            _trendCard(),
          ],
        ],
      ),
    );
  }

  // ---- filters ------------------------------------------------------------

  Widget _periodFilter() => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final p in Period.values)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: PillChip(
                label: p.label,
                selected: _period == p,
                onTap: () {
                  setState(() => _period = p);
                  _load();
                },
              ),
            ),
        ]),
      );

  Widget _categoryFilter() => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: PillChip(
              label: 'All',
              selected: _cats.isEmpty,
              onTap: () {
                setState(_cats.clear);
                _load();
              },
            ),
          ),
          for (final c in _app.categories)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: PillChip(
                icon: iconForCategoryKey(c.icon),
                label: c.name,
                selected: _cats.contains(c.id),
                onTap: () {
                  setState(() => _cats.contains(c.id)
                      ? _cats.remove(c.id)
                      : _cats.add(c.id));
                  _load();
                },
              ),
            ),
        ]),
      );

  // ---- spending overview: list on the left, donut bleeding off the right edge ------

  Widget _overviewCard() {
    final slices = _slices;
    final perDay = _total / _period.elapsedDays(DateTime.now());
    final t = _touchedSlice;
    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Expanded(
              child: Text('Spending Overview',
                  style: TextStyle(color: AppColors.muted, fontSize: 15))),
          Text(_period.label, style: const TextStyle(color: AppColors.muted)),
        ]),
        const SizedBox(height: 6),
        MoneyText(_total, size: 36),
        const SizedBox(height: 4),
        Text(
            '$_count ${_count == 1 ? 'entry' : 'entries'} · ${formatMoney(perDay)} per day',
            style: const TextStyle(color: AppColors.green, fontSize: 13)),
        const SizedBox(height: 18),
        // List on the left; the donut is one continuous ring that runs off the right edge,
        // clipped by the card, with about 75% of it visible. The hole (radius 40) is smaller than
        // the 52 px the centre sits inside the edge, so every slice keeps its inner part in view.
        SizedBox(
          height: 220,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              right: 150, // leaves room for the donut's left edge
              child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (var i = 0; i < slices.length; i++)
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () =>
                            setState(() => _touchedSlice = t == i ? null : i),
                        child: Row(children: [
                          IconTile(
                              icon: slices[i].icon,
                              color: slices[i].color,
                              size: 38),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                      '${slices[i].name} (${(slices[i].total / _total * 100).round()}%)',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          color: t == i
                                              ? AppColors.text
                                              : AppColors.muted,
                                          fontSize: 11)),
                                  FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: MoneyText(slices[i].total,
                                          size: 16,
                                          weight: t == i
                                              ? FontWeight.w600
                                              : FontWeight.w400)),
                                ]),
                          ),
                        ]),
                      ),
                  ]),
            ),
            // Soft drop shadow under the ring (a box shadow is far cheaper than a blur layer).
            Positioned(
              right: -64,
              top: 0,
              bottom: 0,
              width: 208,
              child: Center(
                child: Container(
                  width: 192,
                  height: 192,
                  decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [
                    BoxShadow(
                        color: Colors.black.withValues(alpha: 0.55),
                        blurRadius: 22,
                        offset: const Offset(0, 12)),
                  ]),
                ),
              ),
            ),
            Positioned(
              right: -64,
              top: 0,
              bottom: 0,
              width: 208,
              child: SweepReveal(
                  key: ValueKey(_sweep),
                  child: PieChart(
                    PieChartData(
                      sectionsSpace: 1.5,
                      centerSpaceRadius: 56,
                      pieTouchData:
                          PieTouchData(touchCallback: (event, response) {
                        final i = response?.touchedSection?.touchedSectionIndex;
                        if (event is FlTapUpEvent &&
                            i != null &&
                            i >= 0 &&
                            i < slices.length) {
                          setState(() =>
                              _touchedSlice = _touchedSlice == i ? null : i);
                        }
                      }),
                      sections: [
                        for (var i = 0; i < slices.length; i++)
                          PieChartSectionData(
                            value: slices[i].total,
                            // Lit from the top left: a lighter edge and a darker far edge make it look raised.
                            gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  _shade(slices[i].color, 0.1),
                                  _shade(slices[i].color, -0.12)
                                ]),
                            radius: i == t ? 46 : 40,
                            showTitle: false,
                          ),
                      ],
                    ),
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOutCubic,
                  )),
            ),
            // Total (or the touched slice) in the hole of the ring.
            Positioned(
              right: -64,
              top: 0,
              bottom: 0,
              width: 208,
              child: IgnorePointer(
                child: Center(
                  child: SizedBox(
                    width: 74,
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(t == null ? 'Total' : slices[t].name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: AppColors.muted, fontSize: 11)),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                            '${currentCurrency.symbol}${formatCompact(t == null ? _total : slices[t].total)}',
                            style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w500,
                                letterSpacing: -0.5)),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ]),
    );
  }

  // ---- trend: smooth area line, touch for a day's amount --------------------------

  Widget _trendCard() {
    final now = DateTime.now();
    final monthly = _period.monthly;
    final buckets = _period.buckets(now);
    final values = [
      for (final b in buckets) _byBucket[bucketKey(b, monthly: monthly)] ?? 0.0
    ];
    final maxV = values.fold<double>(0, (a, b) => b > a ? b : a);
    final step = (buckets.length / 5).ceil(); // keep the x labels readable
    final tipFormat = DateFormat(monthly ? 'MMM yyyy' : 'd MMM');
    final labelFormat = DateFormat(monthly ? 'MMM' : 'd MMM');
    final perDay = _total / _period.elapsedDays(now);
    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
              child: Text(monthly ? 'Spending by month' : 'Spending Trend',
                  style:
                      const TextStyle(color: AppColors.muted, fontSize: 15))),
          Text(_period.label, style: const TextStyle(color: AppColors.muted)),
        ]),
        const SizedBox(height: 6),
        MoneyText(perDay, size: 32),
        const SizedBox(height: 4),
        const Text('average per day',
            style: TextStyle(color: AppColors.muted, fontSize: 13)),
        const SizedBox(height: 18),
        SizedBox(
          height: 190,
          child: LineChart(LineChartData(
            minY: 0,
            maxY: maxV * 1.25,
            minX: 0,
            maxX: (values.length - 1).toDouble().clamp(1, double.infinity),
            gridData: const FlGridData(show: false),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(),
              rightTitles: const AxisTitles(),
              leftTitles: const AxisTitles(),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 26,
                  interval: 1,
                  getTitlesWidget: (v, meta) {
                    final i = v.toInt();
                    if (v != i.toDouble() ||
                        i % step != 0 ||
                        i >= buckets.length) {
                      return const SizedBox.shrink();
                    }
                    return Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(labelFormat.format(buckets[i]),
                          style: const TextStyle(
                              color: AppColors.faint, fontSize: 11)),
                    );
                  },
                ),
              ),
            ),
            lineTouchData: LineTouchData(
              touchTooltipData: LineTouchTooltipData(
                getTooltipColor: (_) => AppColors.sheet,
                getTooltipItems: (spots) => [
                  for (final s in spots)
                    LineTooltipItem(
                        '${tipFormat.format(buckets[s.x.toInt()])}\n${formatMoney(s.y)}',
                        const TextStyle(color: AppColors.text, fontSize: 12)),
                ],
              ),
            ),
            lineBarsData: [
              LineChartBarData(
                spots: [
                  for (var i = 0; i < values.length; i++)
                    FlSpot(i.toDouble(), values[i])
                ],
                isCurved: true,
                curveSmoothness: 0.28,
                preventCurveOverShooting: true,
                color: AppColors.accent,
                barWidth: 2.5,
                dotData: const FlDotData(show: false),
                belowBarData: BarAreaData(
                  show: true,
                  gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        AppColors.accent.withValues(alpha: 0.35),
                        AppColors.accent.withValues(alpha: 0)
                      ]),
                ),
              ),
            ],
          )),
        ),
      ]),
    );
  }
}

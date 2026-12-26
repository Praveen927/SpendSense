import 'dart:ui' show ImageFilter;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../dashboard/period.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/formatters.dart';
import '../widgets/glass.dart';

/// Spending charts with a period filter and a multi-select category filter.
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
  int _loadId = 0; // drops answers from filters that were changed meanwhile

  List<({int categoryId, double total, int count})> _byCategory = [];
  Map<String, double> _byBucket = {};
  bool _loaded = false;
  int _seenVersion = -1;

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
    });
  }

  double get _total => _byCategory.fold(0, (a, c) => a + c.total);
  int get _count => _byCategory.fold(0, (a, c) => a + c.count);

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
        children: [
          Text('Dashboard', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 16),
          _periodFilter(),
          const SizedBox(height: 8),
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
            _summary(),
            const SizedBox(height: 16),
            GlassCard(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _section('By category'),
                    _donut(),
                    const SizedBox(height: 8),
                    _legend(),
                  ]),
            ),
            const SizedBox(height: 16),
            GlassCard(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _section(_period.monthly
                        ? 'Spending by month'
                        : 'Spending by day'),
                    _bars(),
                  ]),
            ),
          ],
        ],
      ),
    );
  }

  Widget _section(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(t, style: Theme.of(context).textTheme.titleMedium),
      );

  // ---- filters ------------------------------------------------------------

  Widget _periodFilter() => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final p in Period.values)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(p.label),
                selected: _period == p,
                onSelected: (_) {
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
            child: FilterChip(
              label: const Text('All'),
              selected: _cats.isEmpty,
              onSelected: (_) {
                setState(_cats.clear);
                _load();
              },
            ),
          ),
          for (final c in _app.categories)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterChip(
                avatar: Icon(iconForCategoryKey(c.icon),
                    size: 16, color: categoryColor(c)),
                label: Text(c.name),
                selected: _cats.contains(c.id),
                onSelected: (on) {
                  setState(() => on ? _cats.add(c.id) : _cats.remove(c.id));
                  _load();
                },
              ),
            ),
        ]),
      );

  // ---- summary ------------------------------------------------------------

  Widget _summary() {
    final perDay = _total / _period.elapsedDays(DateTime.now());
    Widget tile(String label, String value, {bool last = false}) => Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: last ? 0 : 8),
            child: GlassCard(
              radius: 20,
              padding: const EdgeInsets.all(12),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label,
                        style: const TextStyle(
                            color: AppColors.muted, fontSize: 12)),
                    const SizedBox(height: 4),
                    FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(value,
                            style: Theme.of(context).textTheme.titleMedium)),
                  ]),
            ),
          ),
        );
    return Row(children: [
      tile('Total', formatInr(_total)),
      tile('Entries', '$_count'),
      tile('Per day', formatInr(perDay), last: true),
    ]);
  }

  // ---- donut: tap a slice (or its legend row) to see its amount ------------

  Widget _donut() {
    final t = _touchedSlice;
    final touched = t == null ? null : _byCategory[t];
    final cat = touched == null ? null : _app.categoryById(touched.categoryId);
    return SizedBox(
      height: 220,
      child: Stack(alignment: Alignment.center, children: [
        // Soft drop shadow under the ring.
        Transform.translate(
          offset: const Offset(0, 9),
          child: ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 7, sigmaY: 7),
            child: Opacity(
              opacity: 0.55,
              child: IgnorePointer(
                child: PieChart(PieChartData(
                  sectionsSpace: 2,
                  centerSpaceRadius: 62,
                  sections: [
                    for (var i = 0; i < _byCategory.length; i++)
                      _slice(i, i == t, shadow: true),
                  ],
                )),
              ),
            ),
          ),
        ),
        PieChart(PieChartData(
          sectionsSpace: 2,
          centerSpaceRadius: 62,
          pieTouchData: PieTouchData(touchCallback: (event, response) {
            final i = response?.touchedSection?.touchedSectionIndex;
            setState(() => _touchedSlice =
                event.isInterestedForInteractions && i != null && i >= 0
                    ? i
                    : null);
          }),
          sections: [
            for (var i = 0; i < _byCategory.length; i++) _slice(i, i == t),
          ],
        )),
        Column(mainAxisSize: MainAxisSize.min, children: [
          Text(cat?.name ?? 'Total',
              style: const TextStyle(color: AppColors.muted, fontSize: 12)),
          Text(formatInr(touched?.total ?? _total),
              style: Theme.of(context).textTheme.titleMedium),
          if (touched != null)
            Text('${(touched.total / _total * 100).round()}%',
                style: const TextStyle(color: AppColors.muted, fontSize: 12)),
        ]),
      ]),
    );
  }

  static Color _shade(Color c, double dl) {
    final h = HSLColor.fromColor(c);
    return h.withLightness((h.lightness + dl).clamp(0.0, 1.0)).toColor();
  }

  // Lit from the top left: light edge, darker far edge, so slices look raised.
  PieChartSectionData _slice(int i, bool on, {bool shadow = false}) {
    final c = categoryColor(_app.categoryById(_byCategory[i].categoryId));
    return PieChartSectionData(
      value: _byCategory[i].total,
      color: shadow ? Colors.black : null,
      gradient: shadow
          ? null
          : LinearGradient(
              colors: [_shade(c, 0.12), _shade(c, -0.14)],
            ),
      radius: on ? 52 : 42,
      showTitle: false,
    );
  }

  Widget _legend() => Column(children: [
        for (var i = 0; i < _byCategory.length; i++)
          Builder(builder: (_) {
            final s = _byCategory[i];
            final c = _app.categoryById(s.categoryId);
            return ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              selected: i == _touchedSlice,
              selectedColor: AppColors.text,
              leading: IconTile(
                  icon: iconForCategoryKey(c.icon),
                  color: categoryColor(c),
                  size: 38),
              title: Text(c.name),
              subtitle:
                  Text('${s.count} ${s.count == 1 ? 'entry' : 'entries'}'),
              trailing: Text(formatInr(s.total),
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              onTap: () =>
                  setState(() => _touchedSlice = _touchedSlice == i ? null : i),
            );
          }),
      ]);

  // ---- bars: touch a bar for its date and amount ---------------------------

  Widget _bars() {
    final now = DateTime.now();
    final monthly = _period.monthly;
    final buckets = _period.buckets(now);
    final values = [
      for (final b in buckets) _byBucket[bucketKey(b, monthly: monthly)] ?? 0.0
    ];
    final maxV = values.fold<double>(0, (a, b) => b > a ? b : a);
    final step = (buckets.length / 7).ceil(); // keep the x labels readable
    final tipFormat = DateFormat(monthly ? 'MMM yyyy' : 'd MMM');
    final labelFormat = DateFormat(monthly ? 'MMM' : 'd');
    final barWidth = monthly ? 18.0 : (buckets.length <= 10 ? 18.0 : 8.0);

    return SizedBox(
      height: 220,
      child: BarChart(BarChartData(
        maxY: maxV * 1.2,
        alignment: BarChartAlignment.spaceAround,
        borderData: FlBorderData(show: false),
        gridData: FlGridData(
            drawVerticalLine: false,
            getDrawingHorizontalLine: (_) =>
                FlLine(color: AppColors.glass(0.1), strokeWidth: 1)),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              getTitlesWidget: (v, meta) => v == meta.max
                  ? const SizedBox.shrink()
                  : Text(formatCompact(v),
                      style: const TextStyle(
                          color: AppColors.faint, fontSize: 10)),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 24,
              getTitlesWidget: (v, meta) {
                final i = v.toInt();
                if (i % step != 0 || i >= buckets.length) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(labelFormat.format(buckets[i]),
                      style: const TextStyle(
                          color: AppColors.faint, fontSize: 10)),
                );
              },
            ),
          ),
        ),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => AppColors.sheet,
            getTooltipItem: (group, groupIndex, rod, rodIndex) =>
                BarTooltipItem(
              '${tipFormat.format(buckets[groupIndex])}\n${formatInr(rod.toY)}',
              const TextStyle(color: AppColors.text, fontSize: 12),
            ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < values.length; i++)
            BarChartGroupData(x: i, barRods: [
              BarChartRodData(
                toY: values[i],
                width: barWidth,
                // Glass tube: clear at the base, bright at the top, light rim, faint track behind.
                gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      AppColors.blue.withValues(alpha: 0.55),
                      AppColors.cyan
                    ]),
                borderSide: BorderSide(
                    color: Colors.white.withValues(alpha: 0.4), width: 1),
                borderRadius: BorderRadius.circular(barWidth / 2),
                backDrawRodData: BackgroundBarChartRodData(
                    show: true, toY: maxV * 1.2, color: AppColors.glass(0.09)),
              ),
            ]),
        ],
      )),
    );
  }
}

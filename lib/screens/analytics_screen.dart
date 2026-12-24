import 'package:flutter/material.dart';

import '../state/app_controller.dart';
import '../theme.dart';
import '../utils/formatters.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';

/// Spending breakdown for the current month. All numbers come from SQLite.
class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  double? _lastMonthTotal;
  int _loadedMonth = -1;

  Future<void> _loadLastMonth() async {
    final now = DateTime.now();
    if (_loadedMonth == now.month) return;
    _loadedMonth = now.month;
    final from = DateTime(now.year, now.month - 1, 1);
    final to = DateTime(now.year, now.month, 1);
    final list = await AppController.instance.db.expenses(from: from, to: to);
    final total = list.fold<double>(0, (s, e) => s + e.amount);
    if (mounted) setState(() => _lastMonthTotal = total);
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppController.instance;
    _loadLastMonth();

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final total = controller.monthTotal;
        final byCat = controller.monthByCategory;
        final entries = byCat.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));
        final now = DateTime.now();

        // Average daily spend = total / days passed this month.
        final avgDaily = total / now.day;
        final last = _lastMonthTotal;
        final diff = (last != null && last > 0) ? total - last : null;

        final slices = [
          for (final e in entries)
            DonutSlice(
              e.value,
              colorFromHex(controller.categoryById[e.key]?.colorHex ?? '#94A3B8'),
            ),
        ];

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Analytics',
                    style: TextStyle(
                        color: AppColors.text,
                        fontSize: 17,
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 3),
                Text(monthLabel(now),
                    style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                const SizedBox(height: 16),
                AppCard(
                  child: Row(
                    children: [
                      DonutChart(
                        slices: slices,
                        center: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('Total',
                                style: TextStyle(
                                    color: AppColors.muted, fontSize: 10)),
                            Text(formatInr(total),
                                style: const TextStyle(
                                    color: AppColors.text,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _stat('Avg / day', formatInr(avgDaily)),
                            const SizedBox(height: 8),
                            _stat(
                              'vs last month',
                              diff == null
                                  ? '—'
                                  : '${diff >= 0 ? '+' : '-'}${formatInr(diff.abs())}',
                              valueColor: diff == null
                                  ? AppColors.text
                                  : diff <= 0
                                      ? AppColors.emerald
                                      : AppColors.amber,
                            ),
                            const SizedBox(height: 8),
                            _stat('Entries', '${controller.monthExpenses.length}'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Top categories',
                          style: TextStyle(
                              color: AppColors.text,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600)),
                      const SizedBox(height: 10),
                      if (entries.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Text('No data this month yet.',
                              style: TextStyle(
                                  color: AppColors.muted, fontSize: 12)),
                        )
                      else
                        for (final e in entries)
                          _categoryBar(
                            name: controller.categoryById[e.key]?.name ?? 'Misc',
                            iconKey:
                                controller.categoryById[e.key]?.icon ?? 'other',
                            colorHex:
                                controller.categoryById[e.key]?.colorHex ?? '#94A3B8',
                            value: e.value,
                            total: total,
                          ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _stat(String label, String value, {Color? valueColor}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(color: AppColors.muted, fontSize: 10.5)),
        Text(value,
            style: TextStyle(
                color: valueColor ?? AppColors.text,
                fontSize: 14,
                fontWeight: FontWeight.w600)),
      ],
    );
  }

  Widget _categoryBar({
    required String name,
    required String iconKey,
    required String colorHex,
    required double value,
    required double total,
  }) {
    final color = colorFromHex(colorHex);
    final share = total > 0 ? value / total : 0.0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(iconForCategoryKey(iconKey), size: 15, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(name,
                    style: const TextStyle(color: AppColors.text, fontSize: 12.5)),
              ),
              Text(
                '${formatInr(value)} • ${(share * 100).round()}%',
                style: const TextStyle(color: AppColors.muted, fontSize: 11.5),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: share.clamp(0.0, 1.0),
              minHeight: 5,
              backgroundColor: AppColors.border,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

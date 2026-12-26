import 'package:flutter/material.dart';

import '../theme.dart';
import '../utils/formatters.dart';

/// "₹3,200 of ₹5,000" with a progress bar: blue, orange from 80%, red when over.
class BudgetBar extends StatelessWidget {
  const BudgetBar({super.key, required this.spent, required this.limit});
  final double spent, limit;

  @override
  Widget build(BuildContext context) {
    final f = limit <= 0 ? 0.0 : spent / limit;
    final color =
        f > 1 ? AppColors.red : (f >= 0.8 ? AppColors.amber : AppColors.blue);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(
          f > 1
              ? '${formatInr(spent - limit)} over the ${formatInr(limit)} limit'
              : '${formatInr(spent)} of ${formatInr(limit)}',
          style: TextStyle(
              color: f > 1 ? AppColors.red : AppColors.muted, fontSize: 12)),
      const SizedBox(height: 6),
      LinearProgressIndicator(
        value: f.clamp(0.0, 1.0),
        color: color,
        backgroundColor: AppColors.glass(0.1),
        minHeight: 8,
        borderRadius: BorderRadius.circular(4),
      ),
    ]);
  }
}

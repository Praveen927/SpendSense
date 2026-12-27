import 'package:flutter/material.dart';

import '../theme.dart';
import '../utils/formatters.dart';

/// "₹3,200 of ₹5,000" with a soft pastel progress strip: amber from 80%, red when over.
class BudgetBar extends StatelessWidget {
  const BudgetBar({super.key, required this.spent, required this.limit});
  final double spent, limit;

  @override
  Widget build(BuildContext context) {
    final f = limit <= 0 ? 0.0 : spent / limit;
    final over = f > 1;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(
          over
              ? '${formatMoney(spent - limit)} over the ${formatMoney(limit)} limit'
              : '${formatMoney(spent)} of ${formatMoney(limit)}',
          style: TextStyle(
              color: over ? AppColors.red : AppColors.muted, fontSize: 12)),
      const SizedBox(height: 8),
      ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Container(
          height: 10,
          color: AppColors.glass(0.08),
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: f.clamp(0.02, 1.0),
            heightFactor:
                1, // loose constraints from the aligned Container would give the fill zero height
            child: DecoratedBox(
              decoration: BoxDecoration(
                  gradient: over
                      ? const LinearGradient(
                          colors: [AppColors.red, AppColors.red])
                      : f >= 0.8
                          ? const LinearGradient(
                              colors: [AppColors.amber, AppColors.amber])
                          : AppColors.pastel),
            ),
          ),
        ),
      ),
    ]);
  }
}

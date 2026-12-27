import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/models.dart';
import '../screens/edit_expense_sheet.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/formatters.dart';
import 'glass.dart';

/// "Today", "Yesterday" or "3 Mar 2026".
String dateLabel(DateTime d, [DateTime? now]) {
  final n = now ?? DateTime.now();
  final day = DateTime(d.year, d.month, d.day);
  final today = DateTime(n.year, n.month, n.day);
  if (day == today) return 'Today';
  if (day == DateTime(today.year, today.month, today.day - 1)) {
    return 'Yesterday';
  }
  return DateFormat('d MMM yyyy').format(d);
}

/// One expense: round category icon, title and time, amount and category. Tap to
/// edit, swipe to delete (with Undo).
class ExpenseRow extends StatelessWidget {
  const ExpenseRow(this.expense, {super.key});
  final Expense expense;

  @override
  Widget build(BuildContext context) {
    final app = AppState.instance;
    final e = expense;
    final c = app.categoryById(e.categoryId);
    final hasTime = e.date.hour != 0 || e.date.minute != 0;
    return Dismissible(
      key: ValueKey(e.id),
      background: Container(
          decoration: BoxDecoration(
              color: AppColors.red.withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(18))),
      onDismissed: (_) {
        unawaited(app.delete(e));
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(SnackBar(
            content: Text('Deleted ${formatMoney(e.amount)}'),
            action: SnackBarAction(
                label: 'Undo', onPressed: () => unawaited(app.restore(e))),
          ));
      },
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => showEditExpense(context, e),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(children: [
            IconTile(
                icon: iconForCategoryKey(c.icon),
                color: categoryColor(c),
                size: 46),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(e.description.isEmpty ? e.rawInput : e.description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w500)),
                    const SizedBox(height: 2),
                    Text(
                        hasTime
                            ? DateFormat('h:mm a').format(e.date)
                            : DateFormat('d MMM').format(e.date),
                        style: const TextStyle(
                            color: AppColors.muted, fontSize: 13)),
                  ]),
            ),
            const SizedBox(width: 8),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('-${formatMoney(e.amount)}',
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w500)),
              const SizedBox(height: 2),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 120),
                child: Text(c.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        const TextStyle(color: AppColors.muted, fontSize: 13)),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// An [ExpenseRow] on its own glass card (long lists).
class ExpenseTile extends StatelessWidget {
  const ExpenseTile(this.expense, {super.key});
  final Expense expense;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: GlassCard(
            radius: 22,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
            child: ExpenseRow(expense)),
      );
}

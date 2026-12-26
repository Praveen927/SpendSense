import 'dart:async';

import 'package:flutter/material.dart';

import '../models/models.dart';
import '../screens/edit_expense_sheet.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/formatters.dart';
import 'glass.dart';

/// One expense row: tap to edit, swipe to delete (with Undo).
class ExpenseTile extends StatelessWidget {
  const ExpenseTile(this.expense, {super.key});
  final Expense expense;

  @override
  Widget build(BuildContext context) {
    final app = AppState.instance;
    final e = expense;
    final c = app.categoryById(e.categoryId);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Dismissible(
        key: ValueKey(e.id),
        background: Container(
            decoration: BoxDecoration(color: AppColors.red, borderRadius: BorderRadius.circular(20))),
        onDismissed: (_) {
          unawaited(app.delete(e));
          ScaffoldMessenger.of(context)
            ..clearSnackBars()
            ..showSnackBar(SnackBar(
              content: Text('Deleted ${formatInr(e.amount)}'),
              action: SnackBarAction(label: 'Undo', onPressed: () => unawaited(app.restore(e))),
            ));
        },
        child: GlassCard(
          radius: 20,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          onTap: () => showEditExpense(context, e),
          child: Row(children: [
            IconTile(icon: iconForCategoryKey(c.icon), color: categoryColor(c)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(e.description.isEmpty ? e.rawInput : e.description,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text('${c.name} • ${e.date.day}/${e.date.month}/${e.date.year}',
                    style: const TextStyle(color: AppColors.muted, fontSize: 12)),
              ]),
            ),
            Text(formatInr(e.amount), style: const TextStyle(fontWeight: FontWeight.w700)),
          ]),
        ),
      ),
    );
  }
}

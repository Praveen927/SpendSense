import 'package:flutter/material.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/formatters.dart';
import '../widgets/date_field.dart';
import '../widgets/glass.dart';

/// Bottom sheet to change a saved expense's words, amount and category.
Future<void> showEditExpense(BuildContext context, Expense e) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _EditSheet(e),
    );

class _EditSheet extends StatefulWidget {
  const _EditSheet(this.expense);
  final Expense expense;
  @override
  State<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<_EditSheet> {
  final _app = AppState.instance;
  late final _desc = TextEditingController(
      text: widget.expense.description.isEmpty
          ? widget.expense.rawInput
          : widget.expense.description);
  late final _amount =
      TextEditingController(text: _plain(widget.expense.amount));
  late int _category = widget.expense.categoryId;
  late DateTime _date = widget.expense.date;
  bool _saving = false;

  static String _plain(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v';

  @override
  void dispose() {
    _desc.dispose();
    _amount.dispose();
    super.dispose();
  }

  double? get _value =>
      double.tryParse(_amount.text.trim().replaceAll(',', ''));
  bool get _valid => _desc.text.trim().isNotEmpty && (_value ?? 0) > 0;

  Future<void> _save() async {
    if (_saving || !_valid) return;
    _saving = true;
    await _app.update(widget.expense,
        amount: _value!,
        category: _app.categoryById(_category),
        description: _desc.text.trim(),
        date: _date);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(
            20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Edit expense',
                    style: Theme.of(context)
                        .textTheme
                        .headlineMedium
                        ?.copyWith(fontSize: 22)),
                const SizedBox(height: 16),
                TextField(
                  controller: _desc,
                  onChanged: (_) => setState(() {}),
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'What was it?'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _amount,
                  onChanged: (_) => setState(() {}),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                      labelText: 'Amount',
                      prefixText: '${currentCurrency.symbol} '),
                ),
                const SizedBox(height: 12),
                DateField(
                    date: _date, onChanged: (d) => setState(() => _date = d)),
                const SizedBox(height: 16),
                const Text('Category',
                    style: TextStyle(color: AppColors.muted)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final c in _app.categories)
                    ChoiceChip(
                      avatar: Icon(iconForCategoryKey(c.icon),
                          size: 16, color: categoryColor(c)),
                      label: Text(c.name),
                      selected: _category == c.id,
                      onSelected: (_) => setState(() => _category = c.id),
                    ),
                ]),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: Center(
                      child: PillButton(
                          label: 'Save changes',
                          onPressed: _valid ? _save : null)),
                ),
              ]),
        ),
      );
}

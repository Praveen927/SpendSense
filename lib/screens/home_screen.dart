import 'dart:async';

import 'package:flutter/material.dart';

import '../ai/ai_service.dart';
import '../models/models.dart';
import '../state/app_controller.dart';
import '../theme.dart';
import '../utils/formatters.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0; // 0 Quick Type, 1 Expenses, 2 Budgets

  final TextEditingController _input = TextEditingController();
  Timer? _debounce;
  ParsedDraft? _draft;
  bool _parsing = false;
  int? _overrideCategoryId;

  AppController get controller => AppController.instance;

  @override
  void dispose() {
    _debounce?.cancel();
    _input.dispose();
    super.dispose();
  }

  void _onInputChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => _parse(value));
  }

  Future<void> _parse(String text) async {
    if (!mounted) return;
    if (text.trim().isEmpty) {
      setState(() {
        _draft = null;
        _parsing = false;
        _overrideCategoryId = null;
      });
      return;
    }
    setState(() => _parsing = true);
    final draft = await controller.ai.parseExpense(text);
    if (!mounted || _input.text.trim() != text.trim()) return;
    setState(() {
      _draft = draft;
      _parsing = false;
      _overrideCategoryId = null;
    });
  }

  Category? get _draftCategory {
    final d = _draft;
    if (d == null) return null;
    if (_overrideCategoryId != null) {
      return controller.categoryById[_overrideCategoryId!];
    }
    return controller.categoryByName(d.categoryName);
  }

  Future<void> _confirmDraft() async {
    final draft = _draft;
    final cat = _draftCategory;
    if (draft == null || cat == null || !draft.hasAmount) return;

    final amount = draft.amount!.toDouble();
    final description = draft.description;
    final rawInput = _input.text.trim();

    final id = await controller.addExpense(
      amount: amount,
      categoryId: cat.id,
      description: description,
      rawInput: rawInput,
      date: draft.date,
    );
    if (!mounted) return;

    // If the user changed the category by hand, remember it for next time.
    if (_overrideCategoryId != null) {
      final word = _keywordFrom(description);
      if (word != null) {
        await controller.db.learnKeyword(word, cat.id);
      }
    }

    _input.clear();
    setState(() {
      _draft = null;
      _overrideCategoryId = null;
    });

    if (id != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Saved ${formatInr(amount)} • ${cat.name}'),
          action: SnackBarAction(
            label: 'Undo',
            textColor: AppColors.emerald,
            onPressed: () => controller.deleteExpense(id),
          ),
        ),
      );
    }
  }

  String? _keywordFrom(String description) {
    final words = description
        .toLowerCase()
        .split(RegExp(r'[^a-z]+'))
        .where((w) => w.length >= 3)
        .toList();
    if (words.isEmpty) return null;
    return words.first;
  }

  Future<void> _pickCategoryForDraft() async {
    final picked = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: AppColors.card,
      builder: (context) => _CategoryPickerSheet(
        title: 'Choose category',
        categories: controller.categories,
        selectedId: _draftCategory?.id,
      ),
    );
    if (picked != null) {
      setState(() => _overrideCategoryId = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final now = DateTime.now();
        final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(),
                const SizedBox(height: 14),
                _buildSegmented(),
                const SizedBox(height: 14),
                _buildSummaryCard(daysInMonth),
                const SizedBox(height: 14),
                if (_tab == 0) _buildQuickType(),
                if (_tab == 1) _buildExpensesTab(),
                if (_tab == 2) _buildBudgetsTab(),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader() {
    final installed = controller.modelInstalled;
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: AppColors.cardAlt,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.border),
          ),
          child: const Icon(Icons.person, size: 20, color: AppColors.muted),
        ),
        const SizedBox(width: 10),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'SpendSense',
                style: TextStyle(
                  color: AppColors.text,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
              ),
              SizedBox(height: 2),
              TagBadge('Private & Local AI'),
            ],
          ),
        ),
        PillChip(
          label: installed ? 'Offline AI' : 'Rules only',
          icon: installed ? Icons.visibility_off_outlined : Icons.offline_bolt_outlined,
        ),
      ],
    );
  }

  Widget _buildSegmented() {
    const labels = ['Quick Type', 'Expenses', 'Budgets'];
    const icons = [Icons.bolt, Icons.bar_chart, Icons.donut_large];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            PillChip(
              label: labels[i],
              icon: icons[i],
              selected: _tab == i,
              onTap: () => setState(() => _tab = i),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }

  Widget _buildSummaryCard(int daysInMonth) {
    final total = controller.monthTotal;
    final budget = controller.overallBudget;
    final usedPercent =
        (budget != null && budget > 0) ? (total / budget * 100).round() : null;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("This month's spending",
              style: TextStyle(color: AppColors.muted, fontSize: 12)),
          const SizedBox(height: 2),
          Text(
            formatInr(total),
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 28,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            budget != null
                ? 'of ${formatInr(budget)} budget • $usedPercent% used'
                : 'No monthly budget set yet',
            style: const TextStyle(color: AppColors.muted, fontSize: 12),
          ),
          const SizedBox(height: 6),
          PaceLineChart(
            cumulative: controller.dailyTotals,
            daysInMonth: daysInMonth,
            monthlyBudget: budget,
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Quick Type tab
  // ---------------------------------------------------------------------------

  Widget _buildQuickType() {
    final draft = _draft;
    final cat = _draftCategory;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _input,
                onChanged: _onInputChanged,
                onSubmitted: (_) => _confirmDraft(),
                textInputAction: TextInputAction.done,
                style: const TextStyle(color: AppColors.text, fontSize: 14),
                decoration: const InputDecoration(
                  hintText: 'Spent ₹250 on lunch with team today',
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              if (_parsing)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: SizedBox(
                    height: 16,
                    width: 16,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: AppColors.emerald),
                  ),
                ),
              if (draft != null && cat != null) ...[
                const SizedBox(height: 10),
                _buildPreviewCard(draft, cat),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final example in const [
                'Paid ₹1,200 for petrol',
                'Bought groceries for ₹850',
                'Coffee 120',
              ]) ...[
                PillChip(
                  label: example,
                  onTap: () {
                    _input.text = example;
                    _onInputChanged(example);
                  },
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (draft != null && draft.hasAmount)
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _confirmDraft,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.emerald,
                foregroundColor: AppColors.bg,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999)),
              ),
              child: const Text('Confirm Entry (Saved Offline)',
                  style: TextStyle(fontWeight: FontWeight.w600)),
            ),
          ),
        const SizedBox(height: 16),
        _buildRecentExpenses(),
      ],
    );
  }

  Widget _buildPreviewCard(ParsedDraft draft, Category cat) {
    final catColor = colorFromHex(cat.colorHex);
    final hasAmount = draft.hasAmount;
    return InkWell(
      onTap: _pickCategoryForDraft,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.emerald.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.emerald.withValues(alpha: 0.30)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(iconForCategoryKey(cat.icon), size: 16, color: catColor),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    hasAmount
                        ? '${cat.name} • ${draft.description} • ${formatInr(draft.amount!.toDouble())}'
                        : '${cat.name} • ${draft.description} • no amount found',
                    style: const TextStyle(
                      color: AppColors.text,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const Icon(Icons.edit_outlined, size: 14, color: AppColors.faint),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(
                  hasAmount ? Icons.check_circle : Icons.info_outline,
                  size: 13,
                  color: hasAmount ? AppColors.emerald : AppColors.amber,
                ),
                const SizedBox(width: 5),
                Text(
                  hasAmount
                      ? 'Extracted locally (${draft.source})'
                      : 'Add an amount, e.g. "lunch 250"',
                  style: TextStyle(
                    color: hasAmount ? AppColors.emerald : AppColors.amber,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentExpenses() {
    final list = controller.recentExpenses;
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Recent Expenses',
            style: TextStyle(
                color: AppColors.text, fontSize: 13.5, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          if (list.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Text('No expenses yet. Type one above to start.',
                  style: TextStyle(color: AppColors.muted, fontSize: 12)),
            )
          else
            for (final e in list) _expenseRow(e),
        ],
      ),
    );
  }

  Widget _expenseRow(Expense e) {
    final cat = controller.categoryById[e.categoryId];
    final color = colorFromHex(cat?.colorHex ?? '#94A3B8');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: AppColors.cardAlt,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: AppColors.border),
            ),
            child: Icon(iconForCategoryKey(cat?.icon ?? 'other'),
                size: 16, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '${formatInr(e.amount)} • ${e.description}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppColors.text, fontSize: 12.5),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              '${cat?.name ?? 'Misc'} • ${relativeDay(e.date)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              style: const TextStyle(color: AppColors.faint, fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Expenses tab
  // ---------------------------------------------------------------------------

  Widget _buildExpensesTab() {
    final list = controller.monthExpenses;
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${monthLabel(DateTime.now())} • ${list.length} entries',
            style: const TextStyle(
                color: AppColors.text, fontSize: 13.5, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          if (list.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Text('No expenses this month.',
                  style: TextStyle(color: AppColors.muted, fontSize: 12)),
            )
          else
            for (final e in list)
              Dismissible(
                key: ValueKey('tx-${e.id}'),
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 12),
                  color: AppColors.red.withValues(alpha: 0.2),
                  child: const Icon(Icons.delete_outline, color: AppColors.red),
                ),
                onDismissed: (_) async {
                  if (e.id == null) return;
                  await controller.deleteExpense(e.id!);
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                          'Deleted ${formatInr(e.amount)} • ${e.description}'),
                      action: SnackBarAction(
                        label: 'Undo',
                        textColor: AppColors.emerald,
                        onPressed: () => controller.restoreExpense(e),
                      ),
                    ),
                  );
                },
                child: InkWell(
                  onTap: () => _openExpenseSheet(e),
                  child: _expenseRow(e),
                ),
              ),
        ],
      ),
    );
  }

  Future<void> _openExpenseSheet(Expense e) async {
    final cat = controller.categoryById[e.categoryId];
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.card,
      isScrollControlled: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(formatInr(e.amount, decimals: true),
                style: const TextStyle(
                    color: AppColors.text,
                    fontSize: 28,
                    fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(e.description,
                style: const TextStyle(color: AppColors.muted, fontSize: 13)),
            const SizedBox(height: 2),
            Text('${cat?.name ?? 'Misc'} • ${relativeDay(e.date)}',
                style: const TextStyle(color: AppColors.faint, fontSize: 12)),
            const SizedBox(height: 16),
            const Text('Change category (SpendSense learns this):',
                style: TextStyle(color: AppColors.muted, fontSize: 12)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in controller.categories)
                  PillChip(
                    label: c.name,
                    selected: c.id == e.categoryId,
                    onTap: () async {
                      await controller.updateExpenseCategory(e, c.id);
                      if (context.mounted) Navigator.pop(context);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 14),
            TextButton.icon(
              onPressed: () async {
                if (e.id != null) await controller.deleteExpense(e.id!);
                if (context.mounted) Navigator.pop(context);
              },
              icon: const Icon(Icons.delete_outline, color: AppColors.red),
              label: const Text('Delete expense',
                  style: TextStyle(color: AppColors.red)),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Budgets tab
  // ---------------------------------------------------------------------------

  Widget _buildBudgetsTab() {
    final overall = controller.overallBudget;
    final total = controller.monthTotal;
    final overallRatio = (overall != null && overall > 0) ? total / overall : 0.0;

    return Column(
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text('Monthly budget',
                        style: TextStyle(
                            color: AppColors.text,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600)),
                  ),
                  TextButton(
                    onPressed: _editOverallBudget,
                    child: Text(overall != null ? 'Edit' : 'Set budget',
                        style: const TextStyle(color: AppColors.emerald)),
                  ),
                ],
              ),
              Text(
                overall != null
                    ? '${formatInr(total)} spent of ${formatInr(overall)}'
                    : 'Set a monthly limit to track your pace.',
                style: const TextStyle(color: AppColors.muted, fontSize: 12),
              ),
              if (overall != null) ...[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: overallRatio.clamp(0.0, 1.0),
                    minHeight: 8,
                    backgroundColor: AppColors.border,
                    color: overallRatio >= 1.0
                        ? AppColors.red
                        : overallRatio >= 0.9
                            ? AppColors.amber
                            : AppColors.emerald,
                  ),
                ),
                const SizedBox(height: 6),
                Text(_budgetStatus(overallRatio),
                    style: TextStyle(
                        color: overallRatio >= 1.0
                            ? AppColors.red
                            : overallRatio >= 0.75
                                ? AppColors.amber
                                : AppColors.emerald,
                        fontSize: 11.5)),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text('Category budgets',
                        style: TextStyle(
                            color: AppColors.text,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600)),
                  ),
                  TextButton.icon(
                    onPressed: _addCategoryBudget,
                    icon: const Icon(Icons.add, size: 16, color: AppColors.emerald),
                    label: const Text('Add',
                        style: TextStyle(color: AppColors.emerald)),
                  ),
                ],
              ),
              if (controller.categoryBudgets.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text('No category limits yet.',
                      style: TextStyle(color: AppColors.muted, fontSize: 12)),
                )
              else
                for (final entry in controller.categoryBudgets.entries)
                  _categoryBudgetRow(entry.key, entry.value),
            ],
          ),
        ),
      ],
    );
  }

  String _budgetStatus(double ratio) {
    if (ratio >= 1.0) return 'Budget exceeded';
    if (ratio >= 0.9) return 'Alert: 90% of budget used';
    if (ratio >= 0.75) return 'Warning: 75% of budget used';
    return '${(ratio * 100).round()}% of budget used';
  }

  Widget _categoryBudgetRow(int categoryId, double limit) {
    final cat = controller.categoryById[categoryId];
    if (cat == null) return const SizedBox.shrink();
    final spent = controller.monthByCategory[categoryId] ?? 0;
    final ratio = limit > 0 ? spent / limit : 0.0;
    final color = colorFromHex(cat.colorHex);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(iconForCategoryKey(cat.icon), size: 15, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(cat.name,
                    style: const TextStyle(color: AppColors.text, fontSize: 12.5)),
              ),
              Text('${formatInr(spent)} / ${formatInr(limit)}',
                  style: const TextStyle(color: AppColors.muted, fontSize: 11.5)),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () => controller.removeCategoryBudget(categoryId),
                icon: const Icon(Icons.close, size: 15, color: AppColors.faint),
              ),
            ],
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: ratio.clamp(0.0, 1.0),
              minHeight: 6,
              backgroundColor: AppColors.border,
              color: ratio >= 1.0 ? AppColors.red : color,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _editOverallBudget() async {
    final value = await _askAmount(
      title: 'Monthly budget',
      initial: controller.overallBudget,
    );
    if (value != null) await controller.setOverallBudget(value);
  }

  Future<void> _addCategoryBudget() async {
    final categoryId = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: AppColors.card,
      builder: (context) => _CategoryPickerSheet(
        title: 'Category for budget',
        categories: controller.categories,
        selectedId: null,
      ),
    );
    if (categoryId == null || !mounted) return;
    final value = await _askAmount(
      title: 'Monthly limit',
      initial: controller.categoryBudgets[categoryId],
    );
    if (value != null) await controller.setCategoryBudget(categoryId, value);
  }

  Future<double?> _askAmount({required String title, double? initial}) async {
    final textController = TextEditingController(
        text: initial != null ? initial.round().toString() : '');
    final result = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.card,
        title: Text(title, style: const TextStyle(color: AppColors.text)),
        content: TextField(
          controller: textController,
          autofocus: true,
          keyboardType: TextInputType.number,
          style: const TextStyle(color: AppColors.text),
          decoration: const InputDecoration(prefixText: '₹ '),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: AppColors.muted)),
          ),
          FilledButton(
            onPressed: () {
              final v = double.tryParse(textController.text.replaceAll(',', ''));
              if (v != null && v > 0) Navigator.pop(context, v);
            },
            style: FilledButton.styleFrom(
                backgroundColor: AppColors.emerald, foregroundColor: AppColors.bg),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    textController.dispose();
    return result;
  }
}

class _CategoryPickerSheet extends StatelessWidget {
  final String title;
  final List<Category> categories;
  final int? selectedId;

  const _CategoryPickerSheet({
    required this.title,
    required this.categories,
    required this.selectedId,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: const TextStyle(
                    color: AppColors.text,
                    fontSize: 15,
                    fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in categories)
                  PillChip(
                    label: c.name,
                    icon: iconForCategoryKey(c.icon),
                    color: colorFromHex(c.colorHex),
                    selected: c.id == selectedId,
                    onTap: () => Navigator.pop(context, c.id),
                  ),
              ],
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

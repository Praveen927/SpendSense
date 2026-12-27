import 'dart:async';

import 'package:flutter/material.dart';

import '../ai/text.dart' show splitPhrases;
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/currency.dart';
import '../utils/formatters.dart';
import '../widgets/budget_bar.dart';
import '../widgets/glass.dart';
import 'package:solar_icons/solar_icons.dart';

Future<void> _pickCurrency(BuildContext context) async {
  final c = await showModalBottomSheet<Currency>(
    context: context,
    builder: (_) => SafeArea(
      child: ListView(shrinkWrap: true, children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Text(
              'Changes the symbol only. Saved amounts are not converted.',
              style: TextStyle(color: AppColors.muted, fontSize: 13)),
        ),
        for (final c in currencies)
          ListTile(
            leading: Text(c.symbol, style: const TextStyle(fontSize: 18)),
            title: Text(c.name),
            subtitle: Text(c.code),
            trailing:
                c.code == currentCurrency.code ? const Icon(Icons.check) : null,
            onTap: () => Navigator.pop(context, c),
          ),
      ]),
    ),
  );
  if (c != null) await AppState.instance.setCurrency(c);
}

/// Fourth tab: a friendly list of what you can do (budgets, recurring, categories, export).
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Widget tile(IconData icon, Color color, String title, String sub,
            VoidCallback onTap) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: GlassCard(
            onTap: onTap,
            radius: 26,
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              IconTile(icon: icon, color: color, size: 50, round: false),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: const TextStyle(
                              fontWeight: FontWeight.w500, fontSize: 17)),
                      const SizedBox(height: 2),
                      Text(sub,
                          style: const TextStyle(
                              color: AppColors.muted, fontSize: 13)),
                    ]),
              ),
              const Icon(SolarIconsOutline.altArrowRight,
                  color: AppColors.faint),
            ]),
          ),
        );
    void open(Widget w) =>
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => w));

    // Rebuild when the currency (or anything else in AppState) changes.
    return ListenableBuilder(
      listenable: AppState.instance,
      builder: (context, child) => SafeArea(
        bottom: false,
        child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 120),
            children: [
              const Align(
                alignment: Alignment.centerLeft,
                child: IconTile(
                    icon: SolarIconsBold.magicStick,
                    color: AppColors.accent,
                    size: 56,
                    round: false),
              ),
              const SizedBox(height: 24),
              const TwoToneTitle("Let's manage", 'money smarter.'),
              const SizedBox(height: 36),
              const Text('Things you can do',
                  style: TextStyle(color: AppColors.muted)),
              const SizedBox(height: 12),
              tile(
                  SolarIconsBold.walletMoney,
                  const Color(0xFF5CC9FB),
                  'Budgets',
                  'Set monthly limits and watch them',
                  () => open(const BudgetsScreen())),
              tile(
                  SolarIconsBold.restart,
                  const Color(0xFFF7CC64),
                  'Recurring',
                  'Rent, EMI, subscriptions: logged every month',
                  () => open(const RecurringScreen())),
              tile(
                  SolarIconsBold.widget,
                  const Color(0xFFF473B7),
                  'Categories',
                  'See what each one covers, add your own words',
                  () => open(const CategoriesScreen())),
              tile(
                  SolarIconsBold.moneyBag,
                  const Color(0xFFA5B4CD),
                  'Currency',
                  '${currentCurrency.name} (${currentCurrency.symbol})',
                  () => _pickCurrency(context)),
              tile(SolarIconsBold.share, const Color(0xFF32D6B9), 'Export CSV',
                  'Share all expenses as a spreadsheet file', () async {
                try {
                  await AppState.instance.exportCsv();
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Could not export')));
                  }
                }
              }),
            ]),
      ),
    );
  }
}

// ---- budgets -----------------------------------------------------------------

class BudgetsScreen extends StatelessWidget {
  const BudgetsScreen({super.key});

  Future<void> _edit(
      BuildContext context, int id, String name, double? current) async {
    final c = TextEditingController(
        text: current == null ? '' : current.toStringAsFixed(0));
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('$name limit per month'),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
              prefixText: '${currentCurrency.symbol} ',
              hintText: 'Leave empty for no limit'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save')),
        ],
      ),
    );
    final v = double.tryParse(c.text.trim().replaceAll(',', ''));
    // Not disposed: the dialog is still animating out and would draw the field once more.
    if (ok == true) await AppState.instance.setBudget(id, v);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppState.instance;
    return Scaffold(
      body: Column(children: [
        const GlassTopBar(title: 'Budgets'),
        Expanded(
            child: ListenableBuilder(
          listenable: app,
          builder: (_, __) {
            Widget row(int id, String name, Widget icon, double spent) {
              final limit = app.budgets[id];
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: GlassCard(
                  radius: 20,
                  padding: const EdgeInsets.all(14),
                  onTap: () => _edit(context, id, name, limit),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          icon,
                          const SizedBox(width: 12),
                          Expanded(
                              child: Text(name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600))),
                          Text(limit == null ? 'Set limit' : 'Edit',
                              style: const TextStyle(
                                  color: AppColors.muted, fontSize: 12)),
                        ]),
                        if (limit != null) ...[
                          const SizedBox(height: 10),
                          BudgetBar(spent: spent, limit: limit)
                        ],
                      ]),
                ),
              );
            }

            return ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  row(
                      0,
                      'Overall',
                      const IconTile(
                          icon: SolarIconsBold.wallet2,
                          color: AppColors.accent,
                          size: 40),
                      app.monthTotal),
                  for (final c in app.categories)
                    row(
                        c.id,
                        c.name,
                        IconTile(
                            icon: iconForCategoryKey(c.icon),
                            color: categoryColor(c),
                            size: 40),
                        app.monthByCategory[c.id] ?? 0),
                ]);
          },
        )),
      ]),
    );
  }
}

// ---- recurring ---------------------------------------------------------------

class RecurringScreen extends StatelessWidget {
  const RecurringScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppState.instance;
    return Scaffold(
      body: Column(children: [
        const GlassTopBar(title: 'Recurring'),
        Expanded(
            child: ListenableBuilder(
          listenable: app,
          builder: (_, __) => ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                Center(
                  child: PillButton(
                    label: 'Add recurring',
                    icon: SolarIconsBold.plus,
                    onPressed: () => showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        builder: (_) => const _RecurringSheet()),
                  ),
                ),
                const SizedBox(height: 16),
                if (app.recurring.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(
                      child: Text(
                          'Nothing yet. Add rent, EMI or a subscription and it is logged every month.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.muted)),
                    ),
                  ),
                for (final r in app.recurring)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: GlassCard(
                      radius: 20,
                      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
                      child: Row(children: [
                        IconTile(
                            icon: iconForCategoryKey(
                                app.categoryById(r.categoryId).icon),
                            color:
                                categoryColor(app.categoryById(r.categoryId))),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(r.description,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600)),
                                Text(
                                    '${formatMoney(r.amount)} • day ${r.day} of every month',
                                    style: const TextStyle(
                                        color: AppColors.muted, fontSize: 12)),
                              ]),
                        ),
                        IconButton(
                          tooltip: 'Delete',
                          icon: const Icon(SolarIconsOutline.trashBin2,
                              color: AppColors.muted),
                          onPressed: () => unawaited(app.deleteRecurring(r)),
                        ),
                      ]),
                    ),
                  ),
              ]),
        )),
      ]),
    );
  }
}

class _RecurringSheet extends StatefulWidget {
  const _RecurringSheet();
  @override
  State<_RecurringSheet> createState() => _RecurringSheetState();
}

class _RecurringSheetState extends State<_RecurringSheet> {
  final _app = AppState.instance;
  final _desc = TextEditingController();
  final _amount = TextEditingController();
  int _day = DateTime.now().day;
  late int _category = _app.others.id;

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
    await _app.addRecurring(Recurring(
        amount: _value!,
        categoryId: _category,
        description: _desc.text.trim(),
        day: _day));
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
                Text('New recurring expense',
                    style: Theme.of(context)
                        .textTheme
                        .headlineMedium
                        ?.copyWith(fontSize: 22)),
                const SizedBox(height: 16),
                TextField(
                  controller: _desc,
                  onChanged: (_) => setState(() {}),
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                      labelText: 'What is it? (e.g. Rent)'),
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: TextField(
                      controller: _amount,
                      onChanged: (_) => setState(() {}),
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                          labelText: 'Amount',
                          prefixText: '${currentCurrency.symbol} '),
                    ),
                  ),
                  const SizedBox(width: 12),
                  DropdownButton<int>(
                    value: _day,
                    items: [
                      for (var d = 1; d <= 31; d++)
                        DropdownMenuItem(value: d, child: Text('Day $d'))
                    ],
                    onChanged: (d) => setState(() => _day = d ?? _day),
                  ),
                ]),
                const SizedBox(height: 16),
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
                Center(
                    child: PillButton(
                        label: 'Save', onPressed: _valid ? _save : null)),
              ]),
        ),
      );
}

// ---- categories --------------------------------------------------------------

class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  Future<void> _confirmDelete(BuildContext context, Category c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Delete ${c.name}?'),
        content: const Text(
            'Its expenses move to Others. Its budget and learned phrases are removed.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true) await AppState.instance.deleteCategory(c);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppState.instance;
    return Scaffold(
      body: Column(children: [
        const GlassTopBar(title: 'Categories'),
        Expanded(
            child: ListenableBuilder(
          listenable: app,
          builder: (_, __) => ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                Center(
                  child: PillButton(
                    label: 'Add category',
                    icon: SolarIconsBold.plus,
                    onPressed: () => showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        builder: (_) => const _CategorySheet()),
                  ),
                ),
                const SizedBox(height: 16),
                for (final c in app.categories)
                  _CategoryTile(
                      key: ValueKey(c.id),
                      category: c,
                      onDelete: () => _confirmDelete(context, c)),
              ]),
        )),
      ]),
    );
  }
}

/// A category with its example phrases. Expand it to see them, add your own
/// (app or shop names), or remove the ones you taught.
class _CategoryTile extends StatefulWidget {
  const _CategoryTile(
      {super.key, required this.category, required this.onDelete});
  final Category category;
  final VoidCallback onDelete;
  @override
  State<_CategoryTile> createState() => _CategoryTileState();
}

class _CategoryTileState extends State<_CategoryTile> {
  final _app = AppState.instance;
  final _add = TextEditingController();
  bool _open = false;
  ({List<String> builtIn, List<String> taught})? _phrases;

  Category get _c => widget.category;

  @override
  void dispose() {
    _add.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final p = await _app.phrasesOf(_c);
    if (mounted) setState(() => _phrases = p);
  }

  Future<void> _addPhrases() async {
    final list = splitPhrases(_add.text);
    if (list.isEmpty) return;
    _add.clear();
    await _app.addPhrases(_c, list);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final p = _phrases;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        radius: 20,
        padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              setState(() => _open = !_open);
              if (_open) unawaited(_load());
            },
            child: Row(children: [
              IconTile(
                  icon: iconForCategoryKey(_c.icon), color: categoryColor(_c)),
              const SizedBox(width: 12),
              Expanded(
                  child: Text(_c.name,
                      style: const TextStyle(fontWeight: FontWeight.w600))),
              if (_c.isCustom)
                IconButton(
                  tooltip: 'Delete',
                  icon: const Icon(SolarIconsOutline.trashBin2,
                      color: AppColors.muted),
                  onPressed: widget.onDelete,
                ),
              Icon(
                  _open
                      ? SolarIconsOutline.altArrowUp
                      : SolarIconsOutline.altArrowDown,
                  color: AppColors.muted),
              const SizedBox(width: 8),
            ]),
          ),
          if (_open) ...[
            const SizedBox(height: 12),
            if (p == null)
              const Center(
                  child: Padding(
                      padding: EdgeInsets.all(8),
                      child: CircularProgressIndicator()))
            else ...[
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final t in p.taught)
                    InputChip(
                      label: Text(t),
                      selected: true,
                      onDeleted: () async {
                        await _app.removePhrase(t);
                        await _load();
                      },
                    ),
                  for (final t in p.builtIn) Chip(label: Text(t)),
                  if (p.taught.isEmpty && p.builtIn.isEmpty)
                    const Text('No phrases yet',
                        style: TextStyle(color: AppColors.muted)),
                ]),
              ),
              const SizedBox(height: 4),
              const Text('Highlighted ones are yours; tap x to remove.',
                  style: TextStyle(color: AppColors.faint, fontSize: 11)),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: TextField(
                  controller: _add,
                  onSubmitted: (_) => _addPhrases(),
                  decoration: InputDecoration(
                    hintText:
                        'Add words, comma separated (e.g. zerodha, groww)',
                    suffixIcon: IconButton(
                        tooltip: 'Add',
                        icon: const Icon(SolarIconsOutline.addCircle),
                        onPressed: _addPhrases),
                  ),
                ),
              ),
            ],
          ],
        ]),
      ),
    );
  }
}

class _CategorySheet extends StatefulWidget {
  const _CategorySheet();
  @override
  State<_CategorySheet> createState() => _CategorySheetState();
}

class _CategorySheetState extends State<_CategorySheet> {
  final _name = TextEditingController();
  final _words = TextEditingController();
  String _icon = 'home';
  String? _error;

  static const _choices = [
    'home',
    'gift',
    'school',
    'pets',
    'fitness',
    'work',
    'travel2',
    'savings'
  ];

  @override
  void dispose() {
    _name.dispose();
    _words.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final err = await AppState.instance
        .addCategory(_name.text, _icon, phrases: splitPhrases(_words.text));
    if (!mounted) return;
    if (err == null) {
      Navigator.pop(context);
    } else {
      setState(() => _error = err);
    }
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
                Text('New category',
                    style: Theme.of(context)
                        .textTheme
                        .headlineMedium
                        ?.copyWith(fontSize: 22)),
                const SizedBox(height: 16),
                TextField(
                  controller: _name,
                  onChanged: (_) => setState(() => _error = null),
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                      labelText: 'Name (e.g. Investments)', errorText: _error),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _words,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(
                      labelText: 'Related words (optional)',
                      helperText:
                          'Comma separated: app or shop names, e.g. zerodha, groww, mutual fund'),
                ),
                const SizedBox(height: 16),
                Wrap(spacing: 10, runSpacing: 10, children: [
                  for (final k in _choices)
                    GestureDetector(
                      onTap: () => setState(() => _icon = k),
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                                color: k == _icon
                                    ? AppColors.accent
                                    : Colors.transparent,
                                width: 2)),
                        child: IconTile(
                            icon: iconForCategoryKey(k),
                            color: AppColors.accent,
                            size: 42),
                      ),
                    ),
                ]),
                const SizedBox(height: 20),
                Center(
                    child: PillButton(
                        label: 'Add',
                        onPressed: _name.text.trim().isEmpty ? null : _save)),
              ]),
        ),
      );
}

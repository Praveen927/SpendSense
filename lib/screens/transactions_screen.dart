import 'dart:async';

import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../theme.dart';
import '../utils/formatters.dart';
import '../widgets/expense_tile.dart';

/// Every expense, newest first, with a search box and a category filter.
class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key});
  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  final _app = AppState.instance;
  final _box = TextEditingController();

  @override
  void initState() {
    super.initState();
    _app.addListener(_onApp);
  }

  @override
  void dispose() {
    _app.removeListener(_onApp);
    _box.dispose();
    super.dispose();
  }

  void _onApp() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final list = _app.expenses;
    final filtered = _app.search.isNotEmpty || _app.filterCategory != null;
    return SafeArea(
      bottom: false,
      child: CustomScrollView(slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              Text('Transactions', style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 16),
              TextField(
                controller: _box,
                onChanged: (v) => unawaited(_app.setFilter(query: v)),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Search expenses',
                  prefixIcon: const Icon(Icons.search, color: AppColors.muted),
                  suffixIcon: _box.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close, color: AppColors.muted),
                          onPressed: () {
                            _box.clear();
                            unawaited(_app.setFilter(query: ''));
                          }),
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                ),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: const Text('All'),
                      selected: _app.filterCategory == null,
                      onSelected: (_) => unawaited(_app.setFilter(clearCategory: true)),
                    ),
                  ),
                  for (final c in _app.categories)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        avatar: Icon(iconForCategoryKey(c.icon), size: 16, color: categoryColor(c)),
                        label: Text(c.name),
                        selected: _app.filterCategory == c.id,
                        onSelected: (_) => unawaited(_app.setFilter(categoryId: c.id)),
                      ),
                    ),
                ]),
              ),
              const SizedBox(height: 12),
            ]),
          ),
        ),
        if (list.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(32, 32, 32, 120),
              child: Center(
                child: Text(filtered ? 'No matches' : 'No expenses yet',
                    style: const TextStyle(color: AppColors.muted)),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
            // Rows are built lazily: only the ones on screen.
            sliver: SliverList.builder(
              itemCount: list.length,
              itemBuilder: (_, i) => ExpenseTile(list[i]),
            ),
          ),
      ]),
    );
  }
}

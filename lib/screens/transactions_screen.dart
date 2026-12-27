import 'dart:async';

import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../theme.dart';
import '../utils/formatters.dart';
import '../widgets/expense_tile.dart';
import '../widgets/glass.dart';
import 'calendar_view.dart';
import 'package:solar_icons/solar_icons.dart';

/// Every expense, newest first, with a search box and a category filter.
class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key});
  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  final _app = AppState.instance;
  final _box = TextEditingController();
  bool _calendar = false; // List | Calendar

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
    final items = <Widget>[];
    String? last;
    for (final e in list) {
      final label = dateLabel(e.date);
      if (label != last) {
        last = label;
        items.add(Padding(
          padding: const EdgeInsets.fromLTRB(4, 14, 0, 8),
          child: Text(label, style: const TextStyle(color: AppColors.muted)),
        ));
      }
      items.add(ExpenseTile(e));
    }
    final filtered = _app.search.isNotEmpty || _app.filterCategory != null;
    return SafeArea(
      bottom: false,
      child: CustomScrollView(slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              const TwoToneTitle('All', 'Transactions'),
              const SizedBox(height: 16),
              Row(children: [
                PillChip(
                    icon: SolarIconsOutline.list,
                    label: 'List',
                    selected: !_calendar,
                    onTap: () => setState(() => _calendar = false)),
                const SizedBox(width: 8),
                PillChip(
                    icon: SolarIconsOutline.calendar,
                    label: 'Calendar',
                    selected: _calendar,
                    onTap: () => setState(() => _calendar = true)),
              ]),
              const SizedBox(height: 12),
              if (!_calendar) ..._filters(),
            ]),
          ),
        ),
        if (_calendar)
          const SliverPadding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 120),
            sliver: SliverToBoxAdapter(child: CalendarView()),
          )
        else if (list.isEmpty)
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
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
            // Date headers and rows are built lazily: only the ones on screen.
            sliver: SliverList.builder(
              itemCount: items.length,
              itemBuilder: (_, i) => items[i],
            ),
          ),
      ]),
    );
  }

  /// Search box and category chips (list mode only).
  List<Widget> _filters() => [
              TextField(
                controller: _box,
                onChanged: (v) => unawaited(_app.setFilter(query: v)),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Search expenses',
                  prefixIcon: const Icon(SolarIconsOutline.magnifier, color: AppColors.muted),
                  suffixIcon: _box.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(SolarIconsOutline.closeCircle, color: AppColors.muted),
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
                    child: PillChip(
                      label: 'All',
                      selected: _app.filterCategory == null,
                      onTap: () =>
                          unawaited(_app.setFilter(clearCategory: true)),
                    ),
                  ),
                  for (final c in _app.categories)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: PillChip(
                        icon: iconForCategoryKey(c.icon),
                        label: c.name,
                        selected: _app.filterCategory == c.id,
                        onTap: () =>
                            unawaited(_app.setFilter(categoryId: c.id)),
                      ),
                    ),
                ]),
              ),
              const SizedBox(height: 12),
            ];
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:home_widget/home_widget.dart';

import '../models/models.dart';
import 'dashboard_screen.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/formatters.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final _input = TextEditingController();
  final _focus = FocusNode();
  StreamSubscription<Uri?>? _widgetTaps;
  final _app = AppState.instance;
  Timer? _debounce;
  Draft? _draft;
  String? _picked; // category the user chose over the suggestion
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _app.addListener(_onApp);
    WidgetsBinding.instance.addObserver(this);
    // Opened from the home-screen widget: go straight to typing a new entry.
    HomeWidget.initiallyLaunchedFromHomeWidget().then((uri) {
      if (uri != null && mounted) _focus.requestFocus();
    });
    _widgetTaps = HomeWidget.widgetClicked.listen((_) => _focus.requestFocus());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _app.removeListener(_onApp);
    _debounce?.cancel();
    _widgetTaps?.cancel();
    _focus.dispose();
    _input.dispose();
    super.dispose();
  }

  // Back from the background (maybe after midnight): refresh the day/month
  // totals and the widget.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _app.refresh();
  }

  void _onApp() {
    if (!mounted) return;
    setState(() {});
    // The model just became ready: re-read what is already typed.
    if (_app.status == ModelStatus.ready && _input.text.trim().isNotEmpty) {
      _parse(_input.text);
    }
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () => _parse(v));
  }

  Future<void> _parse(String text) async {
    final d = await _app.preview(text);
    if (!mounted || _input.text != text) return; // typed on meanwhile
    setState(() {
      _draft = d;
      _picked = null;
    });
  }

  Future<Category?> _pickCategory() => showModalBottomSheet<Category>(
        context: context,
        builder: (_) => SafeArea(
          child: ListView(shrinkWrap: true, children: [
            for (final c in _app.categories)
              ListTile(
                leading: Icon(iconForCategoryKey(c.icon), color: colorFromHex(c.colorHex)),
                title: Text(c.name),
                onTap: () => Navigator.pop(context, c),
              ),
          ]),
        ),
      );

  Future<void> _save() async {
    final d = _draft;
    if (_saving || d == null || d.amount == null || d.amount! <= 0) return;
    _saving = true;
    final text = _input.text.trim();
    try {
      await _app.add(d, text, categoryName: _picked);
    } finally {
      _saving = false;
    }
    if (!mounted) return;
    _input.clear();
    setState(() {
      _draft = null;
      _picked = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = _draft;
    final canSave = d != null && (d.amount ?? 0) > 0;
    return Scaffold(
      appBar: AppBar(title: const Text('SpendSense'), actions: [
        IconButton(
          tooltip: 'Dashboard',
          icon: const Icon(Icons.bar_chart_rounded),
          onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const DashboardScreen())),
        ),
      ]),
      body: Column(children: [
        _modelBanner(),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Row(children: [
            const Text('Today  ', style: TextStyle(color: AppColors.muted)),
            Text(formatInr(_app.dayTotal),
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(width: 20),
            const Text('This month  ', style: TextStyle(color: AppColors.muted)),
            Text(formatInr(_app.monthTotal),
                style: Theme.of(context).textTheme.titleMedium),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: _input,
                focusNode: _focus,
                onChanged: _onChanged,
                onSubmitted: (_) => _save(),
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(hintText: 'e.g. dentist 4000'),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(onPressed: canSave ? _save : null, child: const Text('Add')),
          ]),
        ),
        if (d != null) _previewCard(d),
        const Divider(height: 24),
        Expanded(child: _list()),
      ]),
    );
  }

  Widget _modelBanner() {
    switch (_app.status) {
      case ModelStatus.ready:
        return const SizedBox.shrink();
      case ModelStatus.failed:
        return ListTile(
          leading: const Icon(Icons.cloud_off, color: AppColors.amber),
          title: const Text('Offline model not ready'),
          subtitle: Text('${_app.error}', maxLines: 2, overflow: TextOverflow.ellipsis),
          trailing: TextButton(onPressed: _app.startModel, child: const Text('Retry')),
        );
      case ModelStatus.downloading:
      case ModelStatus.loading:
        final dl = _app.status == ModelStatus.downloading;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(dl
                ? 'Downloading the offline model (about 23 MB, one time)…'
                : 'Getting the model ready…'),
            const SizedBox(height: 6),
            LinearProgressIndicator(value: _app.progress == 0 ? null : _app.progress),
          ]),
        );
    }
  }

  Widget _previewCard(Draft d) {
    final catName = _picked ?? d.category;
    final cat = _app.categoryByName(catName);
    final readAs = d.preview.toLowerCase() != _input.text.trim().toLowerCase();
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text(d.amount == null ? 'Add an amount' : formatInr(d.amount!),
                  style: Theme.of(context).textTheme.titleMedium),
            ),
            ActionChip(
              avatar: Icon(iconForCategoryKey(cat.icon), size: 16, color: colorFromHex(cat.colorHex)),
              label: Text(cat.name),
              onPressed: () async {
                final c = await _pickCategory();
                if (c != null) setState(() => _picked = c.name);
              },
            ),
          ]),
          const SizedBox(height: 6),
          if (readAs)
            Text('Read as "${d.preview}"',
                style: const TextStyle(color: AppColors.muted, fontSize: 12)),
          Text(_picked != null ? 'Your choice. I will remember it.' : d.reason,
              style: const TextStyle(color: AppColors.faint, fontSize: 12)),
        ]),
      ),
    );
  }

  Widget _list() {
    if (_app.expenses.isEmpty) {
      return const Center(
          child: Text('No expenses yet', style: TextStyle(color: AppColors.muted)));
    }
    return ListView.builder(
      itemCount: _app.expenses.length,
      itemBuilder: (_, i) {
        final e = _app.expenses[i];
        final c = _app.categoryById(e.categoryId);
        return Dismissible(
          key: ValueKey(e.id),
          background: Container(color: AppColors.red),
          onDismissed: (_) {
            _app.delete(e);
            ScaffoldMessenger.of(context)
              ..clearSnackBars()
              ..showSnackBar(SnackBar(
                content: Text('Deleted ${formatInr(e.amount)}'),
                action: SnackBarAction(label: 'Undo', onPressed: () => unawaited(_app.restore(e))),
              ));
          },
          child: ListTile(
            leading: Icon(iconForCategoryKey(c.icon), color: colorFromHex(c.colorHex)),
            title: Text(e.description.isEmpty ? e.rawInput : e.description),
            subtitle: Text('${c.name} • ${e.date.day}/${e.date.month}/${e.date.year}'),
            trailing: Text(formatInr(e.amount)),
            onTap: () async {
              final picked = await _pickCategory();
              if (picked != null && picked.id != c.id) await _app.changeCategory(e, picked);
            },
          ),
        );
      },
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:home_widget/home_widget.dart';

import '../models/models.dart';
import '../widgets/glass.dart';
import 'edit_expense_sheet.dart';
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
      if (uri != null && mounted) _focusSoon();
    });
    _widgetTaps = HomeWidget.widgetClicked.listen((_) => _focusSoon());
  }

  // After the frame, so the shell has already switched to this tab.
  void _focusSoon() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focus.requestFocus();
      });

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
                leading:
                    Icon(iconForCategoryKey(c.icon), color: categoryColor(c)),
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
    _focus.unfocus(); // close the keyboard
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
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
        children: [
          Text('SpendSense', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 16),
          _modelBanner(),
          _totals(),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _input,
                focusNode: _focus,
                onChanged: _onChanged,
                onSubmitted: (_) => _save(),
                textInputAction: TextInputAction.done,
                decoration:
                    const InputDecoration(hintText: 'e.g. dentist 4000'),
              ),
            ),
            const SizedBox(width: 10),
            GradientButton(label: 'Add', onPressed: canSave ? _save : null),
          ]),
          if (d != null) _previewCard(d),
          const SizedBox(height: 24),
          Text('Recent', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          ..._list(),
        ],
      ),
    );
  }

  Widget _totals() {
    Widget col(String label, double v, {bool gradient = false}) {
      final style =
          Theme.of(context).textTheme.headlineMedium!.copyWith(fontSize: 26);
      final text = Text(formatInr(v), style: style);
      return Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(color: AppColors.muted)),
          const SizedBox(height: 4),
          gradient
              ? ShaderMask(
                  shaderCallback: (r) => AppColors.accent.createShader(r),
                  blendMode: BlendMode.srcIn,
                  child: text)
              : text,
        ]),
      );
    }

    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Row(children: [
        col('Today', _app.dayTotal),
        col('This month', _app.monthTotal, gradient: true),
      ]),
    );
  }

  Widget _modelBanner() {
    Widget wrap(Widget child) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: GlassCard(padding: const EdgeInsets.all(14), child: child));
    switch (_app.status) {
      case ModelStatus.ready:
        return const SizedBox.shrink();
      case ModelStatus.failed:
        return wrap(Row(children: [
          const Icon(Icons.cloud_off, color: AppColors.amber),
          const SizedBox(width: 12),
          Expanded(
              child: Text('Offline model not ready\n${_app.error}',
                  maxLines: 3, overflow: TextOverflow.ellipsis)),
          TextButton(onPressed: _app.startModel, child: const Text('Retry')),
        ]));
      case ModelStatus.downloading:
      case ModelStatus.loading:
        final dl = _app.status == ModelStatus.downloading;
        return wrap(
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(dl
              ? 'Downloading the offline model (about 23 MB, one time)…'
              : 'Getting the model ready…'),
          const SizedBox(height: 8),
          LinearProgressIndicator(
              value: _app.progress == 0 ? null : _app.progress,
              borderRadius: BorderRadius.circular(4)),
        ]));
    }
  }

  Widget _previewCard(Draft d) {
    final cat = _app.categoryByName(_picked ?? d.category);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: GlassCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text(
                  d.amount == null ? 'Add an amount' : formatInr(d.amount!),
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontSize: 20)),
            ),
            ActionChip(
              avatar: Icon(iconForCategoryKey(cat.icon),
                  size: 16, color: categoryColor(cat)),
              label: Text(cat.name),
              onPressed: () async {
                final c = await _pickCategory();
                if (c != null) setState(() => _picked = c.name);
              },
            ),
          ]),
          const SizedBox(height: 6),
          Text(_picked != null ? 'Your choice. I will remember it.' : d.reason,
              style: const TextStyle(color: AppColors.muted, fontSize: 12)),
        ]),
      ),
    );
  }

  List<Widget> _list() {
    if (_app.expenses.isEmpty) {
      return const [
        Padding(
            padding: EdgeInsets.all(32),
            child: Center(
                child: Text('No expenses yet',
                    style: TextStyle(color: AppColors.muted))))
      ];
    }
    return [
      for (final e in _app.expenses)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Dismissible(
            key: ValueKey(e.id),
            background: Container(
                decoration: BoxDecoration(
                    color: AppColors.red,
                    borderRadius: BorderRadius.circular(20))),
            onDismissed: (_) {
              unawaited(_app.delete(e));
              ScaffoldMessenger.of(context)
                ..clearSnackBars()
                ..showSnackBar(SnackBar(
                  content: Text('Deleted ${formatInr(e.amount)}'),
                  action: SnackBarAction(
                      label: 'Undo',
                      onPressed: () => unawaited(_app.restore(e))),
                ));
            },
            child: _row(e),
          ),
        ),
    ];
  }

  Widget _row(Expense e) {
    final c = _app.categoryById(e.categoryId);
    return GlassCard(
      blur: false, // long list: a plain translucent fill is much cheaper
      radius: 20,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: () => showEditExpense(context, e),
      child: Row(children: [
        IconTile(icon: iconForCategoryKey(c.icon), color: categoryColor(c)),
        const SizedBox(width: 12),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(e.description.isEmpty ? e.rawInput : e.description,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text('${c.name} • ${e.date.day}/${e.date.month}/${e.date.year}',
                style: const TextStyle(color: AppColors.muted, fontSize: 12)),
          ]),
        ),
        Text(formatInr(e.amount),
            style: const TextStyle(fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:home_widget/home_widget.dart';

import '../models/models.dart';
import '../widgets/expense_tile.dart';
import '../widgets/glass.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/formatters.dart';
import '../widgets/budget_bar.dart';
import 'package:solar_icons/solar_icons.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.onViewAll});
  final VoidCallback onViewAll; // opens the Transactions tab
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final _input = TextEditingController();
  final _focus = FocusNode();
  StreamSubscription<Uri?>? _widgetTaps;
  final _app = AppState.instance;
  Timer? _debounce;
  List<Draft> _drafts = [];
  Answer? _answer; // set when the text is a question, not an entry
  String _draftText = ''; // the text _drafts were read from
  Map<int, String> _picks = {}; // entry index -> category the user chose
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
    final a = await _app.ask(text);
    final ds = a == null ? await _app.previewAll(text) : <Draft>[];
    if (!mounted || _input.text != text) return; // typed on meanwhile
    setState(() {
      _answer = a;
      _drafts = ds;
      _draftText = text;
      _picks = {};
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

  bool get _ready =>
      _drafts.isNotEmpty && _drafts.every((d) => (d.amount ?? 0) > 0);

  Future<void> _save() async {
    if (_saving) return;
    _saving = true;
    final alerts = <String>[];
    try {
      // Sent before the 300 ms pause ended: read the final text, not an older draft.
      if (_draftText != _input.text) {
        _debounce?.cancel();
        await _parse(_input.text);
      }
      if (!mounted || !_ready) return;
      for (var i = 0; i < _drafts.length; i++) {
        final d = _drafts[i];
        alerts.addAll(await _app.add(d, d.source, categoryName: _picks[i]));
      }
    } finally {
      _saving = false;
    }
    if (!mounted) return;
    _focus.unfocus(); // close the keyboard
    _input.clear();
    setState(() {
      _drafts = [];
      _answer = null;
      _picks = {};
    });
    if (alerts.isNotEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(alerts.join('\n'))));
    }
  }

  static String _greeting() {
    final h = DateTime.now().hour;
    return h < 12
        ? 'Good morning!'
        : (h < 17 ? 'Good afternoon!' : 'Good evening!');
  }

  @override
  Widget build(BuildContext context) {
    final canSave = _ready;
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 120),
        children: [
          Row(children: [
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_greeting(),
                        style: const TextStyle(
                            color: AppColors.muted, fontSize: 14)),
                    Text(_app.userName.isEmpty ? 'Money Manager' : _app.userName,
                        style: const TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w500)),
                  ]),
            ),
            RoundButton(
                icon: SolarIconsOutline.magnifier,
                tooltip: 'Search expenses',
                onTap: widget.onViewAll),
          ]),
          const SizedBox(height: 24),
          _modelBanner(),
          const TwoToneTitle('Total Spent', 'This month'),
          const SizedBox(height: 16),
          _hero(),
          const SizedBox(height: 16),
          _entryPill(canSave),
          if (_answer != null) _answerCard(_answer!),
          for (var i = 0; i < _drafts.length; i++) _previewCard(_drafts[i], i),
          const SizedBox(height: 28),
          Row(children: [
            const Expanded(
                child: Text('Overview',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.w500))),
            Text('This month', style: TextStyle(color: AppColors.glass(0.6))),
          ]),
          const SizedBox(height: 12),
          _stats(),
          const SizedBox(height: 20),
          _history(),
        ],
      ),
    );
  }

  Widget _hero() {
    final budget = _app.budgets[0];
    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
              child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: MoneyText(_app.monthTotal, size: 42))),
          const SizedBox(width: 12),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            const Text('Last month', style: TextStyle(color: AppColors.muted)),
            Text(formatMoney(_app.lastMonthTotal),
                style: const TextStyle(color: AppColors.faint, fontSize: 12)),
          ]),
        ]),
        const SizedBox(height: 18),
        if (budget != null)
          BudgetBar(spent: _app.monthTotal, limit: budget)
        else
          Container(
            height: 44,
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: LinearGradient(colors: [
                for (final c in AppColors.pastel.colors)
                  c.withValues(alpha: 0.28),
              ]),
            ),
            child: const Text('Set a monthly budget in More to track it here',
                style: TextStyle(color: AppColors.muted, fontSize: 13)),
          ),
      ]),
    );
  }

  Widget _entryPill(bool canSave) => Container(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
        decoration: BoxDecoration(
          color: const Color(0xFF080912),
          borderRadius: BorderRadius.circular(34),
          border: Border.all(color: AppColors.glass(0.12)),
        ),
        child: Row(children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
                shape: BoxShape.circle, color: AppColors.glass(0.10)),
            child: const Icon(SolarIconsBold.plus, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: _input,
              focusNode: _focus,
              onChanged: _onChanged,
              onSubmitted: (_) => _save(),
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                hintText: 'Type "dentist 4000" or ask "how much on food?"',
                filled: false,
                isCollapsed: true,
                contentPadding: EdgeInsets.zero,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
            ),
          ),
          GestureDetector(
            onTap: canSave ? _save : null,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: canSave ? AppColors.ink : AppColors.glass(0.10)),
              child: Icon(SolarIconsOutline.arrowUp,
                  size: 22, color: canSave ? AppColors.onInk : AppColors.faint),
            ),
          ),
        ]),
      );

  Widget _stat(IconData icon, Color color, String label, Widget big,
          Widget caption) =>
      Expanded(
        child: GlassCard(
          padding: const EdgeInsets.all(16),
          radius: 26,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              IconTile(icon: icon, color: color, size: 34),
              const SizedBox(width: 10),
              Expanded(
                  child: Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: AppColors.muted))),
            ]),
            const SizedBox(height: 14),
            FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: big),
            const SizedBox(height: 6),
            caption,
          ]),
        ),
      );

  Widget _stats() {
    final now = DateTime.now();
    final y = _app.yesterdayTotal;
    final change = y > 0 ? (_app.dayTotal - y) / y * 100 : null;
    final up = (change ?? 0) > 0;
    Widget small(String t, {Color color = AppColors.muted}) => Text(t,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: color, fontSize: 12));
    // The biggest category this month, if any.
    final top = _app.monthByCategory.entries.isEmpty
        ? null
        : _app.monthByCategory.entries
            .reduce((a, b) => a.value >= b.value ? a : b);
    final topCat = top == null ? null : _app.categoryById(top.key);
    return Column(children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _stat(
            SolarIconsBold.calendar,
            const Color(0xFF5CC9FB),
            'Today',
            MoneyText(_app.dayTotal, size: 24),
            change == null
                ? small(y == 0 ? 'Nothing spent yesterday' : '')
                : small(
                    '${up ? '↗' : '↘'} ${change.abs().round()}% vs yesterday',
                    color: up ? AppColors.amber : AppColors.green)),
        const SizedBox(width: 12),
        _stat(
            SolarIconsBold.chart,
            const Color(0xFFA98BFA),
            'Avg per day',
            MoneyText(_app.monthTotal / now.day, size: 24),
            small('over ${now.day} ${now.day == 1 ? 'day' : 'days'}')),
      ]),
      const SizedBox(height: 12),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _stat(
            SolarIconsBold.billList,
            const Color(0xFF32D6B9),
            'Entries',
            Text('${_app.monthCount}',
                style: const TextStyle(fontSize: 24, letterSpacing: -0.8)),
            small('this month')),
        const SizedBox(width: 12),
        _stat(
            topCat == null
                ? SolarIconsBold.widget
                : iconForCategoryKey(topCat.icon),
            topCat == null ? AppColors.muted : categoryColor(topCat),
            'Top category',
            Text(topCat?.name ?? '—',
                style: const TextStyle(fontSize: 20, letterSpacing: -0.5)),
            small(top == null ? 'No spending yet' : formatMoney(top.value))),
      ]),
    ]);
  }

  Widget _history() {
    final rows = <Widget>[];
    String? last;
    for (final e in _app.recent) {
      final label = dateLabel(e.date);
      if (label != last) {
        last = label;
        rows.add(Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 2),
          child: Text(label,
              style: const TextStyle(color: AppColors.muted, fontSize: 13)),
        ));
      }
      rows.add(ExpenseRow(e));
    }
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Expanded(
              child: Text('Transaction History',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500))),
          TextButton(
            onPressed: widget.onViewAll,
            child: const Row(mainAxisSize: MainAxisSize.min, children: [
              Text('View all', style: TextStyle(color: AppColors.muted)),
              Icon(SolarIconsOutline.altArrowRight,
                  size: 18, color: AppColors.muted),
            ]),
          ),
        ]),
        if (rows.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 28),
            child: Center(
              child: Text(
                  'No expenses yet. Type one above, e.g. "dentist 4000"',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.muted)),
            ),
          )
        else
          ...rows,
      ]),
    );
  }

  Widget _modelBanner() {
    Widget wrap(Widget child) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: GlassCard(padding: const EdgeInsets.all(14), child: child));
    switch (_app.status) {
      case ModelStatus.notStarted:
        return wrap(Row(children: [
          const Icon(SolarIconsBold.cloudDownload, color: AppColors.accent),
          const SizedBox(width: 12),
          const Expanded(
              child: Text(
                  'Download the offline model (23 MB, one time) so entries are sorted for you.')),
          TextButton(onPressed: _app.allowModel, child: const Text('Download')),
        ]));
      case ModelStatus.ready:
        return const SizedBox.shrink();
      case ModelStatus.failed:
        return wrap(Row(children: [
          const Icon(SolarIconsBold.cloudCross, color: AppColors.amber),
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

  Widget _answerCard(Answer a) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: GlassCard(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(a.headline,
                style:
                    const TextStyle(fontSize: 28, fontWeight: FontWeight.w300)),
            const SizedBox(height: 6),
            Text(a.detail,
                style: const TextStyle(color: AppColors.muted, fontSize: 13)),
            const SizedBox(height: 8),
            const Text('A question, so nothing is saved.',
                style: TextStyle(color: AppColors.faint, fontSize: 12)),
          ]),
        ),
      );

  Widget _previewCard(Draft d, int i) {
    final cat = _app.categoryByName(_picks[i] ?? d.category);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: GlassCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: d.amount == null
                  ? const Text('Add an amount',
                      style: TextStyle(fontSize: 18, color: AppColors.muted))
                  : MoneyText(d.amount!, size: 28),
            ),
            PillChip(
              icon: iconForCategoryKey(cat.icon),
              label: cat.name,
              selected: false,
              onTap: () async {
                final c = await _pickCategory();
                if (c != null) setState(() => _picks[i] = c.name);
              },
            ),
          ]),
          const SizedBox(height: 8),
          if (_drafts.length > 1)
            Text(d.description, style: const TextStyle(fontSize: 15)),
          Text(
              _picks[i] != null ? 'Your choice. I will remember it.' : d.reason,
              style: const TextStyle(color: AppColors.muted, fontSize: 12)),
        ]),
      ),
    );
  }
}

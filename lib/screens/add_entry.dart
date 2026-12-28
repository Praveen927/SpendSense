import 'dart:async';

import 'package:flutter/material.dart';
import 'package:solar_icons/solar_icons.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../utils/formatters.dart';
import '../widgets/date_field.dart';
import '../widgets/glass.dart';
import '../widgets/motion.dart';

Future<void> showTypeEntry(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _TypeSheet(),
    );

Future<void> showManualEntry(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _ManualSheet(),
    );

void _snack(ScaffoldMessengerState m, List<String> alerts) {
  if (alerts.isNotEmpty) {
    m.showSnackBar(SnackBar(content: Text(alerts.join('\n'))));
  }
}

// ---- type it -------------------------------------------------------------

class _TypeSheet extends StatefulWidget {
  const _TypeSheet();
  @override
  State<_TypeSheet> createState() => _TypeSheetState();
}

class _TypeSheetState extends State<_TypeSheet> {
  final _input = TextEditingController();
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
  }

  @override
  void dispose() {
    _app.removeListener(_onApp);
    _debounce?.cancel();
    _input.dispose();
    super.dispose();
  }

  // The model just became ready: re-read what is already typed.
  void _onApp() {
    if (_app.status == ModelStatus.ready && _input.text.trim().isNotEmpty) {
      unawaited(_parse(_input.text));
    }
  }

  void _onChanged(String v) {
    setState(() {}); // examples hide once there is text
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

  bool get _ready =>
      _drafts.isNotEmpty && _drafts.every((d) => (d.amount ?? 0) > 0);

  Future<void> _save() async {
    if (_saving) return;
    _saving = true;
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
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
      nav.pop();
      _snack(messenger, alerts);
    } finally {
      _saving = false;
    }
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

  @override
  Widget build(BuildContext context) {
    final canSave = _ready;
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 4, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(colors: [
                  AppColors.accent,
                  AppColors.accent.withValues(alpha: 0.45)
                ]),
              ),
              child: const Icon(SolarIconsBold.stars,
                  size: 20, color: Colors.white),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Smart entry',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w600)),
                    Text('Type it your way. I file it.',
                        style: TextStyle(color: AppColors.muted, fontSize: 12)),
                  ]),
            ),
          ]),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF080912),
              borderRadius: BorderRadius.circular(34),
              border:
                  Border.all(color: AppColors.accent.withValues(alpha: 0.35)),
              boxShadow: [
                BoxShadow(
                    color: AppColors.accent.withValues(alpha: 0.12),
                    blurRadius: 18)
              ],
            ),
            child: Row(children: [
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _input,
                  autofocus: true,
                  onChanged: _onChanged,
                  onSubmitted: (_) => _save(),
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(
                    hintText: 'Add an expense or ask a question',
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
                      size: 22,
                      color: canSave ? AppColors.onInk : AppColors.faint),
                ),
              ),
            ]),
          ),
          // Tap an example to try it; they go away once there is text.
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            alignment: Alignment.topCenter,
            child: _input.text.isEmpty
                ? Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final e in const [
                        'lunch 250',
                        'taxi 120 yesterday',
                        'netflix 649, gym 1500',
                        'how much on food this week?'
                      ])
                        PillChip(
                            label: e,
                            selected: false,
                            onTap: () {
                              setState(() => _input.text = e);
                              _onChanged(e);
                            }),
                    ]),
                  )
                : const SizedBox(width: double.infinity),
          ),
          // Cards ease in and the sheet grows with them instead of jumping.
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            alignment: Alignment.topCenter,
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_answer != null)
                    FadeSlideIn(child: _answerCard(_answer!)),
                  for (var i = 0; i < _drafts.length; i++)
                    FadeSlideIn(child: _previewCard(_drafts[i], i)),
                ]),
          ),
        ]),
      ),
    );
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

// ---- fill a form ---------------------------------------------------------

class _ManualSheet extends StatefulWidget {
  const _ManualSheet();
  @override
  State<_ManualSheet> createState() => _ManualSheetState();
}

class _ManualSheetState extends State<_ManualSheet> {
  final _app = AppState.instance;
  final _amount = TextEditingController();
  final _desc = TextEditingController();
  late int _category = _app.others.id;
  DateTime _date = _today();
  bool _saving = false;

  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  @override
  void dispose() {
    _amount.dispose();
    _desc.dispose();
    super.dispose();
  }

  double? get _value =>
      double.tryParse(_amount.text.trim().replaceAll(',', ''));
  bool get _valid => (_value ?? 0) > 0;

  Future<void> _save() async {
    if (_saving || !_valid) return;
    _saving = true;
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    final cat = _app.categoryById(_category);
    final text = _desc.text.trim().isEmpty ? cat.name : _desc.text.trim();
    // The category was picked by hand, so the model has nothing to learn here.
    final alerts = await _app.add(
        Draft(_value, cat.name, text, _date, '', source: text), text);
    nav.pop();
    _snack(messenger, alerts);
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
                Text('Add an expense',
                    style: Theme.of(context)
                        .textTheme
                        .headlineMedium
                        ?.copyWith(fontSize: 22)),
                const SizedBox(height: 16),
                TextField(
                  controller: _amount,
                  autofocus: true,
                  onChanged: (_) => setState(() {}),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                      labelText: 'Amount',
                      prefixText: '${currentCurrency.symbol} '),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _desc,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                      labelText: 'What was it? (optional)'),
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
                          label: 'Add expense',
                          onPressed: _valid ? _save : null)),
                ),
              ]),
        ),
      );
}

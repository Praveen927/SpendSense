import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter/services.dart' show rootBundle;

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../ai/classifier.dart';
import '../ai/embedder.dart';
import '../ai/model_store.dart';
import '../ai/symspell.dart';
import '../ai/text.dart';
import '../data/app_database.dart';
import '../log.dart';
import '../models/models.dart';
import '../utils/formatters.dart';
import '../widget_sync.dart';

/// notStarted: the user has not agreed to the one-time download yet.
enum ModelStatus { notStarted, downloading, loading, ready, failed }

/// What the app understood from the typed text.
class Draft {
  final double? amount;
  final String category;
  final String description;
  final DateTime date;
  final String reason;
  const Draft(
      this.amount, this.category, this.description, this.date, this.reason);
}

class AppState extends ChangeNotifier {
  AppState._();
  static final AppState instance = AppState._();

  final db = AppDatabase.instance;
  final _store = ModelStore();

  ModelStatus status = ModelStatus.notStarted;
  String userName = '';
  bool onboarded = false;
  bool modelOnDevice =
      false; // already downloaded (e.g. before onboarding existed)
  double progress = 0; // download, then example embedding
  String? error;

  List<Category> categories = [];
  List<Expense> expenses =
      []; // Transactions tab: honours the search and category filter
  List<Expense> recent = []; // Home: the latest few, unfiltered
  double monthTotal = 0;
  double dayTotal = 0;
  double yesterdayTotal = 0;
  double lastMonthTotal = 0;
  int monthCount = 0; // entries this month
  String search = ''; // Home list filters
  int? filterCategory;
  Map<int, double> budgets = {}; // category id (0 = overall) -> monthly limit
  Map<int, double> monthByCategory = {}; // this month's spend per category
  List<Recurring> recurring = [];
  int dataVersion =
      0; // bumped on every data change; screens that cache SQL results reload on it

  bool _starting = false;
  SymSpell? _spell;
  Classifier? _classifier;
  Map<String, String> _examples = {}; // built-in phrase -> category name

  Category get others => categories[defaultCategoryCount - 1];
  Category categoryById(int id) =>
      categories.firstWhere((c) => c.id == id, orElse: () => others);
  Category categoryByName(String n) =>
      categories.firstWhere((c) => c.name == n, orElse: () => others);

  Future<void> init() async {
    categories = await db.categories();
    final raw = jsonDecode(await rootBundle.loadString('assets/examples.json'))
        as Map<String, dynamic>;
    _examples = {
      for (final e in raw.entries)
        for (final p in (e.value as List)) (p as String).toLowerCase(): e.key
    };
    final dict = <String, int>{
      for (final e
          in jsonDecode(await rootBundle.loadString('assets/dictionary.json'))
              .entries)
        e.key as String: e.value as int,
    };
    for (final p in _examples.keys) {
      for (final w in p.split(RegExp(r'[^a-z0-9]+'))) {
        if (w.length >= 3) dict.putIfAbsent(w, () => 500);
      }
    }
    _spell = SymSpell(dict, protectedWords: SymSpell.defaultProtected);
    await refresh();
    userName = await db.setting('name') ?? '';
    onboarded = await db.setting('onboarded') == '1';
    modelOnDevice = await _store.existing() != null;
    // Never download without a yes; a model that is already on the phone just loads.
    if (modelOnDevice || await db.setting('model_consent') == 'yes') {
      unawaited(startModel());
    }
  }

  /// Ends onboarding: saves the name and, if the user agreed, starts the download.
  Future<void> completeOnboarding(String name, {required bool download}) async {
    userName = name.trim();
    onboarded = true;
    await db.setSetting('name', userName);
    await db.setSetting('onboarded', '1');
    notifyListeners();
    if (download) await allowModel();
  }

  /// The user agreed to the one-time model download (onboarding or the Home banner).
  Future<void> allowModel() async {
    await db.setSetting('model_consent', 'yes');
    unawaited(startModel());
  }

  Future<void> refresh() async {
    final now = DateTime.now();
    try {
      await db.applyRecurring(now);
    } catch (e) {
      log('recurring failed: $e'); // a bad rule must not stop the app
    }
    expenses = await _loadList();
    recent = await db.expenses(limit: 5);
    monthTotal = await db.monthTotal(now);
    dayTotal = await db.dayTotal(now);
    yesterdayTotal =
        await db.dayTotal(DateTime(now.year, now.month, now.day - 1));
    lastMonthTotal = await db.monthTotal(DateTime(now.year, now.month - 1));
    budgets = await db.budgets();
    recurring = await db.recurring();
    final byCat = await db.spendByCategory(
        DateTime(now.year, now.month), DateTime(now.year, now.month + 1));
    monthByCategory = {for (final r in byCat) r.categoryId: r.total};
    monthCount = byCat.fold(0, (a, r) => a + r.count);
    dataVersion++;
    notifyListeners();
    try {
      await WidgetSync.update(dayTotal, monthTotal);
    } catch (e) {
      log('widget update failed: $e'); // the widget must never break the app
    }
  }

  Future<List<Expense>> _loadList() =>
      db.expenses(limit: 300, search: search, categoryId: filterCategory);

  /// Applies the Home search box / category chip without touching anything else.
  Future<void> setFilter(
      {String? query, int? categoryId, bool clearCategory = false}) async {
    if (query != null) search = query;
    if (clearCategory) {
      filterCategory = null;
    } else if (categoryId != null) {
      filterCategory = categoryId;
    }
    expenses = await _loadList();
    notifyListeners();
  }

  Future<void> setBudget(int categoryId, double? amount) async {
    await db.setBudget(categoryId, amount);
    await refresh();
  }

  Future<void> addRecurring(Recurring r) async {
    await db.addRecurring(r);
    await refresh(); // runs it right away if its day has already passed
  }

  Future<void> deleteRecurring(Recurring r) async {
    await db.deleteRecurring(r.id!);
    await refresh();
  }

  /// Adds a custom category. Its name is taught as its first example phrase.
  Future<String?> addCategory(String name, String icon,
      {List<String> phrases = const []}) async {
    final n = name.trim();
    if (n.isEmpty) return 'Enter a name';
    if (categories.any((c) => c.name.toLowerCase() == n.toLowerCase())) {
      return 'That name is taken';
    }
    // The colour shown comes from categoryColor(id); this stored value is unused.
    final id = await db.addCategory(n, icon, '#7C8AFF');
    categories = await db.categories();
    final cat = categories.firstWhere((c) => c.id == id);
    for (final ph in {n.toLowerCase(), ...phrases}) {
      await _learn(ph, cat);
    }
    await refresh();
    return null;
  }

  /// Example phrases of [c]: the built-in ones and the ones the user taught.
  Future<({List<String> builtIn, List<String> taught})> phrasesOf(
      Category c) async {
    final taught = [
      for (final e in (await db.examples()).entries)
        if (e.value == c.id) e.key
    ]..sort();
    final builtIn = [
      for (final e in _examples.entries)
        if (e.value == c.name && !taught.contains(e.key)) e.key
    ]..sort();
    return (builtIn: builtIn, taught: taught);
  }

  /// Teaches [c] more phrases, e.g. app names ("zerodha, groww"). A phrase that
  /// already belonged to another category moves to [c].
  Future<void> addPhrases(Category c, List<String> phrases) async {
    for (final p in phrases) {
      await _learn(p, c);
    }
    notifyListeners();
  }

  /// Removes a taught phrase; a built-in phrase it had overridden comes back.
  Future<void> removePhrase(String phrase) async {
    await db.deleteExample(phrase);
    _classifier?.remove(phrase);
    final original = _examples[phrase];
    if (original != null) await _classifier?.add(phrase, original);
    notifyListeners();
  }

  Future<void> deleteCategory(Category c) async {
    if (!c.isCustom) return;
    await db.deleteCategory(c.id, others.id);
    categories = await db.categories();
    _classifier?.removeCategory(c.name);
    if (filterCategory == c.id) filterCategory = null;
    await refresh();
  }

  /// Writes every expense to a CSV file and opens the share sheet.
  Future<void> exportCsv() async {
    final all = await db.expenses();
    final b = StringBuffer('date,amount,category,description,typed\n');
    for (final e in all) {
      b.writeln([
        e.date.toIso8601String().substring(0, 10),
        e.amount,
        csvText(categoryById(e.categoryId).name),
        csvText(e.description),
        csvText(e.rawInput)
      ].join(','));
    }
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/spendsense_expenses.csv');
    await f.writeAsString(b.toString());
    await SharePlus.instance.share(
        ShareParams(files: [XFile(f.path)], subject: 'SpendSense expenses'));
  }

  /// Downloads (once) and loads the model, then embeds the example phrases.
  Future<void> startModel() async {
    if (_starting) return; // e.g. Retry tapped twice
    _starting = true;
    try {
      final total = Stopwatch()..start();
      error = null;
      status = ModelStatus.downloading;
      progress = 0;
      notifyListeners();
      final (model, vocab) = await _store.ensure((p) {
        progress = p;
        notifyListeners();
      });

      log('model files ready after ${total.elapsedMilliseconds}ms');
      status = ModelStatus.loading;
      progress = 0;
      notifyListeners();
      final embedder = await OnnxEmbedder.load(model, vocab);
      final cacheFile = await _store.cacheFile();
      final cache = <String, Float32List>{};
      if (await cacheFile.exists()) {
        try {
          (jsonDecode(await cacheFile.readAsString()) as Map<String, dynamic>)
              .forEach((k, v) {
            cache[k] = Uint8List.fromList(base64Decode(v as String))
                .buffer
                .asFloat32List();
          });
        } catch (_) {} // a bad cache is just recomputed
      }
      final c = Classifier(embedder, cache: cache);
      final learned = {
        for (final e in (await db.examples()).entries)
          e.key: categoryById(e.value).name
      };
      final all = {..._examples, ...learned}; // what the user taught wins
      var done = 0;
      for (final e in all.entries) {
        await c.add(e.key, e.value);
        if (++done % 10 == 0) {
          progress = done / all.length;
          notifyListeners();
        }
      }
      await cacheFile.writeAsString(jsonEncode({
        for (final e in cache.entries)
          e.key: base64Encode(e.value.buffer.asUint8List())
      }));
      _classifier = c;
      status = ModelStatus.ready;
      log('ready: ${c.size} examples, total ${total.elapsedMilliseconds}ms');
    } catch (e) {
      error = '$e';
      status = ModelStatus.failed;
      log('model setup failed: $e');
    } finally {
      _starting = false;
    }
    notifyListeners();
  }

  Future<Draft?> preview(String text) async {
    final sw = Stopwatch()..start();
    final p = parseText(text);
    if (p.cleaned.isEmpty) return null;
    // The user's own words are what gets saved; the spell-corrected text is
    // only a second opinion for the classifier.
    final phrase = p.description.isEmpty ? p.cleaned : p.description;
    final corrected = _spell?.correct(phrase) ?? phrase;

    var category = 'Others';
    var reason = 'The model is still getting ready, so Others for now.';
    final c = _classifier;
    if (c != null) {
      try {
        final r = await c.classifyEither(phrase, corrected);
        category = r.category;
        reason = r.matched == null
            ? 'Nothing to compare with, so Others.'
            : r.similarity >= c.threshold
                ? 'Similar to "${r.matched}" (${(r.similarity * 100).round()}%).'
                : 'Not close to anything I know, so Others.';
      } catch (e) {
        reason = 'Could not run the model, so Others.';
        log('classify failed: $e');
      }
    }
    log('"$text" => $category | $reason | ${sw.elapsedMilliseconds}ms');
    return Draft(p.amount, category, _cap(phrase), p.date, reason);
  }

  static String _cap(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  /// Saves the expense. If the user changed the category, remember the phrase.
  Future<void> add(Draft d, String rawInput, {String? categoryName}) async {
    final cat = categoryByName(categoryName ?? d.category);
    await db.insertExpense(Expense(
      amount: d.amount ?? 0,
      categoryId: cat.id,
      description: d.description,
      rawInput: rawInput,
      date: d.date,
    ));
    unawaited(HapticFeedback.lightImpact());
    if (categoryName != null && categoryName != d.category) {
      await _learn(d.description, cat);
    }
    await refresh();
  }

  /// Saves an edited expense. A changed category teaches the classifier.
  Future<void> update(Expense old,
      {required double amount,
      required Category category,
      required String description}) async {
    await db.updateExpense(old.id!,
        amount: amount, categoryId: category.id, description: description);
    if (category.id != old.categoryId) await _learn(description, category);
    await refresh();
  }

  Future<void> delete(Expense e) async {
    await db.deleteExpense(e.id!);
    await refresh();
  }

  /// Puts a deleted expense back (the Undo on the delete snackbar).
  Future<void> restore(Expense e) async {
    await db.insertExpense(e);
    await refresh();
  }

  Future<void> _learn(String phrase, Category c) async {
    if (phrase.trim().isEmpty) return;
    await db.addExample(phrase, c.id);
    await _classifier?.add(phrase, c.name);
  }
}

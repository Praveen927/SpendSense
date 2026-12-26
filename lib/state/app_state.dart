import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:flutter/services.dart' show rootBundle;

import '../ai/classifier.dart';
import '../ai/embedder.dart';
import '../ai/model_store.dart';
import '../ai/symspell.dart';
import '../ai/text.dart';
import '../data/app_database.dart';
import '../log.dart';
import '../models/models.dart';
import '../widget_sync.dart';

enum ModelStatus { downloading, loading, ready, failed }

/// What the app understood from the typed text.
class Draft {
  final double? amount;
  final String category;
  final String description;
  final DateTime date;
  final String reason;
  const Draft(this.amount, this.category, this.description, this.date, this.reason);
}

class AppState extends ChangeNotifier {
  AppState._();
  static final AppState instance = AppState._();

  final db = AppDatabase.instance;
  final _store = ModelStore();

  ModelStatus status = ModelStatus.downloading;
  double progress = 0; // download, then example embedding
  String? error;

  List<Category> categories = [];
  List<Expense> expenses = [];
  double monthTotal = 0;
  double dayTotal = 0;
  int dataVersion = 0; // bumped on every data change; screens that cache SQL results reload on it

  bool _starting = false;
  SymSpell? _spell;
  Classifier? _classifier;
  Map<String, String> _examples = {}; // built-in phrase -> category name

  Category categoryById(int id) =>
      categories.firstWhere((c) => c.id == id, orElse: () => categories.last);
  Category categoryByName(String n) =>
      categories.firstWhere((c) => c.name == n, orElse: () => categories.last);

  Future<void> init() async {
    categories = await db.categories();
    final raw = jsonDecode(await rootBundle.loadString('assets/examples.json'))
        as Map<String, dynamic>;
    _examples = {
      for (final e in raw.entries)
        for (final p in (e.value as List)) (p as String).toLowerCase(): e.key
    };
    final dict = <String, int>{
      for (final e in jsonDecode(await rootBundle.loadString('assets/dictionary.json'))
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
    unawaited(startModel());
  }

  Future<void> refresh() async {
    expenses = await db.expenses(limit: 200);
    monthTotal = await db.monthTotal(DateTime.now());
    dayTotal = await db.dayTotal(DateTime.now());
    dataVersion++;
    notifyListeners();
    try {
      await WidgetSync.update(dayTotal, monthTotal);
    } catch (e) {
      log('widget update failed: $e'); // the widget must never break the app
    }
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
            cache[k] = Uint8List.fromList(base64Decode(v as String)).buffer.asFloat32List();
          });
        } catch (_) {} // a bad cache is just recomputed
      }
      final c = Classifier(embedder, cache: cache);
      final learned = {
        for (final e in (await db.examples()).entries) e.key: categoryById(e.value).name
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
        for (final e in cache.entries) e.key: base64Encode(e.value.buffer.asUint8List())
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

  static String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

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
    if (categoryName != null && categoryName != d.category) {
      await _learn(d.description, cat);
    }
    await refresh();
  }

  /// Saves an edited expense. A changed category teaches the classifier.
  Future<void> update(Expense old, {required double amount, required Category category, required String description}) async {
    await db.updateExpense(old.id!, amount: amount, categoryId: category.id, description: description);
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

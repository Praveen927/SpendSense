# SpendSense

Private, offline-first expense tracker (Flutter). Users type sentences like "Spent ₹250 on lunch"; the app turns them into structured expenses stored in local SQLite. Currency is Indian rupees. Product spec: `spendsense_product_specification.md`; UI mockup: `idea.html`.

## Commands

```bash
flutter pub get
flutter run                # Android device/emulator (arm64, minSdk 30)
flutter run -d chrome      # web preview: rules only, no LLM
flutter test               # test/database_test.dart, test/rule_parser_test.dart
flutter analyze            # lints: analysis_options.yaml (flutter_lints)
```

## Architecture

- `lib/main.dart`: entry. On web it swaps in `databaseFactoryFfiWeb` (SQLite WASM, `web/sqlite3.wasm`, `web/sqflite_sw.js`), then `AppController.instance.init()`.
- `lib/state/app_controller.dart`: singleton `ChangeNotifier`, the only app state. No other state-management package.
- `lib/data/app_database.dart`: singleton `AppDatabase.instance` (sqflite). Schema version 1, seeded with 9 default categories.
- `lib/ai/`: hybrid parsing, in order:
  1. `rule_parser.dart`: deterministic rules (fast path).
  2. Learned keyword cache (in `ai_service.dart`, via the DB).
  3. `local_llm.dart`: on-device Qwen3 0.6B via `flutter_edge_ai` + LiteRT-LM. Used only when rules fail.
  `ParsedDraft.source` records which tier produced a result ("rule", "keyword cache", "local AI", "fallback").
- `lib/ai/model_config.dart`: the single place to change the model. The model is not bundled; it downloads once on first launch.
- `lib/screens/`: `root_shell` (navigation), `home`, `analytics`, `ask`, `model_setup`, `settings`. `lib/widgets/charts.dart` uses custom painters (no chart package).

## Rules to keep

- The LLM never does math. Totals, budgets and answers come from SQLite queries in `AppDatabase`; the LLM only extracts fields or search parameters as JSON.
- Money data stays on-device. No network calls except the one-time model download.
- LLM output is untrusted: category must be one of the 9 defaults, amount may be 0, `relative_date` is only today/yesterday/tomorrow. Keep the fallback path working.
- Web has no LLM. Anything new in `lib/ai/` must degrade to rules-only on web.
- Tests use `sqflite_common_ffi` and delete `spendsense.db` in `setUpAll`; `LocalLlm()` is constructed but never initialised in tests.
- Run `flutter test` after changing the parser, DB or `AiService`.

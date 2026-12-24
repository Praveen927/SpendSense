# SpendSense

Private, offline-first expense tracker for Android/iOS, built with Flutter.

Type normal sentences like `Spent ₹250 on lunch` or `Paid ₹1,200 for petrol yesterday`.
The app turns them into structured expenses. All money data stays on the phone in SQLite.
A small AI model (Qwen3 0.6B) runs on the device and is downloaded once on first launch.

## MVP features

- Natural-language expense entry with live preview and one-tap undo
- Rule fast-path + learned keyword cache + local LLM parser (`lib/ai/`)
- SQLite ledger with default categories and custom category fixes
- Monthly overall budget and per-category budgets with 75% / 90% / 100% states
- Spending pace chart (line with forecast) and category donut chart
- Ask SpendSense: spending questions and unusual-spending alerts (all math from SQLite)
- JSON backup export
- Dark UI from `idea.html`

## Stack

- Flutter, Material 3 dark theme
- `flutter_edge_ai` + `flutter_edge_ai_litertlm` (LiteRT-LM engine, `.litertlm` model)
- `sqflite`, `shared_preferences`, `intl`
- State: `ChangeNotifier` (`lib/state/app_controller.dart`)
- Charts: custom painters (no chart package)

## Run

```bash
flutter pub get
flutter run            # Android device/emulator (arm64, Android 11 / API 30+)
flutter run -d chrome  # web preview (rules only; model runs on phones)
flutter test           # parser + SQLite/AI service tests
```

Requirements for the on-device model:

- Android `minSdk 30`, arm64-v8a
- `INTERNET` permission for the one-time model download

## Model

The model is NOT in git and NOT bundled in the APK. On first launch the app
downloads `Qwen3-0.6B.litertlm` (~614 MB) from Hugging Face with a progress bar,
then works offline. Change the model in `lib/ai/model_config.dart`.

## Layout

```
lib/
  main.dart
  theme.dart
  models/models.dart
  data/app_database.dart
  ai/model_config.dart     model URL/name in one place
  ai/local_llm.dart        download + one-shot generation
  ai/rule_parser.dart      deterministic parser
  ai/ai_service.dart       hybrid parse + Ask answers (SQL math)
  state/app_controller.dart
  screens/                 home, ask, analytics, settings, model setup
  widgets/                 cards, pace line chart, donut chart
```

## Spec and design

- `spendsense_product_specification.md` — product spec
- `idea.html` — visual design reference

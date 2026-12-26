# SpendSense

Tiny offline expense tracker (Flutter, Android). Type "dentist 4000"; it is filed under a category using a small on-device embedding model. Currency is Indian rupees. Money data never leaves the phone.

## Commands

```bash
flutter pub get
flutter run                # Android device (the model is arm64-only)
flutter test               # test/text_test.dart, classifier_test.dart, database_test.dart, dashboard_test.dart, formatters_test.dart
flutter analyze
```

## How it works

`AppState.preview(text)` in `lib/state/app_state.dart`:
1. `lib/ai/text.dart`: strip UPI/gpay/txn tokens, extract amount, date, description.
2. `lib/ai/symspell.dart`: spell-correct (`assets/dictionary.json` + words from the examples) only as a second opinion for the classifier. The user's own words are saved and shown, never replaced. Words under 8 letters allow 1 edit, so "snooker" cannot become "scooter".
3. `lib/ai/classifier.dart`: `classifyEither(original, corrected)` keeps the typed word unless the corrected one is clearly closer (+0.1) or the original matches nothing. Embed the description with MiniLM-L6 (`embedder.dart`, ONNX Runtime via `flutter_onnxruntime`) and take the category of the nearest example phrase. Similarity below 0.45 means `Others`.

There is no training. Categories are defined by example phrases in `assets/examples.json`. A category fix (in the preview or in the edit sheet) stores the phrase in the `examples` table and adds it to the classifier, so it learns the user's wording.

## UI

Glassmorphism: `lib/theme.dart` (palette, themes), `lib/widgets/glass.dart` (`AppBackground` via `MaterialApp.builder`, `GlassCard`, `GradientButton`, `IconTile`, `GlassNavBar`). `lib/screens/root_shell.dart` holds four tabs: Home (new entry, totals, latest 5 expenses, "View all"), Transactions (`transactions_screen.dart`: full lazy list, search, category filter), Dashboard, More. The nav bar hides only when a list has really scrolled down (`ScrollUpdateNotification`, past 40 px) and returns on any scroll up. Rows are `widgets/expense_tile.dart`. Tapping an expense opens `edit_expense_sheet.dart` (words, amount, category; `AppState.update`). Long lists use `GlassCard(blur: false)` for speed. `AppState.dataVersion` tells the Dashboard tab to reload.

## More tab

`lib/screens/more_screen.dart`: Budgets (overall limit with `category_id = 0`, plus per category; bar on Home via `widgets/budget_bar.dart`), Recurring (monthly rules; `AppDatabase.applyRecurring` runs from `AppState.refresh()`, once per month, no back-fill of months the app was never opened), Categories (every category expands to show its example phrases: built-in, plus the ones you taught, removable; add words like app names to any category, or while creating one, so the model maps them there; ids above `defaultCategoryCount` = custom, deleting moves expenses to Others), Export CSV (`share_plus`, file in the temp folder). DB is schema v2 (`budgets`, `recurring`). Transactions has a search box and category chips; filtering is SQL (`AppDatabase.expenses(search:, categoryId:)`). "Others" is found by position (`AppState.others`), so never reorder the seeded categories.

## Dashboard

`lib/screens/dashboard_screen.dart` (second tab; reloads on `AppState.dataVersion`): a period filter (`lib/dashboard/period.dart`) and a multi-select category filter drive a donut chart by category and a bar chart by day (by month for "This year"), built with `fl_chart`. All sums come from SQL (`AppDatabase.spendByCategory` / `spendByBucket`); the screen only draws them. Touch a donut slice or a bar for its amount.

## Reminder and widget

- `lib/reminders.dart`: one local notification a day at 20:00 (device time zone), inexact schedule so no alarm permission. Called from `main()`; failure never blocks the app. Android 13+ shows a permission prompt on first launch.
- `lib/widget_sync.dart` + `android/.../SpendWidgetProvider.kt`: home-screen widget with today's and this month's totals. `AppState.refresh()` pushes the numbers; the widget shows zero when its saved day/month is no longer current. Tapping it opens the app with `spendsense://new`, and `HomeScreen` focuses the input (there is no separate "new entry" screen).
- Android needs core-library desugaring (`build.gradle.kts`) and the receivers in `AndroidManifest.xml` for these to work. Do not remove them.

## Model

`lib/ai/model_store.dart` downloads `model_qint8_arm64.onnx` (~23 MB, size-checked) and `vocab.txt` from Hugging Face on first launch into app support storage, then works offline. Embeddings of the examples are cached in `embeddings.json` there.

## Production notes

- Logging goes through `lib/log.dart` (`log()`), which prints only in debug builds. Never use `print`/`debugPrint` directly: typed expenses must not reach the device log in release.
- The model URL is pinned to a Hugging Face commit in `model_store.dart`. If you change the model, update the revision and the size/line-count checks together.
- `android:allowBackup="false"`: the money database must not be copied to Google backups.
- `compileSdk` is 37 because `flutter_local_notifications` and `androidx.core` require it. Release signing reads `android/key.properties` (git-ignored); without it the release build uses the debug key.
- `build.gradle.kts` strips x86 and 32-bit ARM libraries (`packaging.jniLibs.excludes`): the model is arm64-only, and this takes the release APK from about 137 MB to about 49 MB. Remove it only if you ship a model for other CPUs.
- Lints beyond `flutter_lints`: `unawaited_futures`, `prefer_final_locals`.

## Rules to keep

- The model only picks a category. Totals come from SQL in `AppDatabase`.
- Never block the UI: embedding runs in the ONNX plugin's native side; keep calls async.
- The UI must stay usable while the model is downloading (category falls back to `Others`).
- Tests use a fake `Embedder` and `sqflite_common_ffi` with their own temp database folder (test files run in parallel).
- Run `flutter test` after changing parsing, classifier or the database.

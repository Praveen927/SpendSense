# Money Manager

Tiny offline expense tracker (Flutter, Android). Type "dentist 4000"; it is filed under a category using a small on-device embedding model. One currency per install, chosen in More > Currency (`lib/utils/currency.dart`: INR, USD, EUR, GBP, AED, SGD, AUD, CAD, JPY; a new install starts with the phone's currency, existing installs stay INR). It only changes the symbol and grouping: saved amounts are plain numbers and are not converted. Use `formatMoney` / `formatCompact` / `currentCurrency`, never a hard-coded sign. Money data never leaves the phone.

## Commands

```bash
flutter pub get
flutter run                # Android device (the model is arm64-only)
flutter test               # test/text_test.dart, classifier_test.dart, database_test.dart, dashboard_test.dart, formatters_test.dart
flutter analyze
```

## How it works

Before that, `AppState.ask` (`lib/ai/ask.dart` `parseQuestion`) checks whether the text is a question with no amount ("how much on food this week?", "biggest expense last month", "which category most?"). If so Home shows an answer card and saves nothing; kinds are total, biggest, count, top category, per day, and the numbers come from SQL (`AppDatabase.summary`, `spendByCategory`, `expenses(biggestFirst:)`). Keyword rules, not the model, so it also works before the download.

Typed text is first split by `splitEntries` (`lib/ai/text.dart`): "dentist 4000, taxi 200 and lunch 150" becomes three entries, but only when every part has its own words and amount. `AppState.previewAll` returns one `Draft` per entry. `AppState.add` returns budget warnings (80% / 100% of the overall or category limit, `budgetAlert` in `formatters.dart`); Home shows them in a snackbar.

`AppState.preview(text)` in `lib/state/app_state.dart`:
1. `lib/ai/text.dart`: strip UPI/gpay/txn tokens, extract amount, date, description.
2. `lib/ai/symspell.dart`: spell-correct (`assets/dictionary.json` + words from the examples) only as a second opinion for the classifier. The user's own words are saved and shown, never replaced. Words under 8 letters allow 1 edit, so "snooker" cannot become "scooter".
3. `lib/ai/classifier.dart`: `classifyEither(original, corrected)` keeps the typed word unless the corrected one is clearly closer (+0.1) or the original matches nothing. Embed the description with MiniLM-L6 (`embedder.dart`, ONNX Runtime via `flutter_onnxruntime`) and take the category of the nearest example phrase. Similarity below 0.45 means `Others`.

There is no training. Categories are defined by example phrases in `assets/examples.json`. A category fix (in the preview or in the edit sheet) stores the phrase in the `examples` table and adds it to the classifier, so it learns the user's wording.

## Boot and first run

`lib/main.dart` `_Boot`: `SplashScreen` (shown at least 1.4 s while `AppState.init()` runs) -> `OnboardingScreen` if `AppState.onboarded` is false -> `RootShell`. Onboarding asks "What should we call you?" and then for consent to the one-time model download. The model is never downloaded without a yes (`ModelStatus.notStarted`); "Not now" leaves entries in Others and Home shows a Download banner (`AppState.allowModel`). A model already on the phone loads without asking, and onboarding then skips the consent step. Name, `onboarded` and `model_consent` live in the `settings` table (DB v3). Android launch background is the app's near-black (`res/values/colors.xml`, `values-v31/styles.xml`) so there is no white flash.

## UI

Icons: `solar_icons` (Solar set; bold for category/tile icons, outline for small controls and idle nav). Do not use `phosphor_flutter`: it does not compile on this Flutter (IconData is final). Font: Plus Jakarta Sans, one variable file in `assets/fonts/` (weights work through the wght axis). Dark frosted-glass look modelled on a light "Total Balance / Analytics / AI Finance Coach" reference. `lib/theme.dart`: palette (near-black backdrop with faint cool glows, no purple; near-white `ink` for the selected pill and main button, sky-blue `accent` for charts and progress). `lib/widgets/glass.dart`: `AppBackground` (via `MaterialApp.builder`), `GlassCard` (translucent, no backdrop blur on purpose: it froze the UI when the keyboard resized the screen), `PillButton`, `PillChip` (filters/tabs), `RoundButton`, `GlassTopBar` (pushed screens), `TwoToneTitle`, `MoneyText` (light whole part, muted decimals), `IconTile`, `GlassNavBar` (two pieces: a compact dock of four filled tab icons on the left with a tinted capsule that glides to the active tab, and a big gradient `+` button on the right; a faded, blurred band behind them so scrolled content does not collide).

Adding: the round `+` button on the right of the nav bar opens a speed-dial in `RootShell` (screen dims, the `+` turns into an `x`, two chips fan out above it): "Smart entry" (`showTypeEntry` in `lib/screens/add_entry.dart`: a sheet with the entry bar, preview cards, questions) or "Manual entry" (`showManualEntry`: amount, description, category, date; a hand-picked category teaches nothing). Home has no entry box. Editing an expense can also change its date (`widgets/date_field.dart`; the time of day is kept).

Tabs (`lib/screens/root_shell.dart`): Home (greeting, "Total Spent" hero with budget strip, 2x2 stat cards, Transaction History of the latest 5 with "View all"), Transactions (`transactions_screen.dart`: List | Calendar switch; list = date-grouped lazy list, search, category pills; calendar = `calendar_view.dart`, a month grid (Monday first, `dashboard/month_grid.dart`) with each day's spend from `spendByBucket`, tint by amount, tap a day to list and edit its entries), Analytics (`dashboard_screen.dart`), More (tile list). The nav bar hides only when a list has really scrolled down (`ScrollUpdateNotification`, past 40 px) and returns on any scroll up. Rows are `widgets/expense_tile.dart`; tapping one opens `edit_expense_sheet.dart`. `AppState.dataVersion` tells Analytics to reload. Category colours: `categoryColor` in `utils/formatters.dart`.

## More tab

`lib/screens/more_screen.dart`: Budgets (overall limit with `category_id = 0`, plus per category; bar on Home via `widgets/budget_bar.dart`), Recurring (monthly rules; `AppDatabase.applyRecurring` runs from `AppState.refresh()`, once per month, no back-fill of months the app was never opened), Categories (every category expands to show its example phrases: built-in, plus the ones you taught, removable; add words like app names to any category, or while creating one, so the model maps them there; ids above `defaultCategoryCount` = custom, deleting moves expenses to Others), Export CSV (`share_plus`, file in the temp folder). DB is schema v2 (`budgets`, `recurring`). Transactions has a search box and category chips; filtering is SQL (`AppDatabase.expenses(search:, categoryId:)`). "Others" is found by position (`AppState.others`), so never reorder the seeded categories.

## Dashboard (Analytics tab)

`lib/screens/dashboard_screen.dart`: a period filter (`lib/dashboard/period.dart`) and a multi-select category filter drive a donut by category (top 4 plus "Other"; one continuous donut clipped by the card's right edge, about 80% visible, a thin ring (40 px) with the total in the hole; the hole (56) is smaller than the 60 px the centre sits inside the edge, so every slice keeps its inner part in view) and a smooth area line by day (by month for "This year"), built with `fl_chart`. All sums come from SQL (`AppDatabase.spendByCategory` / `spendByBucket`); the screen only draws them. Touch a donut slice or the line for its amount.

## Reminder and widget

- `lib/reminders.dart`: one local notification a day at 20:00 (device time zone), inexact schedule so no alarm permission. Called when the app enters Home (after onboarding on first run, so the Android 13+ permission prompt does not cover the splash); failure never blocks the app. Android 13+ shows a permission prompt on first launch.
- `lib/widget_sync.dart` + `android/.../SpendWidgetProvider.kt`: home-screen widget (4x2) with today's and this month's totals and a 7-day bar chart. The chart is drawn natively in `SpendWidgetProvider.kt` (Bitmap + Canvas) from a `week` string (`yyyy-MM-dd:amount,...`) so it slides at midnight without the app running; no Flutter render. `AppState.refresh()` pushes the numbers; the widget shows zero when its saved day/month is no longer current. Tapping it opens the app with `moneymanager://new`, and `RootShell` opens the type-an-entry sheet.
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

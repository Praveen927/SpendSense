# Money Manager — Product Specification (current state)

Last updated: 2026-12-27 (architecture overview, multi-entry typing, budget alerts and typed questions added). This describes what the app does today. Earlier versions of this document described a larger plan (local LLM, budgets, analytics, Q&A); that code was removed in the 0.2.0 rewrite. See "Not built" for what was dropped.

## 1. What it is

A tiny, offline expense tracker for Android (one currency per install). You type a normal phrase such as `dentist 4000` or `swigy 250`. The app fixes spelling, finds the amount, picks a spending category, and saves the entry. All data stays on the phone. The only network use is a one-time download of a 23 MB model on first launch.

## 1a. Architecture

Everything runs on the phone, in four layers:

```
Screens (lib/screens, lib/widgets)      draw things, call AppState only
   |
AppState (lib/state/app_state.dart)     the one ChangeNotifier that ties it together
   |-- Understanding (lib/ai)           text -> amount/date/words -> category; questions
   |-- Storage (lib/data)               SQLite: all totals and answers come from SQL
   '-- Extras                           reminder, home widget, one-time model download
```

- **Screens:** splash, onboarding (first run), then a shell with four tabs: Home, Transactions, Analytics, More.
- **AppState:** turns typed text into one or more entries, answers typed questions, saves, edits and deletes, and warns when a budget limit is crossed.
- **Understanding:** `text.dart` (clean, amount, date, `splitEntries`), `symspell.dart` (second opinion only), `classifier.dart` and `embedder.dart` (MiniLM nearest example), `ask.dart` (keyword rules for questions), `model_store.dart` (download after consent).
- **Rule:** the model only picks a category. Totals, chart numbers and question answers are SQL.

## 2. User flow

1. **First launch.** The app starts immediately. A banner shows the model download ("about 23 MB, one time") and then "Getting the model ready…". The app is usable meanwhile; entries are filed under Others until the model is ready.
2. **Add an expense.** Tap the big + button at the right of the bottom bar; two options fan out above it: "Smart entry" (or "Manual entry" for amount, category and date). In "Smart entry", type into the text box. After a 300 ms pause a preview card shows:
   - the amount (or "Add an amount"),
   - the category chip,
   - a one-line reason, for example `Similar to "dentist" (76%).`
3. **Change the category** (optional). Tap the chip and pick another. The preview then says "Your choice. I will remember it."
4. **Add.** The Add button is enabled when an amount above 0 was found. The entry appears in the list and the month total updates.
5. **Fix later.** Tap an entry to change its category. Swipe it to delete it.

### 2a. Several entries in one line

`dentist 4000, taxi 200 and lunch 150` becomes three entries, each with its own preview card and category chip, saved together. It splits on comma, "and", "&", ";" and new lines, but only when every part has its own words and amount, so `tea and biscuits 50` and `rent 1,000` stay one entry (`splitEntries` in `lib/ai/text.dart`).

### 2b. Budget alerts

When a saved entry takes the overall monthly budget or its category budget past 80% or 100%, a snackbar says so ("Food & Dining: ₹300 over the ₹5,000 budget"). Each threshold warns once, and only entries dated in the current month count. It is in-app only, not a system notification, since entries can only be added inside the app.

### 2b2. Calendar

Transactions has a List | Calendar switch. Calendar shows one month as a grid (weeks start on Monday) with the month total on top and arrows to move between months (not past the current one). Each day cell shows the day number and what was spent that day in short form (`450`, `1.2k`); the more spent, the stronger the tint. Today has a ring and the chosen day a white border. Tapping a day (future days are dimmed) lists that day's entries below the grid with the day total; they can be edited or swiped away like anywhere else, and the grid updates. The month's totals come from SQL (`spendByBucket`).

### 2c. Ask your money

A text with no amount that reads like a question is answered instead of saved: `how much on food this week?`, `how many times on coffee`, `biggest expense last month`, `which category did I spend most on?`, `average per day this month`. Periods: today, yesterday, this and last week (Monday start), this and last month, this and last year, last N days, past week or month, all time; the default is this month. The subject is a category word or a search word in the description. The answer card says nothing is saved. Questions are read by keyword rules (`lib/ai/ask.dart`), not the model, so they work before the download. The numbers come from `AppDatabase.summary`, `spendByCategory` and `expenses(biggestFirst:)`.

The home screen shows the month total, the stats and the latest 5 expenses (see 9a). New entries are added from the + button in the bottom bar. Any entry can be edited, including its date, from the calendar picker.

### 2.0 Dashboard

The chart icon on the home screen opens a dashboard:

- **Filters:** a period (This month, Last month, Last 7 days, Last 30 days, This year) and any number of categories (none selected means all).
- **Summary:** total, number of entries, and average per day (days that have started so far in the period).
- **Donut chart** of spending by category. Touching a slice, or tapping its row in the list below, shows that category's amount and share in the centre.
- **Bar chart** of spending by day, or by month for "This year". Touching a bar shows its date and amount. Days with no spending are drawn as empty bars.
- **Empty state:** "No expenses for these filters" when nothing matches.

All figures come from SQL aggregations, not from the charts. The charts are drawn with `fl_chart`.

### 2.1 Daily reminder

Once a day at 8:00 PM (the phone's time zone) a notification says: "How did today go? Check your dashboard and add your new expenses." It is a local notification set up by the app itself, with no server, so it works offline. It keeps firing after a reboot. The time is fixed in code (`Reminders.hour`); there is no settings screen. If notifications are denied at the Android prompt (Android 13+), no reminder is set. The delivery is inexact and can arrive a few minutes late.

### 2.2 Home-screen widget

An Android widget (about 4x2 cells) shows **Today** and **This month** spending and a bar chart of the last 7 days (today's bar is white, empty days a small stub). Tapping it opens the app with the type-an-entry sheet ready. The app refreshes the widget whenever it adds, changes or deletes an entry; Android also refreshes it about every 30 minutes. After midnight (or a new month) the widget shows ₹0 for the expired period until the app next runs, since the totals are only known to the app.

## 3. Categories

Food & Dining, Travel & Fuel, Shopping, Bills & Utilities, Entertainment, Health & Medical, Others. Groceries are in Food & Dining; subscriptions and EMIs are in Bills & Utilities. Others is also the fallback when nothing matches.

## 4. How a phrase becomes a category

Implemented in `AppState.preview` (`lib/state/app_state.dart`).

| Step             | File                                     | What happens                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                  |
| ---------------- | ---------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1. Clean         | `lib/ai/text.dart`                       | Removes payment tokens (gpay, phonepe, paytm, upi, imps, neft, txn, utr, bhim, via, using, through), reference numbers and transaction ids of 9+ digits. Extracts the amount (`₹1,200`, `rs 500`, `12k`, or the first number) and a relative date (today, yesterday, day before yesterday, tomorrow). Builds the description by dropping the amount, date and filler words (spent, paid, for, on, a…).                                                                                                                                                        |
| 2. Spell-correct | `lib/ai/symspell.dart`                   | SymSpell, up to 2 edits (words under 4 letters are never changed; 4–5 letters allow 1 edit). Dictionary is `assets/dictionary.json` plus words from the example phrases. A protected list (emi, upi, kfc, hdfc, ola…) is never altered. The correction never replaces the user's words: it is only a second reading for the classifier, which keeps the typed word unless the corrected one is clearly closer. Words under 8 letters allow 1 edit. Saved descriptions are always what the user typed. Saved expenses can be edited (words, amount, category). |
| 3. Embed         | `lib/ai/embedder.dart`, `wordpiece.dart` | The description is tokenised (WordPiece) and run through MiniLM-L6 in ONNX Runtime (`flutter_onnxruntime`). The result is a 384-number meaning vector. Inference runs in the plugin's native side, so the UI isolate is not blocked.                                                                                                                                                                                                                                                                                                                          |
| 4. Match         | `lib/ai/classifier.dart`                 | The vector is compared (cosine similarity) with every example phrase. The category of the closest example wins. A best similarity below 0.45 gives Others.                                                                                                                                                                                                                                                                                                                                                                                                    |

There is no training. The model only converts text to vectors; the categories come from the example phrases in `assets/examples.json` (about 160 built-in phrases, including brands such as Swiggy, Zomato, Uber, Netflix, Apollo). The model has no knowledge of the categories themselves, so accuracy depends on how well the examples cover real spending.

### Learning from corrections

Choosing a different category, in the preview or on a saved entry, stores the phrase in the `examples` table and adds it to the classifier immediately. It applies from then on, including after restart. When a taught phrase has the same text as a built-in one, the taught category wins.

## 5. The model

- **Model:** `sentence-transformers/all-MiniLM-L6-v2`, INT8 build for arm64 (`onnx/model_qint8_arm64.onnx`, 23,026,053 bytes), plus `vocab.txt` (231,508 bytes).
- **Source:** downloaded over HTTPS from Hugging Face by `lib/ai/model_store.dart` into app support storage (`files/models/`). The download goes to a `.part` file and is renamed only when complete. The model's size and the vocabulary's line count are checked; there is no cryptographic hash.
- **After the first run** it works fully offline. If the download fails (offline, interrupted), a banner shows the error and a Retry button.
- **Cache:** embeddings of the example phrases are stored in `files/embeddings.json` (about 330 KB), so later launches skip re-embedding.

## 6. Data (SQLite, `money_manager.db`, version 3)

| Table          | Columns                                                                                                |
| -------------- | ------------------------------------------------------------------------------------------------------ |
| `categories`   | id, name (unique), icon, color_hex. Seeded with the 7 categories.                                      |
| `transactions` | id, amount, category_id, description, raw_input (exactly as typed), transaction_date. Indexed by date. |
| `examples`     | phrase (primary key, lower-case), category_id. The phrases the user taught.                            |
| `budgets`      | category_id (0 = overall), amount.                                                                     |
| `recurring`    | id, amount, category_id, description, day, last_added.                                                 |
| `settings`     | key, value: name, onboarded, model_consent.                                                            |

The month total is computed in SQL (`AppDatabase.monthTotal`).

## 7. Measured behaviour

Measured on one Android phone (arm64) in a debug build:

- Per entry, from typing to category: 26–44 ms.
- Launch with the model already downloaded: model ready in about 1.8 s.
- First run: download plus embedding finished in about a minute (from file timestamps, not a controlled measurement).
- Accuracy: a Python prototype using the same model with about 10 examples per category scored 18 of 22 on a hand-made list of held-out phrases (with spell-correction and a 0.45 cutoff). On-device accuracy has not been measured systematically; only a few entries ("tooth", "toothbrush") have been run so far.

## 8. Known limitations

- **Reminder, widget and dashboard are untested on a device so far** (as of this edit). The dashboard is covered by a widget test that renders both charts, applies filters and checks the empty state, but not by touch interaction. The widget cannot be checked by `flutter test`.
- **Android arm64 only.** The model file is the arm64 build; an x86 emulator will not run it. Web and iOS are not set up.
- **The first number in each entry is taken as the amount.** Several entries in one line work only when each part has its own words and amount (see 2a).
- **Questions use keyword rules**, so unusual phrasings are not understood and are treated as an entry without an amount. Comparisons and two categories at once are not supported.
- **One currency per install.** More > Currency picks INR, USD, EUR, GBP, AED, SGD, AUD, CAD or JPY (a new install starts with the phone's currency; existing ones stay INR). Only the symbol, digit grouping and chart units change; saved amounts are not converted, and entries cannot mix currencies. Typed amounts accept `₹ $ € £ ¥ S$ A$ C$`, `rs` and the currency codes in front (`usd 20`).
- **Weak spots of nearest-example matching.** It cannot reason about everyday items that no example resembles. A toothbrush went to Health & Medical because the closest phrase was "dentist". Fix by teaching it once or adding example phrases.
- **Delete has a short Undo.** Entries can be edited (words, amount, category). The Transactions list loads the latest 300 matching entries.
- **Depends on Hugging Face** being reachable on first launch. The files are pinned to a fixed commit, so they cannot change underneath the app.
- **Not backed up.** Android auto-backup is off so that money data never leaves the phone; a new phone starts empty.
- **Release signing** needs your own keystore (`android/key.properties`); until then release builds are signed with the debug key.

## 9. Not built (removed in the 0.2.0 rewrite; the dashboard, budgets, recurring expenses, custom categories, search and CSV export have since been added back)

System notifications for budgets (alerts show in the app only), spending forecasts, free-form Q&A with a language model (a simple keyword version exists, see 2c), JSON backup/restore (CSV export exists), and the on-device Qwen LLM. Earlier versions of this document specified them; the code is still in git at commit `2ce2dc1`, the last commit before the rewrite.

## 9a. More tab (added after 0.2.0)

Budgets (overall and per category, progress bar on Home), Recurring (monthly rules added automatically on their day, current month only), Categories (add or delete custom ones; the name is taught as a first example phrase), Export CSV (share sheet), plus a Transactions tab (full list, search, category filter). Home shows only the latest 5 with a View all button. Each category lists its example phrases and lets you add or remove your own words, so app or shop names can be mapped to a category.

## 10. Possible next steps

1. Broader example phrases per category, including everyday items and short category descriptions.
2. A small trained classifier on top of the same vectors, using the user's own corrections as labelled data.
3. An optional small LLM used only when the match is weak (below about 60% similarity).
4. A small on-device language model (for example Qwen3.5 0.8B) that turns an unusual question into a structured query, with the keyword rules kept as the first step.
5. A multilingual embedding model for Hindi and Hinglish entries.

## 11. Project layout and tests

- `lib/reminders.dart`, `lib/widget_sync.dart`, `android/app/src/main/kotlin/.../SpendWidgetProvider.kt` and its layout in `res/`: reminder and widget

- `lib/ai/`: `text.dart`, `ask.dart`, `symspell.dart`, `wordpiece.dart`, `embedder.dart`, `classifier.dart`, `model_store.dart`
- `lib/state/app_state.dart`: the single `ChangeNotifier` that ties it together
- `lib/data/app_database.dart`, `lib/models/models.dart`
- `lib/screens/home_screen.dart`, `lib/screens/dashboard_screen.dart`, `lib/dashboard/period.dart`: the two screens and the filter periods
- `assets/examples.json`, `assets/dictionary.json`
- Tests (`flutter test`, 46 passing; also `dashboard_test.dart`, `formatters_test.dart`, `ask_test.dart`, `screens_test.dart`): `text_test.dart` (payment-token stripping, amounts, dates, spelling), `classifier_test.dart` (nearest-example logic with a fake embedder, WordPiece), `database_test.dart` (categories, SQL month total, category change, taught phrases). The real ONNX model is not covered by tests; it only runs on a device.
- Debug logging goes through `lib/log.dart` and prints only in debug builds, so nothing the user types reaches the device log in release.

## 11. Look and feel (redesign)

Dark frosted-glass design based on a light reference proposed by friends: soft navy-to-plum background with faint colour glows, large translucent cards, light-weight amounts with muted decimals, two-tone headings, white selected pills, round glass buttons, floating round nav buttons. Screens: Home, Transactions, Analytics (donut + area line), More.

## 12. First run

Splash (animated mark, at least 1.4 s) -> onboarding: "What should we call you?" (skippable; used only for the Home greeting) and consent to the one-time 23 MB model download ("Download now" / "Not now"). Nothing is downloaded before consent. Declining keeps the app usable with every entry filed under Others, and Home offers the download later.

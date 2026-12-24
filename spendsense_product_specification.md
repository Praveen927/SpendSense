# SpendSense — Product Specification & Technical Architecture

> **Vision:** Understand your money without tracking every rupee manually.  
> **Tagline:** Private. Offline-first. Effortless.

---

## 1. Executive Summary

**SpendSense** is a privacy-first, offline-capable personal finance mobile application built with **Flutter**. It eliminates the friction of traditional form-based expense tracking by pairing **natural-language text input** with a **small, on-device Large Language Model (LLM)**. 

Users simply type everyday sentences like `"Spent ₹250 on lunch"` or `"Paid ₹1,200 for petrol"`. The on-device LLM converts the input into structured data, while deterministic application logic and **SQLite** handle all financial calculations, budgets, reporting, and notifications.

### Core Value Pillars
* **Zero-Friction Habit Building:** Replaces multi-field forms with single-line natural language.
* **100% Private & Offline-First:** All financial data and AI inference stay strictly on the user's device. No mandatory account creation or cloud sync required.
* **Zero Cloud AI Costs:** Running a quantized small LLM locally eliminates ongoing API inference bills, enabling sustainable unit economics.
* **Deterministic Accuracy:** The LLM *never* performs math or financial reasoning—it strictly handles parsing, categorization, and intent extraction.

---

## 2. Market Context & Differentiation

The offline AI expense-tracking space is already active, with existing competitors such as **Laki Money** and **aLike**. Simply having "offline AI" is no longer a standalone moat.

### How SpendSense Wins: Ease of Use & Retention
1. **Sub-3-Second Entry Loop:** Launch app $\rightarrow$ type/speak sentence $\rightarrow$ instant preview & auto-save with single-tap undo.
2. **Habit-First UX:** Designed around daily micro-interactions, streak-friendly check-ins, and calm, non-judgmental nudges rather than cluttered accounting dashboards.
3. **Predictable Corrections:** When the LLM guesses a category incorrectly, users can override it in one tap, and the app remembers that merchant/keyword locally via deterministic rules before calling the LLM next time.
4. **India-First Localization (and Extensible):** Native support for INR (`₹`), UPI-style phrasing, regional merchants, and common expense structures (EMIs, rent, recurring bills, fuel).

---

## 3. Core Features Breakdown

### 3.1 Natural-Language Expense Entry
Users add transactions via a chat-like or spotlight-style input bar.
* **Examples:**
  * `"Spent ₹250 on lunch."` $\rightarrow$ Amount: `250`, Category: `Food`, Description: `lunch`, Date: `Today`
  * `"Paid ₹1,200 for petrol yesterday."` $\rightarrow$ Amount: `1200`, Category: `Travel / Fuel`, Description: `petrol`, Date: `Yesterday`
  * `"Bought groceries for ₹850"` $\rightarrow$ Amount: `850`, Category: `Groceries`, Description: `groceries`, Date: `Today`
* **Multi-entry support (Future/Phase 2):** `"Coffee 120 and auto 80"` $\rightarrow$ Splits into two separate transactions.

### 3.2 Automatic Categorization
Out-of-the-box support for standard personal finance categories:
* Food & Dining
* Groceries
* Travel & Fuel
* Shopping
* Bills & Utilities
* Entertainment
* Health & Medical
* Subscriptions & EMIs
* Miscellaneous (with custom user categories supported)

### 3.3 Budget Management
* Set overall **monthly budgets** and **category-specific limits**.
* Real-time progress indicators calculated deterministically from SQLite totals.
* Soft thresholds (e.g., 75% warning, 90% alert, 100% exceeded).

### 3.4 Spending Insights & Visual Analytics
* Clean, glanceable charts (pie/donut for category breakdown, bar/line for daily & monthly trends).
* Top spending categories, average daily spend, and month-over-month comparisons.

### 3.5 Recurring Expenses
* Track predictable commitments such as rent, OTT subscriptions, gym memberships, and EMIs.
* Auto-prompt or auto-log recurring transactions on their due dates.

### 3.6 Smart Local Reminders
* Proactive notifications via `flutter_local_notifications`:
  * Upcoming recurring payment reminders (e.g., 2 days before due date).
  * Budget threshold alerts.
  * Gentle daily check-in nudges (configurable quiet hours).

### 3.7 Personal Finance Queries (Q&A)
* Users ask natural-language questions about their own data:
  * `"How much did I spend on food this month?"`
  * `"What was my biggest expense last week?"`
  * `"How much budget is left for shopping?"`
* **How it works:** The LLM extracts the *intent* and *parameters* (category, date range, metric), Dart code runs a parameterized SQLite query, and the app formats a clear human-readable answer.

### 3.8 Unusual Spending Alerts
* Statistical/rule-based anomaly detection (e.g., flagging a transaction that exceeds $2\times$ the rolling average for that category or a sudden spike in weekly spend).
* Purely deterministic math—zero LLM hallucination risk.

---

## 4. Hybrid AI Architecture (Local LLM + Deterministic Logic)

A key design principle of SpendSense is **strict separation of concerns**: the LLM acts strictly as a *Natural Language Interface*, while Dart + SQLite act as the *Source of Truth*.

### Responsibilities Matrix

| Task | Handled By | Responsibility |
| :--- | :--- | :--- |
| **Expense Extraction** | On-Device LLM | Identify amount, merchant/description, currency, and relative date expressions (`"yesterday"`, `"last Friday"`). |
| **Categorization** | Hybrid (Rule Cache $\rightarrow$ LLM) | Predict expense category based on description and user history. |
| **Intent Detection** | On-Device LLM | Classify input as `LOG_EXPENSE`, `QUERY_SPEND`, `SET_BUDGET`, or `UNKNOWN`. |
| **Normalization** | On-Device LLM | Output strict, schema-validated JSON from messy user text. |
| **Calculations & Math** | Deterministic (Dart/SQLite) | Sums, averages, remaining budgets, percentages, and anomaly thresholds. |
| **Storage & Queries** | Deterministic (SQLite) | ACID-compliant transaction persistence, indexing, and date-range aggregation. |
| **Notifications** | Deterministic (Local Notifications) | Scheduling and triggering alerts based on exact rules. |

### Sample LLM JSON Contract

**Input:** `"Paid ₹1,200 for petrol yesterday"`  
**LLM Structured Output:**
```json
{
  "intent": "LOG_EXPENSE",
  "amount": 1200,
  "currency": "INR",
  "category": "Travel",
  "description": "Petrol",
  "relative_date": "yesterday",
  "confidence": 0.96
}
```

**Input:** `"How much did I spend on food this month?"`  
**LLM Structured Output:**
```json
{
  "intent": "QUERY_SPEND",
  "category": "Food",
  "time_range": "current_month",
  "aggregation": "SUM"
}
```

---

## 5. Technology Stack

| Layer | Technology | Rationale |
| :--- | :--- | :--- |
| **Mobile Framework** | **Flutter** | Single codebase for Android/iOS, high-performance rendering, rich animation support for effortless UX. |
| **State Management** | **BLoC (`flutter_bloc`)** | Predictable, testable state transitions ideal for coordinating async LLM inference, DB writes, and UI updates. |
| **Local Database** | **SQLite (`sqflite` / `drift`)** | Lightweight, battle-tested, fast local aggregations, zero network dependency. |
| **On-Device AI** | **Quantized Small LLM** | Runs offline via `llama.cpp` / ONNX / MediaPipe bindings (e.g., 0.5B–1.5B parameter quantized model such as Q4_K_M). |
| **Notifications** | **Local Notifications** | Scheduled offline reminders without requiring push-notification servers or Firebase. |
| **Data Visualization** | **Flutter Charts (`fl_chart`)** | Customizable, interactive pie, bar, and line charts matching the minimalist UI. |

---

## 6. Database Schema (SQLite Blueprint)

A minimal, normalized schema to support all core features:

* **`transactions`**
  * `id` (INTEGER PK, AUTOINCREMENT)
  * `amount` (REAL, NOT NULL)
  * `category_id` (INTEGER FK)
  * `description` (TEXT)
  * `raw_input` (TEXT — original natural-language string)
  * `transaction_date` (TEXT — ISO 8601)
  * `created_at` (TEXT — ISO 8601)
  * `is_recurring` (INTEGER — boolean flag)

* **`categories`**
  * `id` (INTEGER PK)
  * `name` (TEXT, UNIQUE)
  * `icon` (TEXT)
  * `color_hex` (TEXT)

* **`budgets`**
  * `id` (INTEGER PK)
  * `category_id` (INTEGER FK, NULL for overall monthly budget)
  * `monthly_limit` (REAL)
  * `month_year` (TEXT — e.g., `2026-12`)

* **`recurring_rules`**
  * `id` (INTEGER PK)
  * `title` (TEXT)
  * `amount` (REAL)
  * `category_id` (INTEGER FK)
  * `frequency` (TEXT — `monthly`, `weekly`, `yearly`)
  * `next_due_date` (TEXT)

* **`keyword_rules`** *(Fast-path deterministic cache)*
  * `keyword` (TEXT PK)
  * `category_id` (INTEGER FK)
  * `usage_count` (INTEGER)

---

## 7. Key Technical Risks & Mitigations

| Risk | Impact | Mitigation |
| :--- | :--- | :--- |
| **LLM App Size & Download** | High initial download size may deter users. | Keep base app lightweight; download quantized model weights on first launch or use platform-native runtime where available. |
| **Inference Latency on Low-End Devices** | Slow parsing breaks the "effortless" promise. | Use a **Regex/Rule Fast-Path** for simple inputs (`"lunch 250"`) and user keyword cache; invoke the LLM only when input is ambiguous or conversational. |
| **Malformed JSON Output** | Crashes or failed expense saves. | Enforce grammar-constrained decoding / JSON schema validation + graceful fallback to a quick-edit bottom sheet. |
| **Data Loss (Offline-Only)** | Users lose history if they switch phones. | Offer encrypted local **Export/Import** (JSON/CSV backup) that users can save manually to Google Drive/iCloud/local storage. |

---

## 8. Phased Roadmap

### Phase 1: MVP (Habit & Core Loop)
* Natural-language expense entry with hybrid rule + local LLM parser.
* SQLite transaction ledger with category management.
* Basic monthly & category-wise budgets.
* Simple spending overview charts.
* CSV/JSON manual backup export.

### Phase 2: Intelligence & Retention
* Personal finance Q&A (`"How much did I spend on..."`).
* Recurring expenses (rent, EMIs, subscriptions) + smart local reminders.
* Unusual spending alerts (statistical deviation detection).
* One-tap category correction that trains the local keyword cache.

### Phase 3: Polish & Delight
* Home screen quick-entry widget (Android/iOS).
* Voice-to-text offline input feeding directly into the parser.
* Multi-transaction parsing from a single sentence.
* Custom themes and dark mode refinements.

---

## 9. Success Metrics (North Star & Retention)

Since SpendSense is privacy-first and offline, metrics can be evaluated via local usability testing or opt-in anonymous telemetry:
* **Time-to-Log (TTL):** Target **< 3 seconds** from opening the app to saving an expense.
* **Habit Retention (D7 / D30):** Percentage of users still logging at least 3 expenses/week.
* **Auto-Categorization Accuracy:** Percentage of transactions saved without manual category override (target **> 90%** after 2 weeks of keyword caching).
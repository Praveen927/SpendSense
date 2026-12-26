# SpendSense

Tiny offline expense tracker (Flutter, Android). Type "dentist 4000"; it is filed under a category using a small on-device embedding model. Currency is Indian rupees. Money data never leaves the phone.

## Commands

```bash
flutter pub get
flutter run                # Android device (the model is arm64-only)
flutter test               # test/text_test.dart, classifier_test.dart, database_test.dart
flutter analyze
```

## How it works

`AppState.preview(text)` in `lib/state/app_state.dart`:
1. `lib/ai/text.dart`: strip UPI/gpay/txn tokens, extract amount, date, description.
2. `lib/ai/symspell.dart`: spell-correct to a preview string (`assets/dictionary.json` + words from the examples). Raw input is stored untouched.
3. `lib/ai/classifier.dart`: embed the description with MiniLM-L6 (`embedder.dart`, ONNX Runtime via `flutter_onnxruntime`) and take the category of the nearest example phrase. Similarity below 0.45 means `Others`.

There is no training. Categories are defined by example phrases in `assets/examples.json`. A one-tap category fix stores the phrase in the `examples` table and adds it to the classifier, so it learns the user's wording.

## Model

`lib/ai/model_store.dart` downloads `model_qint8_arm64.onnx` (~23 MB, size-checked) and `vocab.txt` from Hugging Face on first launch into app support storage, then works offline. Embeddings of the examples are cached in `embeddings.json` there.

## Rules to keep

- The model only picks a category. Totals come from SQL in `AppDatabase`.
- Never block the UI: embedding runs in the ONNX plugin's native side; keep calls async.
- The UI must stay usable while the model is downloading (category falls back to `Others`).
- Tests use a fake `Embedder` and `sqflite_common_ffi` with their own temp database folder (test files run in parallel).
- Run `flutter test` after changing parsing, classifier or the database.

# Money Manager

A tiny offline expense tracker for Android. Type `dentist 4000` or `swigy 250`; Money Manager fixes the spelling, finds the amount and files the expense under a category. Your data never leaves the phone.

- **Smart entry:** payment tokens (UPI, GPay…) and transaction ids are ignored, typos are corrected, and a small on-device model (MiniLM, 23 MB, downloaded once) picks the category. It learns from your corrections.
- **Dashboard:** donut and bar charts with period and category filters. Touch a slice or bar for the exact amount.
- **Daily reminder:** one notification at 8 PM to check your spending and add entries.
- **Home-screen widget:** today's and this month's spending. Tap it to add an expense.

See [money_manager_product_specification.md](money_manager_product_specification.md) for how it works and [CLAUDE.md](CLAUDE.md) for the code layout.

## Run

```bash
flutter pub get
flutter run          # a physical arm64 Android phone (the model is arm64-only)
flutter test
flutter analyze
```

The first launch needs internet to download the model from Hugging Face; after that everything works offline.

## Release build

```bash
flutter build apk --release        # or: flutter build appbundle
```

Create `android/key.properties` (git-ignored) to sign with your own key; without it the build is signed with the debug key and cannot be published:

```properties
storeFile=/absolute/path/to/upload.jks
storePassword=...
keyAlias=...
keyPassword=...
```

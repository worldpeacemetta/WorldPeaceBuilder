# Mobile localization

À Table uses Flutter `gen_l10n` with English and French ARB catalogs in
`lib/l10n/`. `settings.language` controls `MaterialApp.locale`; Flutter Material,
Cupertino and Widgets delegates follow the same selection. No global `Intl`
locale is changed. Dialogs and screens obtain messages from `context.l10n`.

## Updating translations

1. Add complete messages to `app_en.arb` and `app_fr.arb`. Use ICU plurals for
   counts and placeholders for variable values. Keep model IDs, storage keys,
   route names and API fields independent from translated labels.
2. Run `flutter gen-l10n`. The generated Dart files are ignored; `flutter pub get`
   also generates them for a fresh checkout. Do not edit generated code.
3. Use generated getters/methods through `context.l10n`. `localizedLabel` is a
   compatibility adapter for application-owned static descriptors (badges,
   categories, mode labels and meal inspirations). Add a mapping when adding one
   of those descriptors. Never send arbitrary user names through this adapter.
4. Format displayed dates and numbers through the context helpers. ISO dates and
   persisted numbers remain locale independent. Use `parseDecimal` for numeric
   inputs; it accepts either decimal separator, removes space grouping and
   rejects invalid or non-finite numbers. Input formatting disables grouping.

## Existing data

`food_localization.dart` adapts unchanged starter-food names only when the food
ID appears in the account's existing `defaultFoodIds`. It accepts either canonical
English or French names, follows language switches and leaves customized names,
recipes, brands and instructions untouched. The database is not rewritten.
Accounts without seed IDs retain their names because there is no reliable way to
distinguish a seed from an identically named personal food. The weekly report
carries the top food's ID for the same safe adaptation.

Open Food Facts prefers `product_name_fr` in French and falls back to the product
name if no French name is available. Third-party product names are data, not UI
messages; untranslated catalog records are not automatically rewritten.

## Android

The biometric MethodChannel receives the localized title and cancellation label
from Flutter, so the app preference works even when Android is in another
language. Android English/French resources provide native fallbacks. Other
Android-owned interfaces, such as system permissions and the photo picker,
continue to follow the device's language.

## Verification

Use Flutter 3.41.9 and the delivery instructions in `RELEASING.md`:

```sh
flutter pub get --enforce-lockfile
flutter test --no-pub
flutter analyze --no-pub
```

`french_localization_test.dart` checks catalog parity, plurals, decimal input,
live language switching in the actual app, Material localization, existing seed
names, custom-name preservation, French barcode names, persisted weight input,
the language/goal selectors, and food/recipe forms. It renders ten screens at
360 and 430 logical pixels in both themes and checks layout exceptions and
English UI leftovers. Review captures are written under `build/french-review/`.
`biometric_lock_test.dart` also verifies the French arguments sent to Android.

The existing English tests remain part of the full suite. Analysis diagnostics
must be compared with the pre-change baseline; the project already has lint
findings unrelated to localization. Compile the Kotlin and Android resources
before private release, and perform a final check on the signed build and a real
device through the private distribution process. Do not change the public update
announcement until that release is downloadable.

# Contributing

Thank you for helping. The most useful thing you can bring is **how your bank writes its messages**.

## Never share a real message

Change it first, in issues, pull requests and tests alike:

| Replace | With |
|---|---|
| Names | `Example Person` |
| Account numbers | `1****0001` |
| Phone numbers | `251900000001` |
| Amounts and balances | Numbers you make up that still add up |
| References and links | `EXA0000001` |
| Dates and times | Another date in the same format |

Keep the wording, spacing, punctuation and line breaks exactly as they are. That is what the app reads.

## Set up

You need Flutter 3.38.10 (see `.fvmrc`), Android SDK 36 and JDK 17 or 21.

```sh
flutter pub get
flutter run
```

## Before a pull request

```sh
dart format lib test tool
flutter analyze
flutter test
```

- For anything about reading or money, write the failing test first.
- Every text goes in `lib/ui/l10n.dart`, in English and Amharic. Say so if you are unsure of the Amharic.
- Add no package that needs the internet. The app has no internet permission, and it stays that way.
- Keep a pull request to one thing, with a title like `fix(banks): read Dashen card payments`.

## Add or fix a bank

[docs/BANKS.md](docs/BANKS.md) has the steps. Start from an example in `test/banks_test.dart`.

## Save pictures of the screens

```sh
SHOTS=build/shots flutter test test/screens_test.dart
```

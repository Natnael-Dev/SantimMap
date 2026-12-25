# Architecture

A Flutter app with a thin Kotlin layer for what only Android can do. The main packages are `sqflite` for storage and `cryptography` for backups.

```
lib/
  main.dart             start-up, and the two entry points that run with no screen
  core/                 no screens in here
    sms_parser.dart     one message in, one result out
    ledger.dart         the database: payments, accounts, checks, loans
    store.dart          the app's state and rules, over the ledger
    money.dart          amounts as whole santim
    calendar.dart       weeks, months and the Ethiopian calendar
    backup.dart         the encrypted backup file
    native.dart         calls to the Kotlin side
    version.dart        this version, and the page that checks for a newer one
  ui/
    kit.dart            colours, type and shared parts
    l10n.dart           every word, in English and Amharic
    bank_card.dart, tx_sheet.dart, lock.dart, shell.dart, notices.dart
    pages/              one file for each page
android/app/src/main/kotlin/app/santimmap/
  SmsReceiver.kt        a message arrived: plan a read
  Daily.kt              the daily message at 18:00
  BalanceWidget.kt      today's in and out on the home screen
  Shared.kt, MainActivity.kt
site/                   the web page that compares versions
```

## From a message to a payment

```mermaid
flowchart LR
  A[Phone inbox] --> B{Known sender?}
  B -- no --> X[Not read]
  B -- yes --> C[Parser]
  C -- code, advert, airtime --> I[Ignored]
  C -- clear --> P[Payment]
  C -- unclear --> Q[Asks you]
  P --> L[(Ledger)]
  Q --> L
  L --> S[Store] --> U[Screens, widget, notices]
```

1. The inbox is the source. The receiver only wakes a read, so a message missed while the phone was off is found later.
2. The sender must match a bank's name exactly. "CBE-WIN" is not CBE.
3. The parser returns `Ignored`, `Unclear` or `Payment`. It never guesses a direction.
4. The ledger refuses the same message or the same bank reference twice.

## Rules that must not break

| Rule | Why |
|---|---|
| Money is whole santim, never floating point | 0.1 + 0.2 must be 0.3 |
| The message must say if money came in or went out | A guess can turn spending into income |
| An unclear message goes to the person | A wrong amount must never be silent |
| The same messages, in any order, give the same ledger | Reading again must be safe |
| Your corrections are kept apart from what was read | Reading again must not undo them |
| No internet permission | The promise in [PRIVACY.md](PRIVACY.md) |
| Message text is never logged | Same |

## A new release

1. Raise the version in `pubspec.yaml` and `lib/core/version.dart`, and add it to the changelog.
2. Build with `flutter build apk`, which also passes the new version number to Android, and sign with the same key as before. A different key cannot update an installed app.
3. Publish a GitHub release named `v1.2.3` with files that end in `-arm64.apk` and `-arm32.apk`. The version page reads those names.

## Known limits

- Only CBE, Telebirr and Awash were checked against real messages. See [BANKS.md](BANKS.md).
- The Amharic text needs a native speaker's review.
- The home-screen widget, and phones that stop background apps, need more testing on real devices.
- Android 15 and later may ask for "Allow restricted settings" before an app installed from a file can read SMS.

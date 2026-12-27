# Architecture

A Flutter app with a thin Kotlin layer for what only Android can do. The main packages are `sqflite` for storage and `cryptography` for backups.

```
lib/
  main.dart             start-up, and the two entry points that run with no screen
  core/                 no screens in here
    sms_parser.dart     one message in, one result out
    ledger.dart         the database: payments, accounts, checks, loans
    reconcile.dart      payments against the bank's balances: order, gaps, own transfers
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
  DailyTime.kt          when the daily message is due; tested without a phone
  Daily.kt              the daily message at 21:30
  BalanceWidget.kt      today's in and out on the home screen
  Shared.kt, MainActivity.kt
site/                   the web page that compares versions
tool/
  release.dart          builds and checks the release files
  device/journey.py     drives the release app on an emulator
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
4. The ledger refuses the same message or the same bank reference twice. When the same words come again within ten minutes, the bank's balance decides if it is a second payment. If the balance cannot tell, the app asks.
5. Balances follow the order the bank's own figures fit best, because the network can deliver messages in the wrong order.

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

1. Raise the version in `pubspec.yaml` and `lib/core/version.dart`, add it to the changelog and write `docs/releases/<version>.md`.
2. On the computer that has the signing key, run `dart run tool/release.dart`. It runs every check, builds one file for each kind of phone and stops if the key is not the one that signed 1.1.0. A different key cannot update an installed app.
3. Try the arm64 file on a phone that has the last version, then run the `gh release create` line the tool prints. The version page reads the names of the files.

Do not release the file that `flutter build apk` makes without `--split-per-abi`. Its version number is lower than the ones people have, so Android refuses it.

## Changing the tables

Change `_schema`, raise `ledgerVersion` and add the step to `ledgerSteps`, all in `ledger.dart`. The file is copied first and all steps run in one transaction, so a step that fails leaves the old ledger as it was. Add a test like those in `test/storage_test.dart`.

## When the database is damaged

Android deletes a damaged database when it is opened for writing. So `Ledger.open` first reads and checks the file. A damaged one is renamed to `santimmap.db.damaged`, every row that can still be read moves to a new file, and the phone's inbox fills the last three months. Work in the background never repairs; it leaves that to the open app. Damage that happens while the database is open is outside our control.

## Known limits

- Only CBE, Telebirr and Awash were checked here against real messages. Nine more follow real wordings that others published. See [BANKS.md](BANKS.md).
- The Amharic text needs a native speaker's review.
- Android may still hold the daily message back on phones that stop background apps to save the battery. Then it comes when the phone lets the app run, if that is before midnight.
- The home-screen widget, and phones that stop background apps, need more testing on real devices.
- Android 15 and later may ask for "Allow restricted settings" before an app installed from a file can read SMS.

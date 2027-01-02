# Testing

| What | How | Where it runs |
|---|---|---|
| Format, analysis | `dart format --set-exit-if-changed lib test tool`, `flutter analyze` | Your computer, CI |
| Reading messages | `test/sms_parser_test.dart`, `test/banks_test.dart`, `test/reading_test.dart` | Your computer, CI |
| Ledger: doubles, order, balances | `test/ledger_test.dart`, `test/integrity_test.dart` | Your computer, CI |
| Storage: new tables, damage, backup, 10,000 payments | `test/storage_test.dart` | Your computer, CI |
| Hidden amounts, on every page | `test/visibility_test.dart` | Your computer, CI |
| Screens, lock, notifications | `test/screens_test.dart` | Your computer, CI |
| Time of the daily message | `cd android && ./gradlew :app:testReleaseUnitTest` | CI |
| The release app on Android 10 and 15 | `tool/device/journey.py` | CI, emulators |

All Dart tests also run in the time zones of Ethiopia and New York.

The journey installs 1.1.0, reads a message, updates to the new version, hides amounts, waits for the message at 21:30, sends a payment while the app is closed, restarts the phone, lets it miss an evening and damages the database. After the restart the app is put in Android's group for rarely used apps, the strictest one for an app that was opened. Its pictures are kept with each run.

## Which messages are real

`test/fixtures.dart` holds three layouts taken from real messages (CBE, Telebirr, Awash), with every name, number and amount changed. `test/published_test.dart` holds wordings that other projects published as real, again with every detail changed. All other messages in the tests follow known wordings or are invented. They prove the rules, not the bank. [BANKS.md](BANKS.md) says which bank is which.

## Before a release, on a real phone

An emulator does not show how a phone maker's battery saver behaves. Try these with the signed arm64 file:

- [ ] Install over the last version. Payments, limits and settings are still there.
- [ ] A real bank message shows up, with the app open and with it closed.
- [ ] The daily message comes at 21:30 with the screen off, once, also on the second day.
- [ ] After a restart in the afternoon it still comes.
- [ ] The widget shows today, hides with the eye, and is empty the next morning.
- [ ] Fingerprint lock, and coming back from the file picker.
- [ ] Save a backup and restore it.
- [ ] The icon in the launcher, as a themed icon, and in the status bar.
- [ ] The largest text size, in Amharic, with TalkBack.

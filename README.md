# SantimMap

A private, simple money app for Ethiopia. It reads payment messages from 32 Ethiopian banks and wallets ([list](docs/BANKS.md)) on the phone and turns them into receipts, balances and a monthly budget. It has no internet permission and no account.

In development; not released. Android 8.0 or later.

- [Privacy and security](docs/PRIVACY.md)

## Build

Flutter 3.38.10, Android SDK 36, JDK 17 or later.

```
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

A release build is signed with the key named in `android/key.properties` (`storeFile`, `storePassword`, `keyAlias`, `keyPassword`). That file and the key are never committed. Updates only install over a build signed with the same key.

Set `SHOTS=<folder>` when running `test/screens_test.dart` to save a picture of every screen.

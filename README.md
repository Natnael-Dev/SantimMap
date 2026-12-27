<p align="center">
  <img src="docs/images/cover.png" alt="SantimMap: 24,500 birr came in. 11,038 birr went out. Your bank messages, read on your phone. Nothing leaves it." width="100%">
</p>

<p align="center">
  <a href="https://github.com/Natnael-Dev/SantimMap/actions/workflows/check.yml"><img src="https://github.com/Natnael-Dev/SantimMap/actions/workflows/check.yml/badge.svg" alt="Check status"></a>
  <img src="https://img.shields.io/badge/Android-8.0%2B-17693F" alt="Android 8.0 or later">
  <img src="https://img.shields.io/badge/internet%20permission-none-17693F" alt="No internet permission">
  <a href="LICENSE.md"><img src="https://img.shields.io/badge/licence-MIT-17181C" alt="MIT licence"></a>
</p>

**SantimMap** is a private money app for Ethiopia. Your bank already sends you a message for every payment. SantimMap reads those messages on your phone and tells you, in plain words, what came in, what went out and what you can still spend.

No account. No internet permission. No adverts. English and አማርኛ.

## What it does

<table>
  <tr>
    <td width="33%"><img src="docs/images/home.png" alt="Home: a card that says what came in and what went out today"></td>
    <td width="33%"><img src="docs/images/payment.png" alt="A payment with its charge, VAT, total and the bank message it came from"></td>
    <td width="33%"><img src="docs/images/where-it-went.png" alt="Where it went: in, out and spending by category for a month"></td>
  </tr>
  <tr>
    <td valign="top"><b>In and out, in words.</b> The card never shows how much money you have.</td>
    <td valign="top"><b>Every charge.</b> Service charge, VAT and disaster recovery, next to the message they came from.</td>
    <td valign="top"><b>Where it went.</b> By week or month. Moves between your own accounts are not counted.</td>
  </tr>
  <tr>
    <td><img src="docs/images/sort.png" alt="Sorting a payment into a category with one tap"></td>
    <td><img src="docs/images/dark.png" alt="Home in the dark theme"></td>
    <td><img src="docs/images/amharic.png" alt="Home in Amharic"></td>
  </tr>
  <tr>
    <td valign="top"><b>One tap to sort.</b> Tick "Always" and it is done for next time too.</td>
    <td valign="top"><b>Dark theme,</b> large text and hidden amounts.</td>
    <td valign="top"><b>In Amharic,</b> with the Ethiopian calendar.</td>
  </tr>
</table>

Also: a monthly budget with alerts, cash and loans by hand, one daily message at 21:30 with only what you spent, eyes that hide a week, a month or one account, a home-screen widget, an app lock and an encrypted backup.

<sub>Pictures are from the real app with invented payments.</sub>

## Your data stays with you

- The app **cannot** go online. Android's internet permission is removed from the build, and you can check that yourself in [the manifest](android/app/src/main/AndroidManifest.xml).
- It reads messages only from the bank senders you choose, and never writes them to a log.
- There is no server, so nobody else gets a copy.

More in [Privacy and security](docs/PRIVACY.md). Where the project stands: [State](docs/STATE.md).

## Banks

32 banks and wallets, among them CBE, Telebirr, Awash, Abyssinia, Dashen, M-PESA, CBE Birr, Zemen, Hibret and Nib. [See the full list](docs/BANKS.md).

> [!IMPORTANT]
> Only **CBE, Telebirr and Awash** have been checked against real messages. For nine more, we used real wordings that others published. The rest still need proof. When a message is unclear, the app asks you. [Help check your bank](CONTRIBUTING.md).

## Install

1. Open the [latest release](https://github.com/Natnael-Dev/SantimMap/releases/latest) on your phone and download the file that ends in `arm64.apk`. If your phone says it is not compatible, take `arm32.apk`.
2. Open the file. Android asks you to allow installs from your browser: allow it for this once.
3. Open SantimMap and tap **Read my bank messages**. On Android 15 or later you may first need to open the phone's settings for SantimMap, tap the three dots and choose **Allow restricted settings**.

**Updates.** Once a month SantimMap asks if you want to look for a new version, and Settings has **Check for a new version**. Your browser does the checking, because the app cannot go online. Install a new version over the old one and your data stays. To hear about updates on the day, add `https://github.com/Natnael-Dev/SantimMap` to [Obtainium](https://github.com/ImranR98/Obtainium), or choose Watch, Custom, Releases on this page.

### Build it yourself

You need [Flutter](https://docs.flutter.dev/get-started/install) 3.38.10, Android SDK 36 and JDK 17 or 21.

```sh
git clone https://github.com/Natnael-Dev/SantimMap.git
cd SantimMap
flutter pub get
flutter run
```

To build a release, sign it with your own key, as [Flutter's guide](https://docs.flutter.dev/deployment/android#sign-the-app) shows. Never commit the key or its password.

## For developers

| | |
|---|---|
| [Architecture](docs/ARCHITECTURE.md) | How a message becomes a payment, and the rules that must not break |
| [Contributing](CONTRIBUTING.md) | Set up, checks, and how to share a bank message safely |
| [Banks](docs/BANKS.md) | What is supported and how to add one |
| [Security](SECURITY.md) | How to report a problem in private |
| [Changelog](CHANGELOG.md) | What changed |

## Licence

[MIT](LICENSE.md).

Bank names and logos belong to their banks and are not covered by the licence. SantimMap is not connected to any bank. See [NOTICE.md](NOTICE.md).

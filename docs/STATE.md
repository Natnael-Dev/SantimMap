# State

Where the project stands. Updated 2 January 2027.

| | |
|---|---|
| Newest release for everyone | [1.1.0](https://github.com/Natnael-Dev/SantimMap/releases/tag/v1.1.0) |
| Version in the code | 1.3.1, number 5. Not released |
| 1.2.0 | A draft on GitHub, never published. Everything in it is also in 1.3.1 |
| What stops the release | The key that signed 1.1.0 is only on the owner's computer |
| Tables | Version 1, the same as in 1.1.0 |
| Internet permission | None |

## To release 1.3.1

On the computer that has the key, with `android/key.properties` in place:

1. Go through the [list for a real phone](TESTING.md#before-a-release-on-a-real-phone).
2. `dart run tool/release.dart`. It checks the code, builds both files and compares their key with the one of 1.1.0. It stops if anything differs, and publishes nothing.
3. Run the `gh release create` command that it prints.

A file signed with another key cannot be installed over 1.1.0. People would have to delete the app and their data. So nobody should release without that key.

## Known limits

- Payments that 1.3.0 or earlier saved wrong, such as a doubled fee, stay wrong until the person corrects them.
- 20 of 32 banks were never compared with a real message. For 9 more, only wordings published by others were used. [BANKS.md](BANKS.md) has the list.
- 1.3.0 has run on emulators (Android 10 and 15), not on a real phone.
- The Amharic was not read by a language expert.
- "Check for a new version" opens a page that exists only after GitHub Pages is turned on.
- Phones that stop background apps can delay the daily message or drop it.
- If a payment has no message and a later payment came within two minutes, the balances can fit two orders. The app then picks the one without a gap until the next message comes.

More in the [roadmap](ROADMAP.md). How it got here: [progress](PROGRESS.md).

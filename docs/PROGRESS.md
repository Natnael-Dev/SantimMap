# Progress

What was done for 1.3.0, how it was proved, and what two independent audits found.

## Proved wrong first, then fixed

Each of these had a test that failed on the old code before the fix.

| Fault in the old code | Now |
|---|---|
| Two real payments with the same words were taken for one | The reference or the balance settles it, otherwise the app asks |
| Messages in the wrong order left a balance of 90 instead of 80, and false gaps | The bank's own balances decide the order |
| Cash put in with an M-PESA agent was counted as income | A move, and the app asks |
| A movement on an account with a name instead of a number was passed over | Asked about |
| A damaged setting stopped the app from opening | It falls back to the usual value |
| "Read older messages" was skipped while a short read ran | It waits, then reads everything |

The tests: `test/integrity_test.dart`. Everything else that changed is in the [changelog](../CHANGELOG.md).

## The audits

Two reviewers looked at the finished work without seeing the notes or the conclusions of the author. One took money, storage and Android. The other took privacy, screens and words. Neither found a critical fault. They found four serious ones, all in new or changed code, and one page that was unreadable with large text.

### Money, storage, Android

| Finding | Result |
|---|---|
| High. A write that was cut off, together with a bad page, lost everything | Fixed. Mended in a copy. Test: 401 of 401 payments kept |
| High. Work in the background could empty a damaged database | Fixed. Never opened for writing in place. Tested with a stand-in for Android that deletes damaged files |
| High. A repair that was cut off lost the data | Fixed. The new file is finished before the old one moves. Tested at both points |
| High. A missing payment was explained away by moving the newest message | Fixed. Test with and without times in the messages |
| Medium. Reading until after midnight gave the wrong day's message | Fixed, tested |
| Medium. The release tool took a lower version number | Fixed. It compares with every tag |
| Medium. The check for network permissions in CI could not fail | Fixed |
| Medium. A part of the app that Android stopped could leave the database busy | Fixed. It is no longer cut off, and what an ended one left open is undone. The undo is tested, the Android side is not |
| Medium. A payment that mentions a gift of airtime was passed over | Fixed. Asked about |
| Low. Other wordings of an agent's cash, and requests for money, read as income | Fixed, tested with invented wordings |
| Medium. A daily message that Android blocked counted as told | Fixed, tested on the Dart side |
| Low. Android 12 drops exact alarms without a word | Fixed. Planned again with every message. By reading only |
| Low. The lock trusted the phone's clock | Fixed. It also counts by itself |

### Privacy, screens, words

| Finding | Result |
|---|---|
| High. "Where it went" was unreadable on a small phone with large text | Fixed. Every page is now tested that way, which also found the same fault on People |
| Medium. Hidden amounts showed through the order of people, filled boxes, the other half of a transfer, and "All" | Fixed, tested |
| Medium. The eye on a card could change the month or drop a choice | Fixed, tested |
| Medium. Week and month did not say why they were hidden | Fixed |
| Medium. Amounts broke in two with large text | Fixed |
| Medium. Date and time boxes were in English and Gregorian | Dates: our own picker, tested. Times: translated |
| Medium. An Amharic warning could be read as "do not turn the app off" | Reworded. Still needs a native speaker |
| Low. Small buttons, small words on cards, the wrong year, other doubtful words, old pictures | Fixed |
| Low. A hidden budget still sent a message at 80% | It sends none |
| Low. Messages stayed on the screen after hiding | Taken away |

## Found by the test on phones

- Android 10 held a missed daily message back, because a rarely opened app gets one alarm in an hour. The app now sends it as soon as the phone tells it about the restart.

## Not proved

- Nothing here ran on a real phone.
- The messages in the tests are invented, except for three layouts.
- `tool/release.dart` was only seen to stop without the key. It has never made a release.

# Decisions

Why things are as they are. Newest first. Add a line when you change one.

## 1.3.1

**A card purchase counts only beside proof.** Adverts use the same words, so a balance, a card number, a reference or "approved" must be there too. A date alone is asked about, because adverts name dates. A purchase in another currency is asked about.

**The first message of an account may move only within two minutes.** No earlier balance says where the account started, so a missing payment and a swapped order look alike.

**A message that fits a payment added by hand is asked about.** Same account, direction and amount within two days, or anywhere inside a gap that was filled by hand. Nothing is added or removed until the person answers. One entry answers for one message. An entry on the cash account is compared only when older messages are read again: the Add page offers cash first, so a payment the app had missed may be there.

**The written time settles two payments that cancel out only when they arrived within two minutes.** Banks write wrong times, and hours apart the arrival is the better witness. In a simulation with one message missing and amounts from 1 to 500 birr, 2 of 6,000 real gaps were explained away, and wrong gaps in swapped messages fell from 2,024 to 283.

**Saved payments are not read again.** Better rules would change the person's own history in silence. Wrong ones from older versions have to be corrected by hand.

## 1.3.0

**The daily message holds one figure.** Today's spending in Ethiopia, nothing else. The time is 21:30 Ethiopian time wherever the phone is. It can still be changed in Settings, because a person who works at night may need that. If a message is missed, it comes the same evening or not at all: yesterday's figure under today's name would be wrong.

**Exact alarms.** Android 13 and later give `USE_EXACT_ALARM` to the app at install. Google Play allows it only for alarm and calendar apps, so a version for the Play Store would have to ask the person instead. On Android 12 the person can take the right away. Then the app falls back to an alarm that Android may delay, and Settings says so. No Android app can promise the minute on phones that stop background apps.

**After a restart the message does not wait for an alarm.** Android 9 to 11 allow a rarely opened app one alarm in an hour. The test on Android 10 showed that a message planned for a minute later could come an hour later. So the app sends what is due as soon as Android tells it about the restart.

**The same words twice.** The network sometimes delivers a message twice, and people sometimes pay the same shop the same amount twice. A bank reference or the bank's balance settles it. If neither can, the app asks. It never drops a payment in silence, and never adds one on a guess.

**Cash given to an M-PESA agent** raises the balance but is most likely the person's own cash, so it counts as a move, not as income, and the app asks. Deposits stored by older versions are not changed in silence.

**A sum with a hidden account in it is hidden.** Taking the account out of the sum would show a wrong total. Showing the sum would give the hidden amount away to anyone who can subtract.

**An eye is only about its own thing.** The eye on a card never changes the week or the month, and the other way round. When something else hides the amount, the words beside it say what.

**A transfer with a hidden side is not asked about.** Both sides are equal, so the side that shows would tell the hidden one. The question comes back when the account is shown.

**The newest message is not moved in the order without a reason.** A missing payment and a swapped order can fit the same balances. A gap that is shown can be checked by the person. One that is explained away cannot.

**A damaged database is never opened for writing in place,** because Android deletes it then. It is mended or read in a copy, the new one is built beside it, and only then do they change places.

**The app's own date picker.** Android's knows neither the Ethiopian calendar nor our words. A small one of our own needed no new package.

**The switch for all accounts is separate** from the choice for each account, so switching it back gives every choice back. While it is on, one account's eye cannot open it and says why.

**The database is not encrypted by the app.** Android keeps it apart from other apps and encrypts the phone. The same messages lie unencrypted in the phone's inbox, so a second layer adds little, while a lost key would lose everything. It would also need a large native library.

**Backups cannot be opened by older versions.** The key now takes 600,000 rounds, which is the present advice for PBKDF2 with SHA-256. Older backups still open.

**The table version stays 1.** Nothing in the tables had to change. The way to change them is ready and tested.

**Names of the pages stay:** Home, Activity, Budget, Add. They are plain words that people know.

**Release files are built where the key is.** The key that signed 1.1.0 is only on the owner's computer. It is not copied to GitHub, and no other key is ever used for a release. CI uses a key it throws away.

### The icon

![Seven icons at launcher sizes](images/icons.png)

| Idea | Verdict |
|---|---|
| **C. Two ways (chosen)** | An S for Santim made of one arrow out and one arrow in, which is what the app shows. Clear at 24 pixels, in one colour and in every mask |
| Before: slip in a printer | Five colours and small parts that blur below 48 pixels |
| A. Folded slip | Pretty and closest to the name, but reads as a maps app |
| B. Coin pin | Strong shape, but says "places", not money |
| D. Contour coin | Lost on dark wallpaper, busy when small |
| E. Slip that speaks | Reads as a messaging app |
| F. Two bars | Reads as a settings switch |

Ink and green on the app's own yellow. Red for "out" was tried too: red, yellow and green together look like a flag.

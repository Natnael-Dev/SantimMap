# Changelog

## 1.3.1 (unreleased)

Fixed
- A shop such as "Coffee 250" is no longer read as a fee of 250, which counted the payment twice.
- Money sent from a bank to Telebirr is money out, also when the message says that the wallet "has been credited". If it does not say whose money it was, the app asks.
- Card payments ("purchase of", "your card was used for") are read. Before, they were passed over.
- A warning such as "Never share your OTP" no longer hides a card payment.
- Advice at the end, such as "If you are unable to open the link", no longer makes a good payment look failed.
- The first messages of an account can arrive in the wrong order too. Two payments that cancel out now follow the times written in them.

Changed
- After the update the app looks once more at messages it had passed over. Payments that are already saved stay as they are. If a message fits a payment you added by hand, the app asks first.

## 1.3.0 (unreleased)

New
- The daily message comes at 21:30 Ethiopian time and says only what you spent today. It comes once a day, also after a restart or a missed evening. Settings tells you if Android may send it late.
- An eye on the week, on the month and on each account. A switch hides all accounts at once and gives your own choices back.
- Dates are picked in the calendar and the language you chose.
- A new icon, also for themed icons on Android 13 and later.

Fixed
- Two real payments with the same words are no longer taken for one message. If the bank's balance does not prove it, the app asks.
- Messages that arrive in the wrong order no longer leave a wrong balance or a false "missing payment".
- Cash you put in with an M-PESA agent is no longer counted as income.
- A message with a badly written number, a reversal or a deposit to a bank is asked about, not guessed or passed over.
- A damaged database is set aside and rebuilt from what can be read. Before, Android could delete it.
- Work in the background can no longer leave the database busy, which showed as an empty start.
- A payment that also mentions a gift of airtime is asked about. Before, it was passed over.
- Every page fits a small phone with double text. Amounts never break in two.
- Ethiopian dates show the year when the Ethiopian year differs.
- A damaged setting can no longer stop the app from opening.
- A backup with a wrong row is refused before anything is replaced.
- "Read older messages" is no longer skipped while a short read is running.
- Setting the clock back no longer keeps the app unlocked.

Changed
- Backups use 600,000 rounds to make the key. Older backups still open. Version 1.2 and earlier cannot open new ones.
- Settings are saved without reading all payments again.

## 1.2.0 (unreleased)

- Once a month the app asks if you want to look for a new version. Your browser does the checking; the app still has no internet permission.
- "Check for a new version" in Settings, with a switch for the reminder.

## 1.1.0 (25 December 2026)

- 32 banks and wallets, up from 3, with their logos.
- The card says in words what came in and went out. The balance moved to the Accounts page.
- The home-screen widget shows today's in and out, never the balance.
- Budget alerts, a daily spending message, and banks you can leave out.
- Airtime, loans and locked money no longer count as income.
- Messages from newly supported banks are read after an update.
- One account shown with three and then four digits is no longer split in two.

## 1.0.0

- First version: CBE, Telebirr and Awash.

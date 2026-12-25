# Privacy and security

Everything stays on your phone. This page says what the app reads, keeps and protects.

- **No network.** The app does not have Android's internet permission, so it cannot send anything. A receipt link opens in the browser only when tapped, and only for the banks' own receipt sites.
- **New versions.** Once a month the app offers to open a web page that compares your version with the newest one. Nothing opens until you tap. The page asks GitHub for the newest version, so GitHub sees a normal page visit. Your version number stays in the browser. The reminder can be switched off.
- **SMS.** The app reads messages only from the sender names of the banks in [the list](BANKS.md), plus names you add. The bank list and "Add a sender name" use only business sender names, counts and dates, not people's numbers and not message text. Messages are never written to the log.
- **What is stored.** Payments, the text of the payment message, limits, categories and loans, in the app's private storage. The database is **not** encrypted by the app; it relies on Android's app isolation and the phone's own encryption. Android cloud backup is off.
- **Banks you leave out.** A bank that is switched off is not read. What was already read stays stored, uncounted, until everything is deleted.
- **Lock.** On by default when the phone has a screen lock. Uses the phone's own fingerprint, face or PIN check, at once after leaving the app unless another delay is chosen. It hides the app from recent apps and blocks screenshots. The widget never shows a balance. While the lock is on it hides today's in and out too, unless that is switched on.
- **Notifications.** The daily message and budget alerts are on by default and show amounts. They are marked private, so a phone set to hide private content on its lock screen shows only the app's name. Settings can take the amounts out.
- **Backup file.** Encrypted with a password you choose (AES-256-GCM, PBKDF2-HMAC-SHA256, 210,000 rounds). A lost password cannot be recovered.
- **CSV file.** Plain text for spreadsheets. Anyone who gets the file can read it.
- **Permissions.** Read SMS, receive SMS, notifications (optional), fingerprint or face check, exact alarm and start after a restart (both only for the daily message).

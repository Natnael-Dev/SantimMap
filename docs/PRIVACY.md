# Privacy and security

- **No network.** The app does not have Android's internet permission, so it cannot send anything. A receipt link opens in the browser only when tapped, and only for the banks' own receipt sites.
- **SMS.** The app reads messages only from the sender names of CBE, Telebirr and Awash, plus names you add. "Find sender names" lists business sender names, not people's numbers and not message text. Messages are never written to the log.
- **What is stored.** Payments, the text of the payment message, limits, categories and loans, in the app's private storage. The database is **not** encrypted by the app; it relies on Android's app isolation and the phone's own encryption. Android cloud backup is off.
- **Lock.** Optional. Uses the phone's PIN or fingerprint, hides the app from recent apps and blocks screenshots, and hides amounts in the widget and notifications.
- **Backup file.** Encrypted with a password you choose (AES-256-GCM, PBKDF2-HMAC-SHA256, 210,000 rounds). A lost password cannot be recovered.
- **CSV file.** Plain text for spreadsheets. Anyone who gets the file can read it.
- **Permissions.** Read SMS, receive SMS, and notifications (optional).

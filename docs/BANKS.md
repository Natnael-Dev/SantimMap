# Banks

**Only CBE, Telebirr and Awash were checked here against real messages.** For nine more banks, other open-source projects published wordings that they say come from real messages. The reader handles those wordings, but we have not seen the messages ourselves. **The other 20 banks are UNVERIFIED**: no real message was found for them. Abay's sender name is a guess.
A message in a layout the app has not seen is marked for checking, unless the bank's own balance confirms the amount.

| Bank | Sender names | Reading | Logo |
|---|---|---|---|
| CBE | CBE | Checked against one real message | The bank's own app on Google Play |
| Telebirr | 127, telebirr | Checked against one real message | The bank's own app on Google Play |
| Awash | Awash Bank, AwashBank, Awash | Checked against one real message | Collected from an open-source project |
| Abyssinia | BOA | Real wordings published by others (source 1, 2) | The bank's own app on Google Play |
| Dashen | Dashen Bank, Dashen | Real wordings published by others (source 1, 2) | The bank's own app on Google Play |
| CBE Birr | CBE Birr | Real wordings published by others (source 1, 4) | The bank's own app on Google Play |
| M-PESA | MPESA, M-PESA | Real wordings published by others (source 3, 4) | Collected from an open-source project |
| Zemen | Zemen Bank, Zemen | Known wordings, invented test messages | The bank's own app on Google Play |
| Nib | NIB | Real wordings published by others (source 1) | The bank's own app on Google Play |
| Hibret | Hibret Bank, Hibret, Hibir Mobile | Real wordings published by others (source 3) | The bank's own app on Google Play |
| Amhara | Amhara Bank, Amhara | Known wordings, invented test messages | The bank's own app on Google Play |
| Ahadu | Ahadu Bank, Ahadu | Known wordings, invented test messages | The bank's own app on Google Play |
| Berhan | Berhan Bank, Berhan | Real wordings published by others (source 1) | The bank's own app on Google Play |
| Apollo | Apollo | Known wordings, invented test messages | The bank's own app on Google Play |
| Abay | Abay Bank, Abay | General rules only | The bank's own app on Google Play |
| Addis | Addis | General rules only | The bank's own app on Google Play |
| Bunna | Bunna Bank, Bunna | General rules only | The bank's own app on Google Play |
| Coopbank | CBO, Coop, COOPayEBIRR | General rules only | The bank's own app on Google Play |
| Enat | Enat | Real wordings published by others (source 2) | The bank's own app on Google Play |
| Gadaa | Gadaa | General rules only | Collected from an open-source project |
| Global | GBE, Global | General rules only | The bank's own app on Google Play |
| Goh Betoch | Goh | General rules only | The bank's own app on Google Play |
| Hijra | Hijra | General rules only | The bank's own app on Google Play |
| Anbesa | Lion | General rules only | Collected from an open-source project |
| Oromia | Oromia Bank, Oromia, OIB | General rules only | Collected from an open-source project |
| Rammis | Rammis | General rules only | The bank's own app on Google Play |
| Sidama | Sidama | General rules only | The bank's own app on Google Play |
| Siinqee | Siinqee | General rules only | The bank's own app on Google Play |
| Tsedey | Tsedey Bank, Tsedey | General rules only | The bank's own app on Google Play |
| Tsehay | Tsehay | General rules only | The bank's own app on Google Play |
| Wegagen | Wegagen Bank, Wegagen | General rules only | The bank's own app on Google Play |
| ZamZam | ZamZam Bank, Zamzam | Real wordings published by others (source 4, only the start of the messages) | The bank's own app on Google Play |

## Sources

Read on 27 December 2026. Only the wording was used. Every name, number, reference and amount in `test/published_test.dart` is invented.

1. [kash-parsing-engine](https://github.com/b02872626-ctrl/kash-parsing-engine): tests "use real SMS wording with made-up names, numbers and balances". Also Awash, CBE and Telebirr.
2. [sms-insight](https://github.com/AbelTez/sms-insight): "templates captured from a real handset". Also CBE and Telebirr.
3. [genzebe](https://github.com/nitsuh21/genzebe): messages marked `real` in `test/fixtures/sms`. Its messages marked `synthetic` were not used. Also CBE and Telebirr.
4. [ipay](https://github.com/robelandro/ipay): shapes "verified against the owner's Android inbox".

Less certain:

- The Afaan Oromo messages of CBE Birr come from the tests of [verifyetb-open](https://github.com/TheWadeh/verifyetb-open), which does not say if they are real.
- The sender name GBE for Global comes from a web search that quoted the bank's own site. The page itself could not be opened.

## How a message is read

- The message must say the direction itself. Two directions, a reversal, a loan or no direction goes to the person.
- The amount is in the sentence with the direction, after the verb or before it. A charge, VAT, total or balance is never the amount.
- Money that reached the person's account at another bank goes to the person, because that bank reports it too.
- Money that a bank says went to a Telebirr wallet "from your account" is money out.
- A card purchase is money out when the message also has a balance, a card number, a reference, a date or "approved".
- Airtime, bonuses, one-time codes and locked money are not payments.
- A loan, saving or outstanding balance is never the account balance.

## Add a bank

Add it at the end of `Bank`, add `assets/banks/<name>.png` and a card colour, add its wordings to `test/banks_test.dart`, and raise `readerVersion` in `store.dart` so that older messages are read again. Never rename a bank: the ledger stores the name.

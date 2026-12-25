# Banks

**Only CBE, Telebirr and Awash were checked against real messages. Every other sender name and wording is UNVERIFIED** until a real message is seen. Abay's sender name is a guess.
A message in a layout the app has not seen is marked for checking, unless the bank's own balance confirms the amount.

| Bank | Sender names | Reading | Logo |
|---|---|---|---|
| CBE | CBE | Checked against one real message | The bank's own app on Google Play |
| Telebirr | 127, telebirr | Checked against one real message | The bank's own app on Google Play |
| Awash | Awash Bank, AwashBank, Awash | Checked against one real message | Collected from an open-source project |
| Abyssinia | BOA | Known wordings, invented test messages | The bank's own app on Google Play |
| Dashen | Dashen Bank, Dashen | Known wordings, invented test messages | The bank's own app on Google Play |
| CBE Birr | CBE Birr | Known wordings, invented test messages | The bank's own app on Google Play |
| M-PESA | MPESA, M-PESA | Known wordings, invented test messages | Collected from an open-source project |
| Zemen | Zemen Bank, Zemen | Known wordings, invented test messages | The bank's own app on Google Play |
| Nib | NIB | Known wordings, invented test messages | The bank's own app on Google Play |
| Hibret | Hibret Bank, Hibret, Hibir Mobile | Known wordings, invented test messages | The bank's own app on Google Play |
| Amhara | Amhara Bank, Amhara | Known wordings, invented test messages | The bank's own app on Google Play |
| Ahadu | Ahadu Bank, Ahadu | Known wordings, invented test messages | The bank's own app on Google Play |
| Berhan | Berhan Bank, Berhan | Known wordings, invented test messages | The bank's own app on Google Play |
| Apollo | Apollo | Known wordings, invented test messages | The bank's own app on Google Play |
| Abay | Abay Bank, Abay | General rules only | The bank's own app on Google Play |
| Addis | Addis | General rules only | The bank's own app on Google Play |
| Bunna | Bunna Bank, Bunna | General rules only | The bank's own app on Google Play |
| Coopbank | CBO, Coop, COOPayEBIRR | General rules only | The bank's own app on Google Play |
| Enat | Enat | General rules only | The bank's own app on Google Play |
| Gadaa | Gadaa | General rules only | Collected from an open-source project |
| Global | Global | General rules only | The bank's own app on Google Play |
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
| ZamZam | Zamzam | General rules only | The bank's own app on Google Play |

## How a message is read

- The message must say the direction itself. Two directions, a reversal, a loan or no direction goes to the person.
- The amount is in the sentence with the direction, after the verb or before it. A charge, VAT, total or balance is never the amount.
- Airtime, bonuses, one-time codes and locked money are not payments.
- A loan, saving or outstanding balance is never the account balance.

## Add a bank

Add it at the end of `Bank`, add `assets/banks/<name>.png` and a card colour, add its wordings to `test/banks_test.dart`, and raise `readerVersion` in `store.dart` so that older messages are read again. Never rename a bank: the ledger stores the name.

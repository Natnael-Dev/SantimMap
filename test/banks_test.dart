import 'dart:io';

import 'support.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:santimmap/core/sms_parser.dart';

/// Invented messages in known bank wordings. They show the
/// reader handles that wording. They do not prove what a bank sends today.
final at = DateTime(2026, 12, 24, 13);

typedef Want = ({bool isIn, int amount, int fee, int? balance, String? account, String? party, String? ref});
Want read(Bank b, String s) {
  final r = parseSms(b, s, at);
  expect(r, isA<Payment>(), reason: '${b.name}: $s');
  final p = r as Payment;
  return (isIn: p.isIn, amount: p.amount, fee: p.fee, balance: p.balance, account: p.account, party: p.party, ref: p.ref);
}

void main() {
  final cases = <(Bank, String, Want)>[
    (
      Bank.boa,
      'Dear Example, your account 1****0001 was debited with ETB 500.00. Available Balance: ETB 1,200.50. Receipt: https://cs.bankofabyssinia.com/slip/?trx=FTEXA0000001',
      (isIn: false, amount: 50000, fee: 0, balance: 120050, account: '0001', party: null, ref: 'FTEXA0000001'),
    ),
    (
      Bank.boa,
      'Dear Example, your account 1****0001 was credited with ETB 700.00 by Example Person. Available Balance: ETB 1,900.50. Receipt: https://cs.bankofabyssinia.com/slip/?trx=FTEXA0000002',
      (isIn: true, amount: 70000, fee: 0, balance: 190050, account: '0001', party: 'Example Person', ref: 'FTEXA0000002'),
    ),
    (
      Bank.apollo,
      'Dear Apollo user, A/C No. 1****0001 debited by ETB 90.00. Info:Transfer to Telebirr. Avail balance: ETB 10.00. Ref No. EXA0000003',
      (isIn: false, amount: 9000, fee: 0, balance: 1000, account: '0001', party: null, ref: 'EXA0000003'),
    ),
    (
      Bank.dashen,
      "Dear Customer, ETB 250.00 has been debited from your account '5107****0011' on 24/12/2026 at 10:00:00. Your current balance is ETB 1,000.00.",
      (isIn: false, amount: 25000, fee: 0, balance: 100000, account: '0011', party: null, ref: null),
    ),
    (
      Bank.dashen,
      "Dear Customer, EXAMPLE PERSON has deposited ETB 300.00 to your account '5107****0011' on 24/12/2026 at 10:00:00 AM. Your current balance is ETB 1,300.00.",
      (isIn: true, amount: 30000, fee: 0, balance: 130000, account: '0011', party: 'EXAMPLE PERSON', ref: null),
    ),
    (
      Bank.dashen,
      "Dear Customer, You have received ETB 450.00 from\ntelebirr account number 251900000001 Ref No:4000001 on 24/12/2026\nat 08:23:58 AM to your bank account '5107**\\****011'. Your account balance\nis ETB 509.06.",
      (isIn: true, amount: 45000, fee: 0, balance: 50906, account: '011', party: null, ref: '4000001'),
    ),
    (
      Bank.zemen,
      'Dear Customer, Birr 1,000.00 ATM cash withdrawal has been made from A/c No. 100xxxx0001 on 24-Dec-2026. The A/c Available Bal. is Birr 2,000.00. https://share.zemenbank.com/rt/EXA00000004/pdf',
      (isIn: false, amount: 100000, fee: 0, balance: 200000, account: '0001', party: null, ref: 'EXA00000004'),
    ),
    (
      Bank.zemen,
      'Dear Customer, Birr 5,000.00 Inward RTGS transfer has been made to A/c No. 100xxxx0001 on 24-Dec-2026. The A/c Available Bal. is Birr 7,000.00.',
      (isIn: true, amount: 500000, fee: 0, balance: 700000, account: '0001', party: null, ref: null),
    ),
    (
      Bank.nib,
      'Dear Example, Your Account 7000****0001 has been Debited with ETB -150.00 On 24 DEC 2026 Ref: FTEXA0000005. Your Current Balance is ETB 850.00.',
      (isIn: false, amount: 15000, fee: 0, balance: 85000, account: '0001', party: null, ref: 'FTEXA0000005'),
    ),
    (
      Bank.mpesa,
      'Dear Example, you have deposited 200.00 Birr with agent Example Shop on 24/12/26 at 10:15 AM. Transaction number EXA0000006. Your current M-PESA balance is 240.00 Birr.',
      (isIn: true, amount: 20000, fee: 0, balance: 24000, account: null, party: null, ref: 'EXA0000006'),
    ),
    (
      Bank.mpesa,
      'Dear Example, you have paid 50.00 Birr to Example Cafe on 24/12/26 at 10:20 AM. Transaction number EXA0000007. Transaction Fee 1.00 Birr. Your current M-PESA balance is 189.00 Birr.',
      (isIn: false, amount: 5000, fee: 100, balance: 18900, account: null, party: 'Example Cafe', ref: 'EXA0000007'),
    ),
    (
      Bank.amhara,
      'Dear Customer, your account 9900****0001 has been debited with ETB 75.00 and transfered to Example Person with reference number FTEXA0000008. Your current balance is ETB 25.00.',
      (isIn: false, amount: 7500, fee: 0, balance: 2500, account: '0001', party: 'Example Person', ref: 'FTEXA0000008'),
    ),
    (
      Bank.ahadu,
      'Dear Customer, Credit of ETB 400.00 to your account 0020****0001. Your Current Balance is ETB 900.00.',
      (isIn: true, amount: 40000, fee: 0, balance: 90000, account: '0001', party: null, ref: null),
    ),
    (
      Bank.ahadu,
      'Dear Customer, debit of ETB 100.00 from your account 0020****0001. Your Current balance is ETB 800.00.',
      (isIn: false, amount: 10000, fee: 0, balance: 80000, account: '0001', party: null, ref: null),
    ),
    (
      Bank.berhan,
      'Dear Customer, ETB 60.00 has been withdrawn from A/C No. 1000***0001. Your Balance is ETB 40.00.',
      (isIn: false, amount: 6000, fee: 0, balance: 4000, account: '0001', party: null, ref: null),
    ),
    (
      Bank.berhan,
      'Dear Customer, ETB 60.00 has been deposited to A/C No. 1000***0001. Your Balance is ETB 100.00.',
      (isIn: true, amount: 6000, fee: 0, balance: 10000, account: '0001', party: null, ref: null),
    ),
    (
      Bank.hibret,
      'Please be informed that ETB 80.00 withdrawal is made from your account 1***0001. Available Balance : 20.00. Current Balance : 25.00.',
      (isIn: false, amount: 8000, fee: 0, balance: 2000, account: '0001', party: null, ref: null),
    ),
    (
      Bank.cbeBirr,
      'Dear Example, you have received 350.00Br. from Example Person on 24/12/2026 10:00:00. Txn ID EXA0000009. Your CBE Birr account balance is 360.00Br.',
      (isIn: true, amount: 35000, fee: 0, balance: 36000, account: null, party: 'Example Person', ref: 'EXA0000009'),
    ),
    (
      Bank.cbe,
      'You have transfered ETB 505.75 to Example Person on 24/12/2026 at 10:00:00 from your account 1*****0001. Your account has been debited with a S.charge of ETB 5.00 and 15% VAT of ETB 0.75, with a total of ETB 511.50. Your Current Balance is ETB 100.00.',
      (isIn: false, amount: 50575, fee: 575, balance: 10000, account: '0001', party: 'Example Person', ref: null),
    ),
    (
      Bank.cbe,
      'Dear Example your Account 1*****0001 has been debited with ETB 505.75 including Service charge ETB 5.00 and VAT(15%) ETB 0.75. Your Current Balance is ETB 100.00.',
      (isIn: false, amount: 50000, fee: 575, balance: 10000, account: '0001', party: null, ref: null),
    ),
    (
      Bank.awash,
      'Dear Customer, A withdrawal of ETB 300.00 was made from your a/c 0132xxxx0001. Your balance now is ETB 700.00.',
      (isIn: false, amount: 30000, fee: 0, balance: 70000, account: '0001', party: null, ref: null),
    ),
    (
      Bank.telebirr,
      'Dear Example The request to withdraw ETB 1,000.00 from your telebirr account 251900000001 via secret code 123456 using an ATM with transaction number EXA0000010 is successfully completed. The service fee (including 15% VAT) is ETB 8.00. Your current balance is ETB 92.00.',
      (isIn: false, amount: 100000, fee: 800, balance: 9200, account: null, party: null, ref: 'EXA0000010'),
    ),
    (
      Bank.telebirr,
      'Dear Example You have paid ETB 45.00 for goods purchased from 1234 - Example Store on 24/12/2026 10:00:00. Your transaction number is EXA0000011. Your current balance is ETB 55.00.',
      (isIn: false, amount: 4500, fee: 0, balance: 5500, account: null, party: '1234 - Example Store', ref: 'EXA0000011'),
    ),
    (Bank.telebirr, 'ውድ ደንበኛ 25.00 ብር ለምሳሌ ሱቅ ከፍለዋል። ቀሪ ሂሳብ 30.00 ብር', (isIn: false, amount: 2500, fee: 0, balance: 3000, account: null, party: null, ref: null)),
    (Bank.mpesa, '40.00 ብር ከ ምሳሌ ሰው ተቀብለዋል። አሁን ያለዎት የM-PESA ቀሪ ሒሳብ 70.00 ብር ነው።', (isIn: true, amount: 4000, fee: 0, balance: 7000, account: null, party: null, ref: null)),
  ];
  for (final (i, (b, s, want)) in cases.indexed) {
    test('${b.name}, wording ${i + 1}', () => expect(read(b, s), want));
  }

  test('times with a short year or a written month', () {
    DateTime? when(Bank b, String s) => (parseSms(b, s, at) as Payment).at;
    expect(when(Bank.mpesa, 'you have paid 5.00 Birr to Shop on 23/12/26 at 02:15 PM. Transaction number EXA0000006.'), eat(2026, 12, 23, 14, 15));
    expect(when(Bank.zemen, 'Your account 1**0001 has been debited with ETB 5.00 on 24-Dec-2026 09:05:00.'), eat(2026, 12, 24, 9, 5));
  });

  test('not money the person gained or spent', () {
    for (final s in [
      'Dear Customer You have received ETB 50.00 airtime from 251900000001 on 24/12/2026 11:13:19. Your transaction number is EXA0000012.',
      'Dear Customer, Your ATM withdraw secret code is 123456 with amount of ETB 1,000.00. Your balance is ETB 5,000.00.',
      'ETB 500.00 is Locked From Your Account Number 1**0001. Available Balance is ETB 10.00',
      'When you received ETB 100 you will get a bonus!',
    ]) {
      expect(parseSms(Bank.telebirr, s, at), isA<Ignored>(), reason: s);
    }
  });

  test('left to the person', () {
    for (final (s, why) in [
      ("Your account '5107****0011' is credited as reversal with ETB 50.00. Your balance is ETB 60.00.", 'reversed'),
      ('Your account 1**0001 has been credited with ETB 900.00 loan. Your outstanding balance is ETB 900.00.', 'loan'),
      ('Dear Customer, a service charge of ETB 5.00 has been debited from your account 1**0001. Your balance is ETB 10.00.', 'amount'),
    ]) {
      final r = parseSms(Bank.dashen, s, at);
      expect(r, isA<Unclear>(), reason: s);
      expect((r as Unclear).reason, why);
    }
  });

  test('a debt or saving is never the balance', () {
    final p = parseSms(Bank.telebirr, 'You have paid ETB 100.00 to Example. Your outstanding balance is ETB 400.00. Your current balance is ETB 20.00.', at) as Payment;
    expect(p.balance, 2000);
  });

  test('every bank has its own sender names and logo', () {
    final seen = <String, Bank>{};
    for (final b in Bank.values) {
      for (final n in b.senders.map(normalSender)) {
        expect(seen[n] ?? b, b, reason: n);
        seen[n] = b;
      }
      expect(File('assets/banks/${b.name}.png').existsSync(), isTrue, reason: b.name);
    }
  });
}

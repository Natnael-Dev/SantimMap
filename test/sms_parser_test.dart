import 'package:flutter_test/flutter_test.dart';
import 'package:santimmap/core/money.dart';
import 'package:santimmap/core/sms_parser.dart';

import 'fixtures.dart';
import 'support.dart';

final at = DateTime(2026, 12, 24, 13);
Payment pay(Bank b, String s) => parseSms(b, s, at) as Payment;

void main() {
  group('money', () {
    test('reads exact santim', () {
      expect(parseSantim('1,265.50'), 126550);
      expect(parseSantim('0.5'), 50);
      expect(parseSantim('80'), 8000);
      expect(parseSantim('5.000'), 500);
      for (final bad in ['0.075', '1,26', '', 'x', '12,34.5', '-4']) {
        expect(parseSantim(bad), isNull, reason: bad);
      }
    });
    test('writes amounts', () {
      expect(fmt(123456789), '1,234,567.89');
      expect(fmt(8000), '80');
      expect(fmtSigned(-5), '−0.05');
    });
  });

  group("the example messages", () {
    test('Awash transfer', () {
      final p = pay(Bank.awash, awashTransfer);
      expect((p.isIn, p.amount, p.charge, p.vat, p.recovery, p.fee, p.total), (false, 9500, 52, 8, 3, 63, 9563));
      expect((p.balance, p.party, p.ref, p.at, p.account, p.warning, p.known), (41020, 'MISS EXAMPLE PERSON ONE', '-0EXAMPLE00-0AB000', null, null, null, true));
      expect(p.link, 'https://awashpay.awashbank.com:8225/-0EXAMPLE00-0AB000');
    });
    test('Awash survey is not a payment', () => expect(parseSms(Bank.awash, awashSurvey, at), isA<Ignored>()));
    test('CBE transfer', () {
      final p = pay(Bank.cbe, cbeTransfer);
      expect((p.isIn, p.amount, p.charge, p.vat, p.recovery, p.fee, p.total), (false, 15000, 50, 8, 3, 61, 15061));
      expect((p.balance, p.party, p.ref, p.account, p.warning, p.known), (64015, 'Example Person Two', 'v2-exampleONLY000000001', '0001', null, true));
    });
    test('Telebirr package', () {
      final p = pay(Bank.telebirr, telebirrPackage);
      expect((p.isIn, p.amount, p.fee, p.balance, p.ref), (false, 1000, 0, 3550, 'EXA000MPL1'));
      expect((p.at, p.party, p.category, p.warning, p.known), (eat(2026, 12, 24, 11, 20), 'Daily Birr 10 for 40Min +20 Min Night bonus', 'phone', null, true));
    });
  });

  group('never guessed', () {
    for (final (name, bank, text, reason) in [
      ('a number with wrong groups', Bank.cbe, 'Dear xyz your Account 1*****0001 has been debited with ETB 1,00.00. Your Current Balance is ETB 5.00.', 'amount'),
      ('another currency', Bank.awash, 'Your account 01320***00 has been credited with USD 100.00. Balance USD 400.00', 'amount'),
      ('money that comes back', Bank.cbe, 'ETB 500.00 has been reversed to your account 1*****0001. Balance ETB 1,400.00', 'reversed'),
      ('a wallet deposit to a bank', Bank.mpesa, 'Dear Example, you have deposited 200.00 Birr to Example Bank. Your M-PESA balance is 40.00 Birr.', 'direction'),
      ('two directions', Bank.boa, 'Your account 1***0001 was credited with ETB 500.00 by salary. You have paid ETB 5.00 as fee. Balance: ETB 495.00', 'direction'),
      (
        'a payment with a gift of airtime',
        Bank.telebirr,
        'You have paid ETB 100.00 to Example Shop. You have received 5.00 Birr bonus airtime. Your balance is ETB 50.00.',
        'direction',
      ),
      ('a request for money', Bank.telebirr, 'You have received a request of ETB 500.00 from Example Person. Your balance is ETB 50.00.', 'direction'),
      ('a number too large', Bank.cbe, 'Dear xyz your Account 1*****0001 has been debited with ETB 99999999999999999999.00. Balance ETB 5.00.', 'amount'),
    ]) {
      test(name, () => expect(parseSms(bank, text, at), isA<Unclear>().having((u) => u.reason, 'reason', reason)));
    }
    test('cash from an M-PESA agent is asked about, not counted as income', () {
      for (final text in [
        'Dear Example, you have received 500.00 Birr from Agent 1234 Example Shop. Transaction number EXA0000007. Your M-PESA balance is 540.00 Birr.',
        'Dear Example, you have received 500.00 Birr cash deposit by agent Example Shop. Your M-PESA balance is 540.00 Birr.',
      ]) {
        expect(parseSms(Bank.mpesa, text, at), isA<Payment>().having((p) => (p.category, p.warning), 'kind', ('transfer', 'agent')), reason: text);
      }
    });
    test('and never taken as a payment', () {
      for (final text in [
        'Dear customer, ETB 500.00 will be debited from your account on 30/12/2026 for loan repayment.',
        'Transaction failed: ETB 500.00 was not debited from your account 1*****0001. Balance ETB 900.00',
        'Example Person requested ETB 200.00 from you. Approve it in the app.',
        'Your OTP is 123456. Do not share. ETB 500.00 transfer request.',
      ]) {
        expect(parseSms(Bank.telebirr, text, at), isA<Ignored>(), reason: text);
      }
    });
  });

  group('direction', () {
    test('money in', () {
      final a = pay(
        Bank.cbe,
        'Dear xyz your Account 1*****0001 has been Credited with ETB 5,000.00 from Example Person, on 24/12/2026 at 10:00:00 with Ref No FTEXA0000001 Your Current Balance is ETB 5,640.15.',
      );
      expect((a.isIn, a.amount, a.balance, a.account, a.party, a.ref), (true, 500000, 564015, '0001', 'Example Person', 'FTEXA0000001'));
      final b = pay(
        Bank.telebirr,
        'Dear xyz You have received ETB 250.00 from Example Person(2519****0001) on 24/12/2026 10:00:00. Your transaction number is EXA0000002. Your current balance is ETB 285.50.',
      );
      expect((b.isIn, b.amount, b.balance, b.party, b.known), (true, 25000, 28550, 'Example Person', false));
    });
    test('a debit is never income', () {
      final p = pay(Bank.cbe, 'Dear xyz your Account 1*****0001 has been debited with ETB 50.00. Your Current Balance is ETB 332.27.');
      expect((p.isIn, p.amount, p.party), (false, 5000, null));
    });
    test('both directions, reversals and unstated ones are left to the person', () {
      for (final s in [
        'Your account 1**0001 has been debited with ETB 50 and account 1**0002 has been credited. Your balance is ETB 10.',
        'Your account 1**0001 has been credited with ETB 50. Reversal of ref FT12345678. Your balance is ETB 10.',
        'A transfer of ETB 50.00 took place. Your balance is ETB 10.00',
        'የእርስዎ ሂሳብ 50 ብር ተላልፏል። ቀሪ ሂሳብ 10 ብር',
      ]) {
        expect(parseSms(Bank.cbe, s, at), isA<Unclear>(), reason: s);
      }
    });
  });

  group('amounts and charges', () {
    test('a charge or balance is never taken as the amount', () {
      expect(parseSms(Bank.cbe, 'You have transferred money with charge of ETB 0.50. Your balance is ETB 10.', at), isA<Unclear>());
      expect(parseSms(Bank.cbe, 'Your account has been debited. Your balance is ETB 10.', at), isA<Unclear>());
      expect(parseSms(Bank.cbe, 'You have paid ETB 0.075 to Shop. Your balance is ETB 10.', at), isA<Unclear>());
    });
    test('a total that does not add up uses the bank total and warns', () {
      final p = pay(Bank.cbe, cbeTransfer.replaceFirst('150.61', '151.00'));
      expect((p.amount, p.total, p.warning), (15000, 15100, 'total'));
    });
    test('charges in other words', () {
      final p = pay(
        Bank.telebirr,
        'You have transferred ETB 1,000.00 to Example Person (2519****0001) on 24/12/2026 10:00:00. Your transaction number is EXA0000003. The service fee is ETB 0.87 and 15% VAT on the service fee is ETB 0.13. Your current balance is ETB 900.00.',
      );
      expect((p.amount, p.charge, p.vat, p.total, p.party), (100000, 87, 13, 100100, 'Example Person'));
    });
    test('percentages are not amounts', () => expect(pay(Bank.cbe, cbeTransfer.replaceAll('15%', '20%')).vat, 8));
  });

  test('missing and odd fields', () {
    final p = pay(Bank.awash, 'You have paid ETB 80 to Example Shop');
    expect((p.balance, p.ref, p.link, p.at, p.party, p.known), (null, null, null, null, 'Example Shop', false));
    expect(pay(Bank.telebirr, telebirrPackage.replaceFirst('24/12/2026', '24/12/2020')).at, isNull);
    expect(pay(Bank.telebirr, telebirrPackage.replaceFirst('24/12/2026', '45/13/2026')).at, isNull);
    expect(pay(Bank.cbe, cbeTransfer.replaceAll(' ', '\u00a0 ')).total, 15061);
    expect(parseSms(Bank.cbe, '', at), isA<Ignored>());
  });

  test('messages that are not payments', () {
    for (final s in [
      'Your OTP is 123456 for a payment of ETB 500. Do not share it.',
      'Your transfer of ETB 500 has failed. Your balance is ETB 10.',
      'Win ETB 1,000,000 this holiday! Dial *000#',
      'Dear customer, give us feedback: https://forms.gle/exampleONLY0001',
      'You will be debited ETB 100 tomorrow for your plan.',
    ]) {
      expect(parseSms(Bank.telebirr, s, at), isA<Ignored>(), reason: s);
    }
  });

  test('only receipt sites become links', () {
    expect(pay(Bank.cbe, cbeTransfer.replaceFirst('mbreciept.cbe.com.et', 'cbe.com.et.example.com')).link, isNull);
    expect(pay(Bank.cbe, cbeTransfer.replaceFirst('https://mb', 'http://mb')).link, isNull);
  });

  test('sender names must match exactly', () {
    expect(bankForSender('CBE'), Bank.cbe);
    expect(bankForSender('awash bank'), Bank.awash);
    expect(bankForSender('127'), Bank.telebirr);
    expect(bankForSender('CBEBirr'), Bank.cbeBirr);
    for (final s in ['CBE-WIN', '1270', 'mytelebirr', '+251900000127']) {
      expect(bankForSender(s), isNull, reason: s);
    }
    expect(bankForSender('CBE Alerts', {'cbealerts': Bank.cbe}), Bank.cbe);
  });

  test('never throws on damaged text', () {
    for (final (b, s) in [(Bank.cbe, cbeTransfer), (Bank.awash, awashTransfer), (Bank.telebirr, telebirrPackage)]) {
      for (var n = 0; n <= s.length; n++) {
        final r = parseSms(b, s.substring(0, n), at);
        if (r is Payment) expect(r.isIn, isFalse);
        parseSms(b, s.substring(n), at);
      }
    }
  });
}

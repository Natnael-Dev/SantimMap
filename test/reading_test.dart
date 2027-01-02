import 'package:flutter_test/flutter_test.dart';
import 'package:santimmap/core/sms_parser.dart';

/// Faults found in version 1.3.0. Every message here is invented.
final at = DateTime(2026, 12, 24, 13);

Payment paid(Bank b, String s) {
  final r = parseSms(b, s, at);
  expect(r, isA<Payment>(), reason: s);
  return r as Payment;
}

String unclear(Bank b, String s) {
  final r = parseSms(b, s, at);
  expect(r, isA<Unclear>(), reason: s);
  return (r as Unclear).reason;
}

void main() {
  group('a name is not a charge', () {
    for (final s in [
      'You have paid ETB 250.00 for goods purchased from 250 - Example Coffee 250 on 24/12/2026 10:00:00. Your current balance is ETB 50.00.',
      'Dear Example, you have paid to Example Coffee 250.00 Birr on 24/12/26 at 10:20 AM. Your current balance is 50.00 Birr.',
      'Payment at Example Toffee ETB 250.00 has been debited from your account 1**0001. Your balance is ETB 50.00.',
      'You have paid ETB 250.00 to Example Privat 250 on 24/12/2026 10:00:00. Your balance is ETB 50.00.',
    ]) {
      test(s, () {
        final p = paid(Bank.cbe, s);
        expect((p.isIn, p.amount, p.fee, p.total, p.warning), (false, 25000, 0, 25000, null));
      });
    }
    test('a charge beside such a name still counts', () {
      final p = paid(Bank.mpesa, 'You have paid 250.00 Birr to Example Coffee on 24/12/26 at 10:20 AM. Transaction Fee 1.00 Birr. 15%VAT 0.15 Birr. Your balance is 50.00 Birr.');
      expect((p.amount, p.fee), (25000, 115));
    });
  });

  group('from a bank to Telebirr', () {
    for (final (b, s) in [
      (Bank.cbe, 'Dear Example, telebirr wallet 251900000001 has been credited with ETB 500.00 from your account 1**0001. Your Current Balance is ETB 50.00.'),
      (Bank.boa, 'ETB 500.00 has been credited to telebirr account 251900000001 from your account 1**0001. Available Balance: ETB 50.00.'),
      (Bank.awash, 'Dear Customer, ETB 500.00 has been deposited to account 251900000001 (telebirr) from your account 01320***0001. Your balance is ETB 50.00.'),
      (Bank.dashen, "Dear Customer, 251900000001 has been credited with ETB 500.00 from your account '5107****0001'. Your balance is ETB 50.00."),
      (Bank.cbe, 'Your telebirr wallet 251900000001 has been credited with ETB 500.00 from your account 1**0001. Your Current Balance is ETB 50.00.'),
    ]) {
      test('money out: $s', () {
        final p = paid(b, s);
        expect((p.isIn, p.amount, p.fee, p.balance, p.account), (false, 50000, 0, 5000, '0001'));
      });
    }
    test('asked about when the message does not say whose money it was', () {
      for (final s in [
        'Dear Customer, ETB 500.00 is credited to telebirr 251900000001. Your account 5107****0011 balance is ETB 50.00.',
        'Dear Customer, 251900000001 has been credited with ETB 500.00. Your balance is ETB 50.00.',
      ]) {
        expect(unclear(Bank.dashen, s), 'direction', reason: s);
      }
    });
    test('the number of a wallet is never the amount', () {
      final p = paid(Bank.cbe, 'You have transferred to telebirr 251900000001 ETB 500.00 from your account 1**0001. Your balance is ETB 50.00.');
      expect((p.isIn, p.amount), (false, 50000));
    });
    test('money from Telebirr is still money in', () {
      for (final (b, s) in [
        (Bank.cbe, 'Your account 1**0001 has been credited with ETB 500.00 from telebirr wallet 251900000001. Your balance is ETB 550.00.'),
        (Bank.cbe, 'Your account 1**0001 has been credited with ETB 500.00 by telebirr transfer. Your balance is ETB 550.00.'),
        (Bank.dashen, 'ETB 500.00 has been credited to your account 1**0001 from telebirr 251900000001. Your balance is ETB 550.00.'),
        (Bank.telebirr, 'Your telebirr account 251900000001 has been credited with ETB 500.00. Your balance is ETB 550.00.'),
        (Bank.mpesa, 'Your M-PESA account 251700000001 has been credited with ETB 500.00. Your balance is ETB 550.00.'),
      ]) {
        final p = paid(b, s);
        expect((p.isIn, p.amount, p.balance), (true, 50000, 55000), reason: s);
      }
    });
  });

  group('card payments', () {
    for (final (s, party) in [
      ('Purchase of ETB 250.00 at EXAMPLE SHOP with your card 4***0001 on 24/12/2026 10:00:00. Available balance ETB 50.00.', 'EXAMPLE SHOP'),
      ('Your card 4***0001 was used for ETB 250.00 at EXAMPLE SHOP on 24/12/2026. Available balance ETB 50.00.', 'EXAMPLE SHOP'),
      ('POS purchase ETB 250.00 at EXAMPLE SHOP, card ending 0001. Your balance is ETB 50.00.', 'EXAMPLE SHOP'),
      ('Dear Customer, Your card ending 0001 has been charged ETB 250.00 at EXAMPLE SHOP. Your balance is ETB 50.00.', 'EXAMPLE SHOP'),
      ('You have spent ETB 250.00 at EXAMPLE SHOP using your card ****0001. Your balance is ETB 50.00.', 'EXAMPLE SHOP'),
      ('Card purchase of ETB 250.00 at EXAMPLE SHOP was approved. Your balance is ETB 50.00. Never share your PIN or OTP.', 'EXAMPLE SHOP'),
    ]) {
      test(s, () {
        final p = paid(Bank.dashen, s);
        expect((p.isIn, p.amount, p.fee, p.balance, p.party), (false, 25000, 0, 5000, party));
      });
    }
    test('without a balance', () {
      expect(paid(Bank.dashen, 'Dear Customer, POS Transaction of ETB 250.00 at EXAMPLE SHOP on 24/12/2026. Ref No EXA0000040.').amount, 25000);
      expect(paid(Bank.dashen, 'Card purchase of ETB 250.00 at EXAMPLE SHOP was approved.').amount, 25000);
    });
    test('a safety warning is not a one-time code', () {
      for (final end in [
        'Never share your PIN or OTP, call 8397.',
        'Do not share your password or OTP with anyone, our only number is 8397.',
        'Example Bank will never ask for your PIN, password or OTP: call 8397.',
        'Keep your PIN and one time password secret, call 8397',
      ]) {
        final p = paid(Bank.dashen, 'Card purchase of ETB 250.00 at EXAMPLE SHOP was approved. Your balance is ETB 50.00. $end');
        expect((p.isIn, p.amount, p.balance), (false, 25000, 5000), reason: end);
        expect(unclear(Bank.dashen, 'Your card 4***0001: EXAMPLE SHOP purchase, ETB 250.00. Balance ETB 50.00. $end'), 'direction');
      }
    });
    test('a finished purchase is never taken for a code', () {
      expect(paid(Bank.dashen, 'Card purchase of ETB 250.00 at EXAMPLE SHOP was approved. Approval code: 123456. Balance ETB 50.00.').amount, 25000);
      for (final s in [
        'POS purchase of ETB 2500 at EXAMPLE SHOP by PIN, balance is 5000 ETB.',
        'Your card 4***0001 was charged ETB 250.00 at EXAMPLE SHOP. Never give your PIN or password: 8397 is our only number.',
      ]) {
        expect(parseSms(Bank.dashen, s, at), isNot(isA<Ignored>()), reason: s);
      }
    });
    test('a one-time code is never a payment', () {
      for (final s in [
        'OTP 123456 for your purchase of ETB 250.00',
        'OTP: 123456 for purchase of ETB 250.00 at EXAMPLE SHOP with card 4***0001.',
        'Your OTP for purchase of ETB 250.00 at EXAMPLE SHOP with card 4***0001 is 123456. Do not share it.',
        'Verification code for card purchase of ETB 250.00 at EXAMPLE SHOP on 24/12/2026: 123456',
        'Never share your OTP 123456 for card purchase of ETB 250.00 at EXAMPLE SHOP on 24/12/2026.',
        'Use 123456 to confirm card purchase of ETB 250.00 at EXAMPLE SHOP on 24/12/2026. Never share it.',
        'Use 123456 as your OTP for a purchase of ETB 250.00 at EXAMPLE SHOP, card 4***0001.',
      ]) {
        expect(parseSms(Bank.dashen, s, at), isA<Ignored>(), reason: s);
      }
    });
    test('a date alone is not proof of a purchase', () {
      for (final s in [
        'Dear Customer, a card purchase of ETB 1,000.00 at EXAMPLE MALL until 31/01/2027 enters you into the grand draw.',
        'Card payment of ETB 500.00 at EXAMPLE HOTEL is now accepted on 24/12/2026 and every week.',
      ]) {
        expect(parseSms(Bank.dashen, s, at), isNot(isA<Payment>()), reason: s);
      }
      for (final s in [
        'Card purchase of ETB 250.00 at EXAMPLE SHOP on 24/12/2026.',
        'Purchase of ETB 250.00 at SAVE MORE MARKET on 24/12/2026.',
        'Purchase of ETB 250.00 at QUICK DRAW CAFE on 24/12/2026 10:00.',
        'POS transaction of ETB 250.00 at EXAMPLE SHOP on 24/12/2026. Report before 48 hours if this was not you.',
        'POS purchase of ETB 250.00 at EXAMPLE SHOP on 24/12/2026. Enjoy shopping!',
      ]) {
        expect(unclear(Bank.dashen, s), 'direction', reason: s);
      }
      expect(unclear(Bank.dashen, 'Your card was charged ETB 250.00 at EXAMPLE SHOP on 24/12/2026.'), 'direction');
    });
    test('a bare purchase is asked about, an advert is not', () {
      expect(unclear(Bank.dashen, 'Card purchase of ETB 250.00 at EXAMPLE SHOP.'), 'direction');
      expect(unclear(Bank.dashen, 'Dear Customer, a POS purchase of ETB 250.00 at EXAMPLE SHOP'), 'direction');
      expect(paid(Bank.dashen, 'Your card purchase of ETB 250.00 at EXAMPLE SHOP was approved.').amount, 25000);
      for (final s in [
        'Card purchase of ETB 1,000.00 at EXAMPLE SHOP and win a phone.',
        'Make a card purchase of ETB 1,000.00 at EXAMPLE SHOP before 24/12/2026 and get a gift.',
        'Get 10% off your purchase of ETB 1,000.00 at EXAMPLE SHOP until 24/12/2026.',
        'Enjoy free delivery on a purchase of ETB 1,000.00 at EXAMPLE SHOP.',
      ]) {
        expect(parseSms(Bank.dashen, s, at), isA<Ignored>(), reason: s);
      }
    });
    test('asked about, never passed over', () {
      expect(unclear(Bank.dashen, 'Your VISA card 4***0001 purchase of USD 20.00 at EXAMPLE SHOP. Balance ETB 50.00.'), 'amount');
      expect(unclear(Bank.dashen, 'Your card 4***0001: EXAMPLE SHOP purchase, ETB 250.00. Balance ETB 50.00.'), 'direction');
    });
    test('not payments', () {
      for (final s in [
        'Your OTP is 123456 for a purchase of ETB 250.00 at EXAMPLE SHOP with card 4***0001.',
        '123456 is your one time password for a card purchase of ETB 250.00 at EXAMPLE SHOP, card 4***0001.',
        'POS purchase of ETB 250.00 at EXAMPLE SHOP was declined. Your balance is ETB 50.00.',
        'Win a phone with every card purchase of ETB 1,000.00 at EXAMPLE SHOP!',
        'You have spent ETB 5,000.00 this month. Try our savings!',
        'Dear Customer, ETB 450.00 is Locked From Your Account Number 1*****01 Due to POS TRANSACTION at EXAMPLE SHOP. Your Available Balance is ETB 1,200.00',
      ]) {
        expect(parseSms(Bank.dashen, s, at), isA<Ignored>(), reason: s);
      }
    });
  });

  group('advice at the end does not make a payment fail', () {
    for (final end in [
      'If you are unable to open the link, call 8980.',
      'If you are unable to download the receipt visit a branch.',
      'Call 8980 if your transaction has failed.',
      'In case the receipt could not open, call 8980.',
      'If you want a refund, call 8980.',
    ]) {
      test(end, () {
        final p = paid(Bank.cbe, 'You have paid ETB 250.00 to Example Shop. Your balance is ETB 50.00. $end');
        expect((p.isIn, p.amount, p.balance), (false, 25000, 5000));
      });
    }
    test('a failed payment is still not a payment', () {
      expect(unclear(Bank.cbe, 'You have paid ETB 250.00 to Example Shop but it has failed. If you need help, call 8980.'), 'failed');
      expect(unclear(Bank.cbe, 'If you need help, call 8980. You have paid ETB 250.00 to Example Shop but we are unable to complete it.'), 'failed');
      expect(parseSms(Bank.cbe, 'Your transfer of ETB 500 has failed. If you need help, call 8980. Your balance is ETB 10.', at), isA<Ignored>());
    });
  });
}

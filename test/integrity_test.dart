import 'package:flutter_test/flutter_test.dart';
import 'package:santimmap/core/ledger.dart';
import 'package:santimmap/core/sms_parser.dart';
import 'package:santimmap/core/store.dart';

import 'fixtures.dart';
import 'support.dart';

final t0 = ms(24, 13);
const minute = 60000;
String debit(String amount, String balance) => 'Dear xyz your Account 1*****0001 has been debited with ETB $amount. Your Current Balance is ETB $balance.';
String credit(String amount, String balance) => 'Dear xyz your Account 1*****0001 has been Credited with ETB $amount. Your Current Balance is ETB $balance.';

/// Messages whose wording is invented. They test the ledger, not a bank.
void main() {
  group('two real payments are never merged in silence', () {
    test('same words, no balance and no reference', () async {
      final l = await openLedger();
      const text = 'You have paid ETB 80.00 to Example Shop.';
      await l.ingest([RawSms('CBE', text, t0), RawSms('CBE', text, t0 + 3 * minute)]);
      expect((await l.txs()).length, 1);
      expect((await l.issues()).length, 1, reason: 'the second one must be asked about');
    });
    test('same words and balance, but another payment came between', () async {
      final l = await openLedger();
      await l.ingest([RawSms('CBE', debit('50.00', '50.00'), t0), RawSms('CBE', credit('50.00', '100.00'), t0 + minute), RawSms('CBE', debit('50.00', '50.00'), t0 + 2 * minute)]);
      expect((await l.txs()).length + (await l.issues()).length, 3);
    });
    test('same reference and amount, but the balance moved again', () async {
      final l = await openLedger();
      String m(String bal) => 'You have paid ETB 80.00 to Example Shop. Ref No GENERIC001. Your balance is ETB $bal.';
      await l.ingest([RawSms('CBE', m('100.00'), t0), RawSms('CBE', m('20.00'), t0 + 60 * minute)]);
      expect((await l.txs()).length + (await l.issues()).length, 2);
    });
  });

  group('balances', () {
    test('messages delivered in the wrong order leave the right balance and no gap', () async {
      final l = await openLedger();
      await l.ingest([
        RawSms('CBE', debit('10.00', '100.00'), t0),
        RawSms('CBE', debit('10.00', '80.00'), t0 + minute), // Sent second, arrived first.
        RawSms('CBE', debit('10.00', '90.00'), t0 + 2 * minute),
      ]);
      final s = await openStore(FakeNative(), ledger: l);
      expect(s.balance, 8000);
      expect(s.gaps, isEmpty);
    });
    test('a payment without a message is not explained away by the newest one', () async {
      String m(bool isIn, String amount, String bal, String time) =>
          'Dear xyz your Account 1*****0001 has been ${isIn ? 'credited' : 'debited'} with ETB $amount on 25/12/2026 at $time. Your Current Balance is ETB $bal.';
      final day = DateTime(2026, 12, 25);
      int at(int h) => day.add(Duration(hours: h, seconds: 20)).millisecondsSinceEpoch;
      for (final timed in [true, false]) {
        String text(String x) => timed ? x : x.replaceFirst(RegExp(r' on 25/12/2026 at [\d:]+'), '');
        final l = await openLedger();
        await l.ingest([
          RawSms('CBE', text(m(true, '10.00', '1000.00', '08:00:00')), at(8)),
          RawSms('CBE', text(m(false, '100.00', '800.00', '09:00:00')), at(9)), // Another 100 went out unseen.
          RawSms('CBE', text(m(true, '200.00', '1000.00', '10:00:00')), at(10)),
          RawSms('CBE', text(m(false, '100.00', '900.00', '11:00:00')), at(11)),
        ]);
        final s = await openStore(FakeNative(), ledger: l);
        expect(s.balance, 90000, reason: 'timed: $timed');
        expect(s.gaps.single.amount, -10000, reason: 'timed: $timed');
      }
    });
    test('a real gap is not explained away', () async {
      final l = await openLedger();
      await l.ingest([
        RawSms('CBE', debit('10.00', '100.00'), t0),
        RawSms('CBE', debit('10.00', '100.00').replaceFirst('Dear xyz', 'Dear abc'), t0 + 20 * minute), // Ten came in without a message.
        RawSms('CBE', debit('10.00', '90.00'), t0 + 40 * minute),
      ]);
      final s = await openStore(FakeNative(), ledger: l);
      expect(s.gaps.single.amount, 1000);
      expect(s.balance, 9000);
    });
  });

  group('messages that arrive in the wrong order', () {
    String m(bool isIn, int amount, int bal, [String time = '']) =>
        'Dear xyz your Account 1*****0001 has been ${isIn ? 'credited' : 'debited'} with ETB $amount.00$time. Your Current Balance is ETB $bal.00.';
    Future<(int, int)> after(List<(String, int)> list) async {
      final l = await openLedger();
      await l.ingest([for (final (s, sec) in list) RawSms('CBE', s, ms(24, 10) + sec * 1000)]);
      final s = await openStore(FakeNative(), ledger: l);
      return (s.balance ~/ 100, s.gaps.length);
    }

    test('the first two of an account', () async {
      expect(await after([(m(false, 10, 80), 0), (m(false, 20, 90), 30)]), (80, 0));
    });
    test('the first three, turned round', () async {
      expect(await after([(m(true, 5, 85), 0), (m(false, 10, 80), 20), (m(false, 20, 90), 40)]), (85, 0));
    });
    test('the written time settles two that cancel out', () async {
      expect(await after([(m(false, 50, 50, ' on 24/12/2026 at 10:00:30'), 60), (m(true, 50, 100, ' on 24/12/2026 at 10:00:10'), 70)]), (50, 0));
    });
    test('a wrong time in a later message does not beat its arrival', () async {
      // Paid, and given back an hour later. The bank wrote a wrong time in the second.
      expect(await after([(m(false, 500, 500, ' on 24/12/2026 at 10:00:00'), 5), (m(true, 500, 1000, ' on 24/12/2026 at 09:30:00'), 3600)]), (1000, 0));
    });
    test('two hours apart, a missing payment is shown and not explained away', () async {
      expect(await after([(m(false, 10, 80), 0), (m(false, 20, 90), 7200)]), (90, 1));
    });
  });

  group('a message about a payment that was added by hand', () {
    String card(int amount, [int? bal]) => 'Purchase of ETB $amount.00 at EXAMPLE SHOP with your card 4***0001.${bal == null ? '' : ' Available balance ETB $bal.00.'}';

    /// As after an update: the messages were passed over by older rules.
    Future<Store> updated(List<RawSms> saved, List<RawSms> skipped, Future<void> Function(Store) byHand) async {
      final l = await openLedger(), n = FakeNative()..allowed = true;
      await l.ingest(saved);
      await l.put('sms', '1');
      await l.put('reader', '4');
      final s = await openStore(n, ledger: l);
      await byHand(s);
      n.inbox = [...saved, ...skipped];
      await s.sync();
      return s;
    }

    final around = [RawSms('CBE', debit('10.00', '300.00'), ms(21, 9)), RawSms('CBE', debit('5.00', '45.00'), ms(24, 9))];
    int account(Store s) => s.accounts.firstWhere((a) => a.bank == Bank.cbe).id;

    test('a gap filled by hand, days later: one payment and one question', () async {
      final s = await updated(around, [RawSms('CBE', card(250, 50), ms(21, 10))], (s) => s.fillGap(s.gaps.single));
      expect((s.txs.length, s.issues.single.reason, s.issues.single.amount), (3, 'byHand', 25000));
      expect((s.month.spent, s.balance, s.gaps.length), (26500, 4500, 0));
      // Saying that it is the same one leaves everything as it was, for good.
      await s.settle(s.issues.single);
      await s.sync(all: true);
      expect((s.txs.length, s.issues.length, s.month.spent), (3, 0, 26500));
    });
    test('one entry that stands for two messages', () async {
      final s = await updated(around, [RawSms('CBE', card(200, 100), ms(21, 10)), RawSms('CBE', card(50, 50), ms(22, 10))], (s) => s.fillGap(s.gaps.single));
      expect((s.txs.length, s.issues.length, s.month.spent), (3, 2, 26500));
    });
    test('added by hand without a gap', () async {
      final s = await updated(
        [around.first],
        [RawSms('CBE', card(250), ms(24, 18))],
        (s) => s.add(accountId: account(s), isIn: false, amount: 25000, at: DateTime(2026, 12, 24, 12)),
      );
      expect((s.txs.length, s.issues.single.reason, s.month.spent), (2, 'byHand', 26000));
      await s.settle(s.issues.single, isIn: false, amount: 25000);
      expect((s.txs.length, s.month.spent), (3, 51000), reason: 'the person may say it is another one');
    });
    test('two real payments of one amount, one added by hand', () async {
      for (final together in [true, false]) {
        final two = [RawSms('CBE', card(250, 550), ms(24, 10)), RawSms('CBE', card(250, 300), ms(24, 15))];
        final s = await updated([], together ? two : [two.first], (s) async {
          await s.ledger.ingest([RawSms('CBE', debit('10.00', '800.00'), ms(21, 9))]);
          await s.load();
          await s.add(accountId: account(s), isIn: false, amount: 25000, at: DateTime(2026, 12, 24, 12));
        });
        if (!together) {
          (s.native as FakeNative).inbox = two;
          await s.sync(all: true);
        }
        expect((s.txs.length, s.issues.length, s.month.spent), (3, 1, 51000), reason: 'together: $together');
      }
    });
    test('another amount, direction, account or week is simply added', () async {
      Future<void> add(Store s, {bool isIn = false, int amount = 25000, int day = 24, int? to}) =>
          s.add(accountId: to ?? account(s), isIn: isIn, amount: amount, at: DateTime(2026, 12, day, 12));
      for (final f in <Future<void> Function(Store)>[(s) => add(s, isIn: true), (s) => add(s, amount: 24900), (s) => add(s, day: 14)]) {
        final s = await updated([around.first], [RawSms('CBE', card(250), ms(24, 18))], f);
        expect((s.txs.length, s.issues.length), (3, 0));
      }
    });
    test('added to cash, which the Add page offers first', () async {
      final s = await updated(
        [around.first],
        [RawSms('CBE', card(250), ms(24, 18))],
        (s) => s.add(accountId: s.cash.id, isIn: false, amount: 25000, at: DateTime(2026, 12, 24, 12)),
      );
      expect((s.txs.length, s.issues.single.reason, s.month.spent), (2, 'byHand', 26000));
      // A new message is not compared with cash: both are ordinary spending.
      await s.settle(s.issues.single);
      (s.native as FakeNative).inbox = [RawSms('CBE', card(250, 40), ms(24, 20))];
      await s.sync();
      expect((s.txs.length, s.issues.length), (3, 0));
    });
    test('with two accounts at the bank, a card message names neither', () async {
      final other = RawSms('CBE', debit('10.00', '900.00').replaceFirst('0001', '0002'), ms(21, 8));
      final s = await updated([other, ...around], [RawSms('CBE', card(250, 50), ms(21, 10))], (s) => s.fillGap(s.gaps.single));
      expect((s.txs.length, s.issues.length), (4, 1));
    });
  });

  test('cash given to an agent is not income', () async {
    final l = await openLedger();
    await l.ingest([
      RawSms(
        'MPESA',
        'Dear Example, you have deposited 200.00 Birr with agent Example Shop on 24/12/26 at 10:15 AM. Transaction number EXA0000006. Your current M-PESA balance is 240.00 Birr.',
        ms(24, 10, 15),
      ),
    ]);
    final s = await openStore(FakeNative(), ledger: l);
    expect(s.month.income, 0);
    expect(s.balance, 24000);
    expect(s.toCheck, hasLength(1), reason: 'the person is told and can change it');
  });

  test('a movement on a named account is never passed over', () {
    expect(parseSms(Bank.cbe, 'ETB 500.00 moved by transfer, A/C 1****0001.', now), isA<Unclear>());
  });

  group('damaged settings', () {
    for (final (k, v) in [
      ('off', '{bad'),
      ('off', '[1,2]'),
      ('caps', '[]'),
      ('caps', '{"food":"x"}'),
      ('senders', 'null'),
      ('dismissed', '5'),
      ('dailyAt', '99999'),
      ('dailyAt', '-5'),
      ('scale', 'NaN'),
      ('scale', '900'),
      ('lockAfter', '-1'),
      ('limit', '-100'),
      ('alerted', '1:2:x'),
    ]) {
      test('$k = $v', () async {
        final l = await openLedger();
        await l.put(k, v);
        final s = await openStore(FakeNative(), ledger: l);
        expect((s.caps.length, s.extraSenders.length, s.bankOn(Bank.cbe)), (0, 0, true));
        expect(s.dailyAt, inInclusiveRange(0, 1439));
        expect(s.textSize, inInclusiveRange(.8, 1.5));
        expect(s.lockAfter, greaterThanOrEqualTo(0));
        expect(s.limit, isNull);
      });
    }
  });

  test('reading everything is not skipped because a short read is running', () async {
    final n = FakeNative()
      ..allowed = true
      ..inbox = [RawSms('CBE', cbeTransfer, DateTime(2026, 3, 1).millisecondsSinceEpoch)];
    final s = await openStore(n);
    await s.set('sms', '1');
    final short = s.sync(), long = s.sync(all: true);
    await Future.wait([short, long]);
    expect(s.txs, hasLength(1));
  });
}

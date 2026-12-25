import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:santimmap/core/calendar.dart';
import 'package:santimmap/core/ledger.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fixtures.dart';

final t0 = DateTime(2026, 12, 24, 13).millisecondsSinceEpoch;
Future<Ledger> fresh() {
  sqfliteFfiInit();
  return Ledger.open('${Directory.systemTemp.createTempSync('santimmap').path}/t.db', factory: databaseFactoryFfiNoIsolate);
}

String cbeOut(String amount, String balance) => 'Dear xyz your Account 1*****0001 has been debited with ETB $amount. Your Current Balance is ETB $balance.';

void main() {
  late Ledger l;
  setUp(() async => l = await fresh());
  tearDown(() => l.db.close());

  final mine = [
    RawSms('Awash Bank', awashTransfer, t0),
    RawSms('Awash Bank', awashSurvey, t0 + 1000),
    RawSms('CBE', cbeTransfer, t0 + 2000),
    RawSms('127', telebirrPackage, t0 + 3000),
  ];

  test('stores the example messages once, however often they are read', () async {
    expect(await l.ingest(mine), 3);
    expect(await l.ingest(mine), 0);
    expect((await l.txs()).map((t) => t.total).toSet(), {9563, 15061, 1000});
    expect(await l.issues(), isEmpty);
  });

  test('any order gives the same ledger', () async {
    final many = [...mine, for (var i = 1; i < 20; i++) RawSms('CBE', cbeOut('10.00', '${640 - 10 * i}.15'), t0 + 2000 + i * 60000)];
    String shape(List<Tx> x) => x.map((t) => '${t.at} ${t.total} ${t.balance} ${t.isIn}').join('\n');
    await l.ingest(many);
    final want = shape(await l.txs());
    for (var seed = 0; seed < 5; seed++) {
      final o = await fresh();
      final mixed = [...many]..shuffle(Random(seed));
      await o.ingest(mixed.sublist(0, 9));
      await o.ingest(mixed);
      expect(shape(await o.txs()), want);
      expect((await o.accounts()).length, (await l.accounts()).length);
      await o.db.close();
    }
  });

  test('keeps real repeat payments and drops repeat deliveries', () async {
    await l.ingest([
      RawSms('CBE', cbeOut('50.00', '332.27'), t0),
      RawSms('CBE', cbeOut('50.00', '332.27'), t0 + 120000), // Same message, delivered again.
      RawSms('CBE', cbeOut('50.00', '282.27'), t0 + 180000), // A second payment of 50.
      RawSms('127', telebirrPackage, t0),
      RawSms('127', telebirrPackage, t0 + 86400000), // Same transaction number a day later.
      RawSms('127', telebirrPackage.replaceAll('EXA000MPL1', 'EXA000MPL2').replaceFirst('35.50', '25.50'), t0 + 60000),
    ]);
    expect((await l.txs()).where((t) => t.amount == 5000).length, 2);
    expect((await l.txs()).where((t) => t.amount == 1000).length, 2);
  });

  test('an account shown with three digits and then four stays one account', () async {
    await l.ingest([
      RawSms('Dashen Bank', "ETB 10.00 has been debited from your account '5107****011'. Your current balance is ETB 90.00.", t0),
      RawSms('Dashen Bank', "ETB 10.00 has been debited from your account '5107****0011'. Your current balance is ETB 80.00.", t0 + 9000),
    ]);
    expect((await l.accounts()).where((a) => a.bank != null).length, 1);
    expect((await l.txs()).length, 2);
  });

  test('better reading rules read passed-over messages again and keep answers', () async {
    final out = RawSms('CBE', cbeOut('50.00', '332.27'), t0);
    await l.ingest([
      out,
      RawSms('CBE', 'A transfer of ETB 5.00 took place. Your balance is ETB 10.00', t0 + 1000),
      RawSms('CBE', 'A transfer of ETB 6.00 took place. Your balance is ETB 10.00', t0 + 2000),
    ]);
    final [a, b] = await l.issues();
    await l.settleIssue(a);
    // As an older version stored it: a question about a message that is clear now.
    await l.db.update('issues', {'body': cbeOut('7.00', '325.27')}, where: 'id = ?', whereArgs: [b.id]);
    await l.edit((await l.txs()).single.id, {'cat': 'food'});
    await l.readAgain();
    await l.ingest([out]);
    expect(await l.issues(), isEmpty);
    expect((await l.txs()).map((t) => (t.amount, t.cat)).toSet(), {(5000, 'food'), (700, null)});
  });

  test('a reference used with another amount is shown, not hidden', () async {
    await l.ingest([RawSms('127', telebirrPackage, t0), RawSms('127', telebirrPackage.replaceFirst('ETB 10.00', 'ETB 11.00'), t0 + 9000)]);
    expect((await l.txs()).length, 1);
    expect((await l.issues()).single.reason, 'sameRef');
  });

  test('other senders are never read', () async {
    expect(await l.ingest([RawSms('CBE-WIN', cbeTransfer, t0), RawSms('+251900000001', cbeTransfer, t0)]), 0);
    expect(await l.db.query('seen'), isEmpty);
  });

  test('a deleted payment stays deleted and edits survive a new scan', () async {
    await l.ingest(mine);
    final all = await l.txs();
    await l.remove(all.first);
    await l.edit(all.last.id, {'user_party': 'Aster', 'cat': 'family'});
    await l.ingest(mine);
    final now = await l.txs();
    expect(now.length, 3);
    expect(now.first.hidden, isTrue);
    expect((now.last.party, now.last.cat), ('Aster', 'family'));
  });

  test('an unclear message becomes a payment only by choice', () async {
    await l.ingest([RawSms('CBE', 'A transfer of ETB 50.00 took place. Your balance is ETB 10.00', t0)]);
    expect(await l.txs(), isEmpty);
    final i = (await l.issues()).single;
    await l.settleIssue(i, isIn: false, amount: 5000);
    await l.settleIssue(i, isIn: false, amount: 5000);
    expect((await l.txs()).single.signed, -5000);
    expect(await l.issues(), isEmpty);
  });

  test('two accounts at one bank keep their own balances', () async {
    String of(String acc, String bal) => cbeOut('10.00', bal).replaceFirst('0001', acc);
    await l.ingest([
      RawSms('CBE', of('0001', '100.00'), t0),
      RawSms('CBE', of('0007', '900.00'), t0 + 60000),
      RawSms('CBE', 'You have paid ETB 5.00 to Example Shop. Your balance is ETB 95.00.', t0 + 120000),
    ]);
    expect((await l.accounts()).where((a) => a.bank != null).map((a) => a.digits), ['0001', '0007']);
    final unnamed = (await l.txs()).firstWhere((x) => x.amount == 500);
    expect((unnamed.balance, unnamed.warning), (null, 'balance'));
  });

  test('sorting rules apply to old and new payments', () async {
    await l.ingest([mine[2]]);
    await l.learn('example person TWO', 'family');
    await l.ingest([RawSms('CBE', cbeTransfer.replaceFirst('v2-exampleONLY000000001', 'v2-exampleONLY000000002').replaceFirst('640.15', '489.54'), t0 + 90000)]);
    expect((await l.txs()).map((t) => t.cat), ['family', 'family']);
  });

  test('restore brings everything back, and a bad file changes nothing', () async {
    await l.ingest(mine);
    final saved = await l.export();
    final o = await fresh();
    await o.restore(saved);
    expect((await o.export()).toString(), saved.toString());
    final bad = Map<String, Object?>.from(saved);
    bad['tables'] = {
      ...saved['tables'] as Map<String, Object?>,
      'txs': [
        {'id': 1, 'account_id': 99, 'at': 1, 'seq': 1, 'is_in': 1, 'amount': 5},
      ],
    };
    await expectLater(o.restore(bad), throwsA(anything));
    expect((await o.txs()).length, 3);
    await o.db.close();
  });

  test('Ethiopian dates', () {
    expect(toEthiopian(DateTime(2026, 12, 25)), (year: 2019, month: 4, day: 16));
    expect(toEthiopian(DateTime(2026, 9, 11)), (year: 2019, month: 1, day: 1));
    expect(toEthiopian(DateTime(2023, 9, 12)), (year: 2016, month: 1, day: 1));
    for (var d = DateTime.utc(2019); d.year < 2032; d = d.add(const Duration(days: 1))) {
      final e = toEthiopian(d), b = fromEthiopian(e.year, e.month, e.day);
      expect((b.year, b.month, b.day), (d.year, d.month, d.day));
    }
    final p = Period.of(DateTime(2026, 12, 25), ethiopian: true);
    expect((p.start, p.end), (DateTime(2026, 12, 10), DateTime(2027, 1, 9)));
    expect(Period.of(DateTime(2026, 12, 25), ethiopian: false).daysLeft(DateTime(2026, 12, 25, 23)), 7);
  });
}

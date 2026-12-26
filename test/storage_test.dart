import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:santimmap/core/backup.dart';
import 'package:santimmap/core/ledger.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fixtures.dart';
import 'support.dart';

RawSms sms(int n) => RawSms(
  'CBE',
  cbeTransfer
      .replaceFirst('v2-exampleONLY000000001', 'v2-exampleONLY${'$n'.padLeft(9, '0')}')
      .replaceFirst('ETB 150.00', 'ETB ${150 + n}.00')
      .replaceFirst('ETB 640.15', 'ETB ${900000 - n}.15'),
  ms(1, 0) + n * 60000,
);
final f = databaseFactoryFfiNoIsolate;

/// Overwrites whole pages of a file, as a failing memory card does.
void spoil(String path, List<int> pages) {
  final raf = File(path).openSync(mode: FileMode.append);
  for (final p in pages) {
    raf
      ..setPositionSync(p * 4096)
      ..writeFromSync(Uint8List(4096)..fillRange(0, 4096, 0xA5));
  }
  raf.closeSync();
}

/// Notes each damaged file that is opened for writing.
class _Android implements DatabaseFactory {
  _Android(this.real, this.log);
  final DatabaseFactory real;
  final List<String> log;
  @override
  Future<Database> openDatabase(String path, {OpenDatabaseOptions? options}) async {
    if (options?.readOnly != true && File(path).existsSync()) {
      final d = await real.openDatabase(path, options: OpenDatabaseOptions(readOnly: true, singleInstance: false));
      if ((await d.rawQuery('PRAGMA quick_check(1)')).first.values.first != 'ok') log.add(path);
      await d.close();
    }
    return real.openDatabase(path, options: options);
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  group('a new version of the tables', () {
    test('keeps every row, and a copy of the old file', () async {
      final path = tempDb(), old = await openLedger(path);
      await old.ingest([for (var i = 0; i < 20; i++) sms(i)]);
      await old.put('limit', '500000');
      final before = (await old.export())['tables'];
      await old.db.close();
      final l = await Ledger.open(path, factory: f, version: 2, steps: {2: (d) => d.execute('ALTER TABLE txs ADD COLUMN place TEXT')});
      final after = (await l.export())['tables'] as Map;
      for (final r in after['txs'] as List) {
        expect((r as Map).containsKey('place'), isTrue);
      }
      expect({
        ...after,
        'txs': [
          for (final r in after['txs'] as List) {...r as Map}..remove('place'),
        ],
      }, before);
      expect(File('$path.v1').existsSync(), isTrue);
      await l.db.close();
    });

    test('that fails leaves the old ledger as it was', () async {
      final path = tempDb(), old = await openLedger(path);
      await old.ingest([sms(1)]);
      await old.db.close();
      await expectLater(
        Ledger.open(path, factory: f, version: 3, steps: {2: (d) => d.execute('DELETE FROM txs'), 3: (d) => d.execute('ALTER TABLE nothing ADD COLUMN x TEXT')}),
        throwsA(isA<DatabaseException>()),
      );
      final l = await openLedger(path);
      expect(await l.txs(), hasLength(1));
      await l.db.close();
    });

    test('is never opened by an older app', () async {
      final path = tempDb(), l = await Ledger.open(path, factory: f, version: 2, steps: {2: (d) async {}});
      await l.db.close();
      final bytes = File(path).readAsBytesSync();
      await expectLater(openLedger(path), throwsA(isA<NewerData>()));
      expect(File(path).readAsBytesSync(), bytes);
    });
  });

  group('a damaged file', () {
    Future<String> filled() async {
      final path = tempDb(), l = await openLedger(path);
      await l.ingest([for (var i = 0; i < 400; i++) sms(i)]);
      await l.put('limit', '500000');
      await l.addManual(accountId: (await l.accounts()).last.id, isIn: false, amount: 700, at: now, party: 'By hand');
      await l.db.close();
      return path;
    }

    test('that is not a database at all is set aside, not deleted', () async {
      final path = await filled();
      File(path).writeAsStringSync('not a database, only text' * 500);
      final l = await openLedger(path);
      expect((await l.kv())['recovered'], '1');
      expect(await l.accounts(), hasLength(1));
      expect(File('$path.damaged').readAsStringSync(), startsWith('not a database'));
      await l.ingest([for (var i = 0; i < 400; i++) sms(i)]);
      expect(await l.txs(), hasLength(400), reason: 'the inbox fills it again');
      await l.db.close();
    });

    test('with some bad pages keeps the rest, and reading again gives no doubles', () async {
      final path = await filled(), size = File(path).lengthSync() ~/ 4096;
      spoil(path, [size ~/ 3, size ~/ 2]);
      final l = await openLedger(path);
      expect((await l.kv())['recovered'], '1');
      final saved = await l.txs();
      expect(saved.length, greaterThan(100));
      await l.ingest([for (var i = 0; i < 400; i++) sms(i)]);
      final all = await l.txs();
      expect({for (final t in all) t.ref}.length, all.length);
      expect(all.where((t) => t.sms), hasLength(400));
      await l.db.close();
      final again = await openLedger(path);
      expect(await again.txs(), hasLength(all.length), reason: 'healthy from now on');
      expect(File('$path.damaged2').existsSync(), isFalse);
      await again.db.close();
    });

    // Android's own behaviour, which the library for tests does not have.
    test('is not opened for writing before it was set aside', () async {
      final path = await filled();
      spoil(path, [File(path).lengthSync() ~/ 8192]);
      final log = <String>[];
      final l = await Ledger.open(path, factory: _Android(f, log));
      expect(log, isEmpty, reason: 'Android would have deleted these');
      expect((await l.txs()).length, greaterThan(100));
      await l.db.close();
    });

    test('after a write that was cut off is mended without a copy left behind', () async {
      final path = await filled();
      // What a phone leaves when the battery dies in the middle of a write.
      final d = await f.openDatabase(path, options: OpenDatabaseOptions(singleInstance: false));
      await d.execute('PRAGMA cache_size = 1');
      await d.execute('BEGIN');
      await d.execute("UPDATE txs SET note = 'half written'");
      final cut = tempDb();
      for (final end in ['', '-journal']) {
        File('$path$end').copySync('$cut$end');
      }
      await d.execute('ROLLBACK');
      await d.close();
      expect(File('$cut-journal').lengthSync(), greaterThan(0));
      final l = await openLedger(cut);
      expect((await l.kv())['recovered'], isNull);
      expect(await l.txs(), hasLength(401));
      expect((await l.txs()).every((t) => t.note == null), isTrue);
      expect(File('$cut.before').existsSync(), isFalse);
      await l.db.close();
    });

    test('is left alone by the work in the background', () async {
      final path = await filled();
      File(path).writeAsStringSync('x' * 9000);
      await expectLater(Ledger.open(path, factory: f, repair: false), throwsA(isA<DamagedLedger>()));
      expect(File(path).readAsStringSync(), 'x' * 9000);
    });
  });

  group('a backup', () {
    late Ledger l;
    late Map<String, Object?> good;
    setUp(() async {
      l = await openLedger();
      await l.ingest([sms(1), sms(2)]);
      good = await l.export();
    });
    tearDown(() => l.db.close());
    Map<String, Object?> changed(String table, void Function(List<Map<String, Object?>>) f) {
      final t = {
        for (final e in (good['tables'] as Map).entries)
          e.key as String: [
            for (final r in e.value as List) {...r as Map<String, Object?>},
          ],
      };
      f(t[table]!);
      return {...good, 'tables': t};
    }

    test('goes round without a change', () async {
      final other = await openLedger();
      await other.restore((await decryptBackup(await encryptBackup(good, 'long enough'), 'long enough')));
      expect((await other.export())['tables'], good['tables']);
      await other.db.close();
    });

    for (final (name, table, change) in <(String, String, void Function(List<Map<String, Object?>>))>[
      ('amount below zero', 'txs', (r) => r.first['amount'] = -5),
      ('amount that is text', 'txs', (r) => r.first['amount'] = 'much'),
      ('payment of no account', 'txs', (r) => r.first['account_id'] = 99),
      ('unknown column', 'txs', (r) => r.first['x) VALUES(1);--'] = 1),
      ('time that is text', 'debts', (r) => r.add({'id': 1, 'person': 'x', 'amount': 5, 'at': 'now', 'note': null})),
    ]) {
      test('with a wrong row changes nothing: $name', () async {
        await expectLater(l.restore(changed(table, change)), throwsA(anything));
        expect((await l.export())['tables'], good['tables']);
      });
    }

    test('from a newer version, or with a bank that is not known, is refused', () async {
      await expectLater(l.restore({...good, 'version': 99}), throwsA(isA<NewerData>()));
      await expectLater(l.restore(changed('accounts', (r) => r.last['bank'] = 'bankOfTomorrow')), throwsA(isA<NewerData>()));
      expect((await l.export())['tables'], good['tables']);
    });

    test('without the cash account gets one', () async {
      await l.restore(changed('accounts', (r) => r.removeWhere((a) => a['bank'] == null)));
      expect((await l.accounts()).where((a) => a.bank == null), hasLength(1));
    });

    test('made by version 1.1 still opens', () async {
      final old = File('test/data/backup-1.1.smbackup').readAsBytesSync();
      await l.restore(await decryptBackup(old, 'correct horse'));
      expect((await l.txs()).single.party, 'Example Person Two');
      expect((await l.txs()).single.total, 15061);
    });
  });

  test('deleting everything leaves no trace in the file or beside it', () async {
    final path = tempDb(), l = await openLedger(path);
    await l.ingest([sms(1)]);
    for (final x in ['.v1', '.damaged', '.damaged2-wal']) {
      File('$path$x').writeAsStringSync('Example Person');
    }
    final mine = File('${File(path).parent.path}/other.txt')..writeAsStringSync('stays');
    await l.clear();
    await l.db.close();
    expect(String.fromCharCodes(File(path).readAsBytesSync()), isNot(contains('Example Person')));
    expect(File(path).parent.listSync().map((x) => x.path).toSet(), {path, mine.path});
  });

  test('ten thousand payments: reading, opening and a setting stay quick', () async {
    final l = await openLedger(), all = [for (var i = 0; i < 10000; i++) sms(i)];
    final a = Stopwatch()..start();
    await l.ingest(all);
    a.stop();
    final s = await openStore(FakeNative(), ledger: l);
    final b = Stopwatch()..start();
    await s.set('theme', 'dark');
    b.stop();
    final c = Stopwatch()..start();
    await l.ingest(all.sublist(9900));
    c.stop();
    // ignore: avoid_print
    print('10,000 messages: ${a.elapsedMilliseconds} ms, a setting: ${b.elapsedMilliseconds} ms, 100 known messages: ${c.elapsedMilliseconds} ms');
    expect(await l.txs(), hasLength(10000));
    expect(a.elapsed, lessThan(const Duration(seconds: 30)));
    expect(b.elapsed, lessThan(const Duration(seconds: 1)));
    s.dispose();
    await l.db.close();
  });
}

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:santimmap/core/backup.dart';
import 'package:santimmap/core/ledger.dart';
// ignore_for_file: implementation_imports
import 'package:sqflite_common_ffi/src/sqflite_import.dart' show buildDatabaseFactory;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqflite_common_ffi/src/method_call.dart';
import 'package:sqflite_common_ffi/src/database_factory_ffi_io.dart';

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

/// Does what Android does and the library for tests does not: a damaged database
/// that is opened for writing is deleted, and an empty one takes its place. The
/// real one only does so when it meets the damage, so this is the worst case.
class _Android implements DatabaseFactory {
  _Android(this.real);
  final DatabaseFactory real;
  final deleted = <String>[];
  @override
  Future<Database> openDatabase(String path, {OpenDatabaseOptions? options}) async {
    if (options?.readOnly != true && File(path).existsSync() && File(path).lengthSync() > 0) {
      var good = false;
      try {
        final d = await real.openDatabase(path, options: OpenDatabaseOptions(singleInstance: false));
        good = (await d.rawQuery('PRAGMA quick_check(1)')).first.values.first == 'ok';
        await d.close();
      } on DatabaseException {
        // Damaged.
      }
      if (!good) {
        deleted.add(path);
        for (final end in ['', '-journal']) {
          if (File('$path$end').existsSync()) File('$path$end').deleteSync();
        }
      }
    }
    return real.openDatabase(path, options: options);
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// A mended copy, to look at.
Future<String> _whole(String path) async {
  final copy = tempDb();
  for (final end in ['', '-journal']) {
    File('$path$end').copySync('$copy$end');
  }
  await (await f.openDatabase(copy, options: OpenDatabaseOptions(singleInstance: false))
        ..rawQuery('SELECT count(*) FROM sqlite_master'))
      .close();
  return copy;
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

    test('is not opened for writing before it was set aside', () async {
      final path = await filled();
      spoil(path, [File(path).lengthSync() ~/ 8192]);
      final phone = _Android(f), l = await Ledger.open(path, factory: phone);
      expect(phone.deleted, isEmpty);
      expect((await l.txs()).length, greaterThan(100));
      await l.db.close();
    });

    /// What a phone leaves when the battery dies in the middle of a write.
    Future<String> cutOff() async {
      final path = await filled();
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
      return cut;
    }

    /// The index of messages seen is made anew, so damage there costs nothing.
    Future<void> spoilSeen(String path) async {
      final d = await f.openDatabase(await _whole(path), options: OpenDatabaseOptions(readOnly: true, singleInstance: false));
      final page = (await d.rawQuery("SELECT rootpage FROM sqlite_master WHERE name = 'seen'")).first.values.first as int;
      await d.close();
      spoil(path, [page - 1]);
    }

    test('after a write that was cut off is mended without a copy left behind', () async {
      final cut = await cutOff(), phone = _Android(f), l = await Ledger.open(cut, factory: phone);
      expect(phone.deleted, isEmpty);
      expect((await l.kv())['recovered'], isNull);
      expect(await l.txs(), hasLength(401));
      expect((await l.txs()).every((t) => t.note == null), isTrue);
      expect(File('$cut.before').existsSync(), isFalse);
      await l.db.close();
    });

    test('with a write cut off and a bad page as well keeps what can be read', () async {
      final cut = await cutOff();
      await spoilSeen(cut);
      final l = await openLedger(cut);
      expect((await l.kv())['recovered'], '1');
      expect((await l.kv())['limit'], '500000');
      expect(await l.txs(), hasLength(401));
      expect((await l.txs()).every((t) => t.note == null), isTrue);
      await l.db.close();
    });

    test('the same, when Android deletes even the copy', () async {
      final cut = await cutOff();
      await spoilSeen(cut);
      final phone = _Android(f), l = await Ledger.open(cut, factory: phone);
      expect(phone.deleted, isNot(contains(cut)));
      expect((await l.kv())['recovered'], '1');
      expect((await l.kv())['limit'], '500000');
      final got = await l.txs();
      expect(got.length, greaterThan(200));
      expect(got.any((t) => t.party == 'By hand'), isTrue);
      await l.db.close();
    });

    test('in the background nothing is emptied, and the app still repairs it later', () async {
      final cut = await cutOff();
      await spoilSeen(cut);
      final before = File(cut).readAsBytesSync();
      await expectLater(Ledger.open(cut, factory: _Android(f), repair: false), throwsA(isA<DamagedLedger>()));
      expect(File(cut).readAsBytesSync(), before);
      expect(File('$cut-journal').existsSync(), isTrue);
      final l = await Ledger.open(cut, factory: _Android(f));
      expect((await l.kv())['recovered'], '1');
      expect((await l.txs()).length, greaterThan(200));
      await l.db.close();
    });

    test('is not lost when the repair itself is cut off', () async {
      // Ended while the new file was being filled.
      final a = await filled();
      spoil(a, [File(a).lengthSync() ~/ 8192]);
      File('$a.fresh').writeAsStringSync('half');
      var l = await openLedger(a);
      final kept = (await l.txs()).length;
      expect(kept, greaterThan(100));
      await l.db.close();
      // Ended after the damaged file was taken away, before the new one had its name.
      File(a).renameSync('$a.fresh');
      File('$a-journal').writeAsStringSync('left over from the damaged file');
      l = await openLedger(a);
      expect(await l.txs(), hasLength(kept));
      expect((await l.kv())['recovered'], '1');
      expect(File('$a.fresh').existsSync(), isFalse);
      await l.db.close();
    });

    test('a part of the app that was stopped in the middle does not block the next', () async {
      final path = tempDb();
      // Two Dart sides over one connection, as on Android.
      DatabaseFactory side({bool left = false}) => buildDatabaseFactory(
        invokeMethod: (method, [args]) async {
          final r = await ffiMethodCallHandleNoIsolate(FfiMethodCall(method, args));
          // Android's library tells about a transaction that was left open.
          return left && method == 'openDatabase' ? {...r! as Map, 'recovered': true, 'recoveredInTransaction': true} : r;
        },
      );
      final first = await Ledger.open(path, factory: side());
      await first.db.execute('BEGIN IMMEDIATE'); // This side ends here. The connection stays.
      final l = await Ledger.open(path, factory: side(left: true), alone: true).timeout(const Duration(seconds: 5));
      await l.ingest([sms(1)]).timeout(const Duration(seconds: 5));
      expect(await l.txs(), hasLength(1));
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
    File('${File(path).parent.path}/other.txt').writeAsStringSync('stays');
    await l.clear();
    await l.db.close();
    expect(String.fromCharCodes(File(path).readAsBytesSync()), isNot(contains('Example Person')));
    // By name: Windows writes the same path with another slash.
    expect(File(path).parent.listSync().map((x) => x.uri.pathSegments.last).toSet(), {'t.db', 'other.txt'});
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

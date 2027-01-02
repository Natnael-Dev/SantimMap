/// The stored records. Reading the same messages again, in any order, must
/// always leave the same ledger.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:sqflite/sqflite.dart';

import 'sms_parser.dart';

class RawSms {
  const RawSms(this.sender, this.body, this.at);
  final String sender, body;
  final int at;
}

class Account {
  Account(Map<String, Object?> r)
    : id = r['id'] as int,
      bank = Bank.byName(r['bank'] as String?),
      digits = r['digits'] as String,
      name = r['name'] as String?,
      opening = r['opening'] as int;
  final int id, opening;
  final Bank? bank;
  final String digits;
  final String? name;
}

class Tx {
  Tx(Map<String, Object?> r)
    : id = r['id'] as int,
      accountId = r['account_id'] as int,
      at = DateTime.fromMillisecondsSinceEpoch(r['at'] as int),
      seq = r['seq'] as int,
      isIn = r['is_in'] == 1,
      amount = r['amount'] as int,
      fee = r['fee'] as int,
      balance = r['balance'] as int?,
      parsedParty = r['party'] as String?,
      userParty = r['user_party'] as String?,
      ref = r['ref'] as String?,
      link = r['link'] as String?,
      body = r['body'] as String?,
      cat = r['cat'] as String?,
      note = r['note'] as String?,
      warning = r['warning'] as String?,
      known = r['known'] == 1,
      checked = r['checked'] == 1,
      hidden = r['hidden'] == 1,
      sms = r['sms_key'] != null;
  final int id, accountId, seq, amount, fee;
  final int? balance;
  final DateTime at;
  final bool isIn, known, checked, hidden, sms;
  final String? parsedParty, userParty, ref, link, body, cat, note, warning;

  String? get party => userParty ?? parsedParty;
  int get total => isIn ? amount : amount + fee;
  int get signed => isIn ? amount : -(amount + fee);
  bool get isTransfer => cat == 'transfer';
}

class Issue {
  Issue(Map<String, Object?> r)
    : id = r['id'] as int,
      bank = Bank.byName(r['bank'] as String)!,
      at = DateTime.fromMillisecondsSinceEpoch(r['at'] as int),
      body = r['body'] as String,
      reason = r['reason'] as String,
      amount = r['amount'] as int?,
      balance = r['balance'] as int?;
  final int id;
  final Bank bank;
  final DateTime at;
  final String body, reason;
  final int? amount, balance;
}

class Debt {
  Debt(Map<String, Object?> r)
    : id = r['id'] as int,
      person = r['person'] as String,
      amount = r['amount'] as int,
      at = DateTime.fromMillisecondsSinceEpoch(r['at'] as int),
      note = r['note'] as String?;
  final int id, amount; // Above zero: they owe me. Below zero: I owe them.
  final String person;
  final DateTime at;
  final String? note;
}

/// The database was written by a newer version of the app.
class NewerData implements Exception {}

const ledgerTables = ['accounts', 'txs', 'issues', 'seen', 'rules', 'debts', 'cats', 'kv'];
const ledgerVersion = 1;

/// How to raise a stored ledger by one version: the key is the version it
/// reaches. To change a table, change [_schema], raise [ledgerVersion] and add
/// the step here. All steps run in one transaction, after the file was copied,
/// so a step that fails leaves the old ledger as it was.
typedef Step = Future<void> Function(DatabaseExecutor d);
const ledgerSteps = <int, Step>{};

const _schema = [
  '''CREATE TABLE accounts(id INTEGER PRIMARY KEY, bank TEXT, digits TEXT NOT NULL DEFAULT '', name TEXT,
     opening INTEGER NOT NULL DEFAULT 0, UNIQUE(bank, digits))''',
  '''CREATE TABLE txs(id INTEGER PRIMARY KEY, account_id INTEGER NOT NULL REFERENCES accounts(id), bank TEXT,
     at INTEGER NOT NULL, seq INTEGER NOT NULL, is_in INTEGER NOT NULL, amount INTEGER NOT NULL CHECK(amount > 0),
     fee INTEGER NOT NULL DEFAULT 0 CHECK(fee >= 0), balance INTEGER, party TEXT, user_party TEXT, ref TEXT, link TEXT,
     body TEXT, cat TEXT, note TEXT, warning TEXT, known INTEGER NOT NULL DEFAULT 1, checked INTEGER NOT NULL DEFAULT 0,
     hidden INTEGER NOT NULL DEFAULT 0, sms_key TEXT UNIQUE)''',
  'CREATE UNIQUE INDEX tx_ref ON txs(bank, is_in, ref) WHERE ref IS NOT NULL',
  'CREATE INDEX tx_at ON txs(at)',
  '''CREATE TABLE issues(id INTEGER PRIMARY KEY, sms_key TEXT NOT NULL UNIQUE, bank TEXT NOT NULL, at INTEGER NOT NULL,
     body TEXT NOT NULL, reason TEXT NOT NULL, amount INTEGER, balance INTEGER, done INTEGER NOT NULL DEFAULT 0)''',
  'CREATE TABLE seen(sms_key TEXT PRIMARY KEY, text_key TEXT NOT NULL, at INTEGER NOT NULL) WITHOUT ROWID',
  'CREATE INDEX seen_text ON seen(text_key, at)',
  'CREATE TABLE rules(party TEXT PRIMARY KEY, cat TEXT NOT NULL) WITHOUT ROWID',
  'CREATE TABLE debts(id INTEGER PRIMARY KEY, person TEXT NOT NULL, amount INTEGER NOT NULL CHECK(amount <> 0), at INTEGER NOT NULL, note TEXT)',
  'CREATE TABLE cats(id TEXT PRIMARY KEY, name TEXT NOT NULL, color INTEGER NOT NULL) WITHOUT ROWID',
  'CREATE TABLE kv(k TEXT PRIMARY KEY, v TEXT NOT NULL) WITHOUT ROWID',
];

String partyKey(String p) => p.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
String _hash(String s) => sha256.convert(utf8.encode(s)).toString();

/// A payment added by hand, and the messages around the gap it fills.
typedef Hand = ({int account, String? bank, bool isIn, int amount, int at, (int, int)? written, (int, int)? arrived});

class Ledger {
  Ledger(this.db);
  final Database db;

  /// Opens the ledger. With [repair], everything that can still be read in a
  /// damaged file moves to a new one, and the damaged file is kept beside it. The
  /// key `recovered` then tells the person.
  ///
  /// Android deletes a damaged database that is opened for writing. So the file
  /// itself is opened that way only after it, or a mended copy, was found sound.
  /// [alone] says that no other part of the app has it open. What a part that was
  /// stopped left half done is then undone; otherwise every later read would wait.
  static Future<Ledger> open(
    String path, {
    DatabaseFactory? factory,
    int version = ledgerVersion,
    Map<int, Step> steps = ledgerSteps,
    bool repair = true,
    bool alone = false,
  }) async {
    final f = factory ?? databaseFactory, fresh = '$path.fresh', copy = '$path.before';
    // An earlier repair ended after the damaged file was kept and taken away.
    if (File(fresh).existsSync()) {
      if (File(path).existsSync()) {
        await _delete(fresh);
      } else {
        await _delete(path);
        await File(fresh).rename(path);
      }
    }
    var old = await _storedVersion(path);
    if (old > version) throw NewerData();
    var sound = await _healthy(f, path), from = path;
    if (sound == null) {
      // A write was cut off. Mending needs writing, so it is tried on a copy.
      from = await _mend(f, path, copy) ? copy : path;
      sound = from == copy && await _healthy(f, copy) == true;
      if (sound) old = await _storedVersion(copy);
    }
    if (sound) {
      if (old > 0 && old < version) await _copy(from, '$path.v$old');
      await _delete(copy);
      return Ledger(await _connect(f, path, version, steps, alone: alone));
    }
    if (!repair) {
      await _delete(copy);
      throw const DamagedLedger();
    }
    if (from == path) {
      // Without the half written part, what is there can at least be read.
      await _delete(copy);
      await File(path).copy(copy);
    }
    final l = Ledger(await _connect(f, fresh, version, steps));
    try {
      await l._salvage(f, copy);
    } finally {
      await l.db.close();
    }
    var aside = '$path.damaged';
    for (var n = 2; File(aside).existsSync(); n++) {
      aside = '$path.damaged$n';
    }
    // In this order, ending at any point leaves either the damaged file whole or
    // the new one complete.
    await _copy(path, aside);
    await _delete(path);
    await File(fresh).rename(path);
    await _delete(fresh);
    await _delete(copy);
    return Ledger(await _connect(f, path, version, steps, alone: alone));
  }

  /// Makes a copy and lets SQLite undo the write that was cut off in it. False
  /// when nothing useful is left of the copy.
  static Future<bool> _mend(DatabaseFactory f, String path, String copy) async {
    await _delete(copy);
    await _copy(path, copy);
    Database? d;
    try {
      d = await f.openDatabase(copy, options: OpenDatabaseOptions(singleInstance: false));
      await d.rawQuery('SELECT count(*) FROM sqlite_master');
    } on DatabaseException {
      return false;
    } finally {
      try {
        await d?.close();
      } on DatabaseException {
        // It is only a copy.
      }
    }
    // Android may have put an empty file in its place.
    return File(copy).existsSync() && (await _storedVersion(copy) > 0 || await _storedVersion(path) == 0);
  }

  static Future<Database> _connect(DatabaseFactory f, String path, int version, Map<int, Step> steps, {bool alone = false}) => f.openDatabase(
    path,
    options: OpenDatabaseOptions(
      version: version,
      rollbackActiveTransactionOnOpen: alone,
      onConfigure: (d) => d.execute('PRAGMA foreign_keys = ON'),
      onCreate: (d, _) async {
        for (final s in _schema) {
          await d.execute(s);
        }
        await d.insert('accounts', _cashRow);
      },
      onUpgrade: (d, from, to) async {
        for (var v = from + 1; v <= to; v++) {
          await (steps[v] ?? (throw StateError('no step to version $v')))(d);
        }
      },
    ),
  );

  static const _cashRow = {'bank': null, 'digits': 'cash', 'name': null};
  static const _parts = ['', '-wal', '-shm', '-journal'];

  static bool _isDamage(DatabaseException e) {
    final t = '$e'.toLowerCase();
    return t.contains('malformed') || t.contains('not a database') || t.contains('corrupt');
  }

  static Future<bool> _sound(Database d) async => (await d.rawQuery('PRAGMA quick_check(1)')).first.values.first == 'ok';

  /// Null when it cannot be told without writing.
  static Future<bool?> _healthy(DatabaseFactory f, String path) async {
    if (!File(path).existsSync() || await File(path).length() == 0) return true;
    Database? d;
    try {
      d = await f.openDatabase(path, options: OpenDatabaseOptions(readOnly: true, singleInstance: false));
      return await _sound(d);
    } on DatabaseException catch (e) {
      // Somebody else is writing now, so it is in use and not cut off.
      if ('$e'.toLowerCase().contains('locked') || '$e'.toLowerCase().contains('busy')) return true;
      return _isDamage(e) ? false : null;
    } finally {
      try {
        await d?.close();
      } on DatabaseException {
        // It was only read.
      }
    }
  }

  /// The version is in the file's first page, so it is known before opening.
  static Future<int> _storedVersion(String path) async {
    final file = File(path);
    if (!file.existsSync() || await file.length() < 100) return 0;
    final r = await file.open();
    try {
      final head = await r.read(64);
      return latin1.decode(head.sublist(0, 15)) == 'SQLite format 3' ? ByteData.sublistView(head).getUint32(60) : 0;
    } finally {
      await r.close();
    }
  }

  static Future<void> _copy(String from, String to) async {
    for (final end in _parts) {
      if (File('$from$end').existsSync()) await File('$from$end').copy('$to$end');
    }
  }

  static Future<void> _delete(String path) async {
    for (final end in _parts) {
      if (File('$path$end').existsSync()) await File('$path$end').delete();
    }
  }

  /// Takes every row that can still be read out of a damaged file.
  Future<void> _salvage(DatabaseFactory f, String path) async {
    Database? old;
    final got = <String, List<Map<String, Object?>>>{};
    try {
      old = await f.openDatabase(path, options: OpenDatabaseOptions(readOnly: true, singleInstance: false));
      for (final n in ledgerTables) {
        if (n != 'seen') got[n] = await _readable(old, n);
      }
    } on Exception {
      // Nothing can be read. The messages in the phone's inbox still can.
    } finally {
      try {
        await old?.close();
      } on Exception {
        // The damaged file stays where it is.
      }
    }
    await db.transaction((t) async {
      Future<bool> put(String n, Map<String, Object?> r) async {
        try {
          return await t.insert(n, r, conflictAlgorithm: ConflictAlgorithm.ignore) >= 0;
        } on DatabaseException {
          return false;
        }
      }

      if (got['accounts']?.any((r) => r['bank'] == null) ?? false) await t.delete('accounts');
      for (final n in ['accounts', 'cats', 'rules', 'debts', 'kv']) {
        for (final r in got[n] ?? const []) {
          await put(n, r);
        }
      }
      final ids = {for (final r in await t.query('accounts')) r['id']};
      // A payment without its account is left out here and read again from its message.
      for (final n in ['txs', 'issues']) {
        for (final r in got[n] ?? const <Map<String, Object?>>[]) {
          if (n == 'txs' && !ids.contains(r['account_id'])) continue;
          if (await put(n, r) && r['sms_key'] != null) {
            await put('seen', {'sms_key': r['sms_key'], 'text_key': _hash('${r['bank']}\n${r['body']}'), 'at': n == 'txs' ? r['seq'] : r['at']});
          }
        }
      }
      await t.delete('kv', where: "k = 'cursor'");
      await t.insert('kv', {'k': 'recovered', 'v': '1'}, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  static Future<List<Map<String, Object?>>> _readable(Database d, String table) async {
    final key = switch (table) {
      'rules' => 'party',
      'cats' => 'id',
      'kv' => 'k',
      _ => 'id',
    };
    final rows = <Object, Map<String, Object?>>{};
    // From the start and from the end, so one bad page in the middle costs little.
    for (final (order, sign) in [('ASC', '>'), ('DESC', '<')]) {
      Object? last;
      var size = 50;
      while (true) {
        try {
          final part = await d.query(table, where: last == null ? null : '$key $sign ?', whereArgs: last == null ? null : [last], orderBy: '$key $order', limit: size);
          if (part.isEmpty) return rows.values.toList();
          for (final r in part) {
            rows[r[key]!] = r;
          }
          last = part.last[key];
        } on DatabaseException {
          if (size == 1) break;
          size = 1;
        }
      }
    }
    return rows.values.toList();
  }

  /// Adds the messages that are payments and returns how many were new.
  /// [old] is for messages that were passed over before: the person may have
  /// added their payments to the cash account, which the Add page offers first.
  Future<int> ingest(List<RawSms> messages, {Map<String, Bank> extraSenders = const {}, bool old = false}) =>
      messages.isEmpty ? Future.value(0) : db.transaction((t) => _ingest(t, messages, extraSenders, old));

  Future<int> _ingest(Transaction t, List<RawSms> messages, Map<String, Bank> extraSenders, bool old) async {
    final list = [...messages]..sort((a, b) => a.at.compareTo(b.at));
    final rules = {for (final r in await t.query('rules')) r['party'] as String: r['cat'] as String};
    // One question for all messages, not one for each.
    final keys = <String>{}, texts = <String, List<int>>{};
    for (final r in await t.query('seen', where: 'at BETWEEN ? AND ?', whereArgs: [list.first.at - _again, list.last.at + _again])) {
      keys.add(r['sms_key'] as String);
      texts.putIfAbsent(r['text_key'] as String, () => []).add(r['at'] as int);
    }
    final hand = [
      for (final h in await _handMade(t))
        if (old || h.bank != null) h,
    ];
    var added = 0;
    for (final m in list) {
      final bank = bankForSender(m.sender, extraSenders);
      if (bank == null || m.body.trim().isEmpty) continue;
      final text = _hash('${bank.name}\n${m.body.trim()}');
      final key = _hash('$text\n${m.at}');
      if (!keys.add(key)) continue;
      final near = texts.putIfAbsent(text, () => []), copy = near.any((x) => (x - m.at).abs() <= _again);
      near.add(m.at);
      await t.insert('seen', {'sms_key': key, 'text_key': text, 'at': m.at});

      final at = DateTime.fromMillisecondsSinceEpoch(m.at);
      switch (parseSms(bank, m.body, at)) {
        case Ignored():
          break;
        case Unclear u:
          // The question about the first copy is enough when the balance shows it is one event.
          if (!copy || u.balance == null) await _issue(t, key, bank, m, u.reason, u.amount, u.balance);
        case Payment p:
          if (copy) {
            switch (await _twice(t, bank, m, p)) {
              case true:
                break; // The bank's own balance proves a second payment.
              case false:
                continue;
              case null:
                await _issue(t, key, bank, m, 'repeat', p.total, p.balance);
                continue;
            }
          }
          if (p.ref != null) {
            final same = await t.query('txs', where: 'bank = ? AND is_in = ? AND ref = ?', whereArgs: [bank.name, p.isIn ? 1 : 0, p.ref]);
            if (same.isNotEmpty) {
              final old = same.first, other = old['balance'] != null && p.balance != null && old['balance'] != p.balance;
              if (old['amount'] != p.amount) {
                await _issue(t, key, bank, m, 'sameRef', p.amount, p.balance);
              } else if (other) {
                await _issue(t, key, bank, m, 'repeat', p.total, p.balance);
              }
              continue;
            }
          }
          final (acc, sure) = await _account(t, bank, p.account);
          if (await _byHand(t, hand, bank, m, p, sure ? acc : null)) {
            await _issue(t, key, bank, m, 'byHand', p.total, p.balance);
            continue;
          }
          await t.insert('txs', {
            'account_id': acc,
            'bank': bank.name,
            'at': (p.at ?? at).millisecondsSinceEpoch,
            'seq': m.at,
            'is_in': p.isIn ? 1 : 0,
            'amount': p.amount,
            'fee': p.isIn ? 0 : p.fee,
            'balance': sure ? p.balance : null,
            'party': p.party,
            'ref': p.ref,
            'link': p.link,
            'body': m.body.trim(),
            'cat': (p.party == null || p.isIn ? null : rules[partyKey(p.party!)]) ?? p.category,
            'warning': sure ? p.warning : 'balance',
            'known': p.known ? 1 : 0,
            'sms_key': key,
          });
          added++;
      }
    }
    return added;
  }

  /// The network sometimes delivers one message twice, minutes apart.
  static const _again = 600000;

  /// The same words came twice within minutes. True: a second payment. False: the
  /// same message delivered again. Null: the message cannot tell, so ask.
  Future<bool?> _twice(Transaction t, Bank bank, RawSms m, Payment p) async {
    if (p.ref != null) return false;
    if (p.balance == null) return RegExp(r'\d:\d\d:\d\d').hasMatch(m.body) ? false : null;
    final before = await t.query(
      'txs',
      where: 'bank = ? AND seq < ? AND balance IS NOT NULL AND account_id IN (SELECT id FROM accounts WHERE bank = ? AND (? IS NULL OR digits = ?))',
      whereArgs: [bank.name, m.at, bank.name, p.account, p.account],
      orderBy: 'seq DESC, id DESC',
      limit: 1,
    );
    return before.isNotEmpty && (before.first['balance'] as int) + (p.isIn ? p.amount : -p.total) == p.balance;
  }

  /// What the person added by hand, to a bank or to cash. An entry that fills a
  /// gap is one millisecond before the message that showed it, and stands for
  /// everything since the message before that.
  Future<List<Hand>> _handMade(Transaction t) async => [
    for (final r in await t.rawQuery('''
      SELECT h.account_id, a.bank, h.is_in, h.amount, h.at, e.at AS end_at, e.seq AS end_seq, s.at AS start_at, s.seq AS start_seq
      FROM txs h JOIN accounts a ON a.id = h.account_id
      LEFT JOIN txs e ON e.at = h.at + 1 AND e.account_id = h.account_id AND e.sms_key IS NOT NULL
      LEFT JOIN txs s ON e.id IS NOT NULL AND s.id = (SELECT id FROM txs x WHERE x.account_id = h.account_id AND x.sms_key IS NOT NULL
        AND x.balance IS NOT NULL AND x.seq < e.seq ORDER BY x.seq DESC, x.id DESC LIMIT 1)
      WHERE h.sms_key IS NULL'''))
      (
        account: r['account_id'] as int,
        bank: r['bank'] as String?,
        isIn: r['is_in'] == 1,
        amount: r['amount'] as int,
        at: r['at'] as int,
        written: r['start_at'] == null ? null : (r['start_at'] as int, r['end_at'] as int),
        arrived: r['start_seq'] == null ? null : (r['start_seq'] as int, r['end_seq'] as int),
      ),
  ];

  /// True when the person may have added this payment before its message was read.
  /// Then only they can tell if it is the same one. [acc] is null when the
  /// message does not say which account of the bank it is about.
  Future<bool> _byHand(Transaction t, List<Hand> hand, Bank bank, RawSms m, Payment p, int? acc) async {
    final at = (p.at ?? DateTime.fromMillisecondsSinceEpoch(m.at)).millisecondsSinceEpoch;
    bool within((int, int)? span, int x) => span != null && x >= span.$1 && x <= span.$2;
    final own = hand.where((h) => h.bank == null || (h.bank == bank.name && (acc == null || h.account == acc)));
    if (own.any((h) => within(h.arrived, m.at) || within(h.written, at))) return true;
    var same = own.where((h) => h.isIn == p.isIn && (h.amount == p.total || h.amount == p.amount) && (h.at - at).abs() <= _handTime).length;
    if (same == 0) return false;
    // One entry stands for one message. A question that was answered with
    // "another payment" left the entry free again.
    final asked = await t.query(
      'issues',
      where: "reason = 'byHand' AND bank = ? AND abs(at - ?) <= ? AND sms_key NOT IN (SELECT sms_key FROM txs WHERE sms_key IS NOT NULL)",
      whereArgs: [bank.name, m.at, 2 * _handTime],
    );
    for (final i in asked) {
      final was = parseSms(bank, i['body'] as String, DateTime.fromMillisecondsSinceEpoch(i['at'] as int));
      if (was is! Payment || was.isIn != p.isIn || was.total != p.total) continue;
      final (other, sure) = await _account(t, bank, was.account);
      if (acc == null || !sure || other == acc) same--;
    }
    return same > 0;
  }

  /// A day that is picked by hand has no time, and some add a payment a day late.
  static const _handTime = 48 * 3600000;

  Future<void> _issue(Transaction t, String key, Bank b, RawSms m, String reason, int? amount, int? balance) => t.insert('issues', {
    'sms_key': key,
    'bank': b.name,
    'at': m.at,
    'body': m.body.trim(),
    'reason': reason,
    'amount': amount,
    'balance': balance,
  }, conflictAlgorithm: ConflictAlgorithm.ignore);

  /// Finds the account a message belongs to. A bank that never names the account
  /// has one record until a message gives its last digits. The second value is
  /// false when there are several accounts and the message names none: its
  /// balance must then not be used, or money would be counted twice.
  Future<(int, bool)> _account(DatabaseExecutor t, Bank b, String? digits) async {
    final all = await t.query('accounts', where: 'bank = ?', whereArgs: [b.name], orderBy: 'id');
    if (all.isEmpty) return (await t.insert('accounts', {'bank': b.name, 'digits': digits ?? ''}), true);
    if (digits == null) return (all.first['id'] as int, all.length == 1);
    // One message may show the last three digits and the next the last four.
    final hit =
        all.where((a) => a['digits'] == digits).firstOrNull ??
        all.where((a) => a['digits'] != '' && (digits.endsWith(a['digits'] as String) || (a['digits'] as String).endsWith(digits))).singleOrNull;
    if (hit != null) return (hit['id'] as int, true);
    if (all.length == 1 && all.first['digits'] == '') {
      await t.update('accounts', {'digits': digits}, where: 'id = ?', whereArgs: [all.first['id']]);
      return (all.first['id'] as int, true);
    }
    return (await t.insert('accounts', {'bank': b.name, 'digits': digits}), true);
  }

  /// The reading rules got better, so messages that were passed over may be read
  /// again, and open questions the app can now answer itself become payments.
  /// Payments and the person's own answers stay as they are.
  Future<void> readAgain() => db.transaction((t) async {
    final clear = <RawSms>[];
    for (final i in await issues(t)) {
      if (const {'repeat', 'sameRef', 'byHand'}.contains(i.reason) || parseSms(i.bank, i.body, i.at) is Unclear) continue;
      await t.delete('issues', where: 'id = ?', whereArgs: [i.id]);
      clear.add(RawSms(i.bank.senders.first, i.body, i.at.millisecondsSinceEpoch));
    }
    await t.delete('seen', where: 'sms_key NOT IN (SELECT sms_key FROM txs WHERE sms_key IS NOT NULL) AND sms_key NOT IN (SELECT sms_key FROM issues)');
    if (clear.isNotEmpty) await _ingest(t, clear, const {}, true);
  });

  /// Changes when anything in the database did, whoever wrote it.
  Future<String> stamp() async {
    final a = await db.rawQuery('SELECT total_changes() AS n'), b = await db.rawQuery('PRAGMA data_version');
    return '${a.first.values.first}:${b.first.values.first}';
  }

  /// Rows of a bank this version does not know are kept but not shown.
  static bool _knownBank(Map<String, Object?> r) => r['bank'] == null || Bank.byName(r['bank'] as String) != null;

  Future<List<Account>> accounts([DatabaseExecutor? d]) async => [
    for (final r in await (d ?? db).query('accounts', orderBy: 'bank IS NULL, id'))
      if (_knownBank(r)) Account(r),
  ];
  Future<List<Tx>> txs([DatabaseExecutor? d]) async => [for (final r in await (d ?? db).query('txs', orderBy: 'at DESC, seq DESC, id DESC')) Tx(r)];
  Future<List<Issue>> issues([DatabaseExecutor? d]) async => [
    for (final r in await (d ?? db).query('issues', where: 'done = 0', orderBy: 'at DESC'))
      if (_knownBank(r)) Issue(r),
  ];
  Future<List<Debt>> debts([DatabaseExecutor? d]) async => [for (final r in await (d ?? db).query('debts', orderBy: 'at DESC, id DESC')) Debt(r)];
  Future<Map<String, String>> kv() async => {for (final r in await db.query('kv')) r['k'] as String: r['v'] as String};
  Future<void> put(String k, String v) => db.insert('kv', {'k': k, 'v': v}, conflictAlgorithm: ConflictAlgorithm.replace);

  Future<int> addManual({required int accountId, required bool isIn, required int amount, String? cat, String? party, String? note, required DateTime at, int? seq}) =>
      db.insert('txs', {
        'account_id': accountId,
        'at': at.millisecondsSinceEpoch,
        'seq': seq ?? at.millisecondsSinceEpoch,
        'is_in': isIn ? 1 : 0,
        'amount': amount,
        'cat': cat,
        'party': party,
        'note': note,
      });

  Future<void> edit(int id, Map<String, Object?> values) => db.update('txs', values, where: 'id = ?', whereArgs: [id]);

  /// A payment from a message is only hidden, so reading again cannot bring it back.
  Future<void> remove(Tx t) => t.sms ? edit(t.id, {'hidden': 1}) : db.delete('txs', where: 'id = ?', whereArgs: [t.id]);

  /// The person answers an unclear message: it was a payment, or it was not.
  Future<void> settleIssue(Issue i, {bool? isIn, int? amount}) => db.transaction((t) async {
    final n = await t.update('issues', {'done': 1}, where: 'id = ? AND done = 0', whereArgs: [i.id]);
    if (n == 0 || isIn == null || amount == null) return;
    final key = (await t.query('issues', columns: ['sms_key'], where: 'id = ?', whereArgs: [i.id])).first['sms_key'];
    final (acc, sure) = await _account(t, i.bank, ownAccount(i.body, isIn: isIn));
    await t.insert('txs', {
      'account_id': acc,
      'bank': i.bank.name,
      'at': i.at.millisecondsSinceEpoch,
      'seq': i.at.millisecondsSinceEpoch,
      'is_in': isIn ? 1 : 0,
      'amount': amount,
      'balance': sure ? i.balance : null,
      'body': i.body,
      'checked': 1,
      'sms_key': key,
    });
  });

  /// Remembers [cat] for each name and sorts what is still unsorted. [id] is the
  /// payment the choice was made on.
  Future<void> learn(String party, String cat, {String? alsoParty, int? id}) => db.transaction((t) async {
    final names = {partyKey(party), if (alsoParty != null) partyKey(alsoParty)};
    for (final n in names) {
      await t.insert('rules', {'party': n, 'cat': cat}, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    if (id != null) await t.update('txs', {'cat': cat}, where: 'id = ?', whereArgs: [id]);
    for (final r in await t.query('txs', columns: ['id', 'user_party', 'party'], where: 'cat IS NULL AND is_in = 0')) {
      final p = (r['user_party'] ?? r['party']) as String?;
      if (p != null && names.contains(partyKey(p))) await t.update('txs', {'cat': cat}, where: 'id = ?', whereArgs: [r['id']]);
    }
  });

  /// Both sides of a move between own accounts, together or not at all.
  Future<void> joinPair(int from, int to) async => db.update('txs', {'cat': 'transfer'}, where: 'id IN (?, ?)', whereArgs: [from, to]);

  Future<Map<String, Object?>> export() async => {
    'app': 'santimmap',
    'version': ledgerVersion,
    'tables': {for (final t in ledgerTables) t: await db.query(t)},
  };

  /// Replaces everything, or changes nothing if any row is bad.
  Future<void> restore(Map<String, Object?> data) async {
    final version = data['version'], tables = data['tables'];
    if (data['app'] != 'santimmap' || version is! int || tables is! Map) throw const FormatException('not a SantimMap backup');
    if (version > ledgerVersion) throw NewerData();
    try {
      await db.transaction((t) async {
        await t.execute('PRAGMA defer_foreign_keys = ON');
        for (final n in ledgerTables) {
          await t.delete(n);
        }
        for (final n in ledgerTables) {
          final names = {for (final c in await t.rawQuery('PRAGMA table_info($n)')) c['name']};
          for (final r in tables[n] as List) {
            final row = Map<String, Object?>.from(r as Map);
            if (!names.containsAll(row.keys)) throw const FormatException('unknown column');
            if (const {'accounts', 'txs', 'issues'}.contains(n) && !_knownBank(row)) throw NewerData();
            await t.insert(n, row);
          }
        }
        if ((await t.rawQuery('PRAGMA foreign_key_check')).isNotEmpty) throw const FormatException('broken backup');
        // Reading every row now means a wrong value cannot stop the app later.
        await txs(t);
        await issues(t);
        await debts(t);
        if (!(await accounts(t)).any((a) => a.bank == null)) await t.insert('accounts', _cashRow);
        for (final r in [...await t.query('kv'), ...await t.query('cats'), ...await t.query('rules')]) {
          if (r.entries.any((e) => e.key == 'color' ? e.value is! int : e.value is! String)) throw const FormatException('wrong value');
        }
      });
    } on TypeError {
      throw const FormatException('wrong value');
    }
  }

  /// Deletes everything, with the older copies and what is left inside the file.
  Future<void> clear() async {
    await db.transaction((t) async {
      await t.execute('PRAGMA defer_foreign_keys = ON');
      for (final n in ledgerTables) {
        await t.delete(n);
      }
      await t.insert('accounts', _cashRow);
    });
    await db.execute('VACUUM');
    final own = File(db.path), copy = RegExp(r'\.(v\d+|before|damaged\d*)(-wal|-shm|-journal)?$');
    for (final f in own.parent.listSync().whereType<File>()) {
      if (f.path.startsWith('${own.path}.') && copy.hasMatch(f.path)) f.deleteSync();
    }
  }
}

/// The database is damaged and was left as it is.
class DamagedLedger implements Exception {
  const DamagedLedger();
}

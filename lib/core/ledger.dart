/// The stored records. Reading the same messages again, in any order, must
/// always leave the same ledger.
library;

import 'dart:convert';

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

const ledgerTables = ['accounts', 'txs', 'issues', 'seen', 'rules', 'debts', 'cats', 'kv'];
const ledgerVersion = 1;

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

class Ledger {
  Ledger(this.db);
  final Database db;

  static Future<Ledger> open(String path, {DatabaseFactory? factory}) async {
    final db = await (factory ?? databaseFactory).openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: ledgerVersion,
        onConfigure: (d) => d.execute('PRAGMA foreign_keys = ON'),
        onCreate: (d, _) async {
          for (final s in _schema) {
            await d.execute(s);
          }
          await d.insert('accounts', {'bank': null, 'digits': 'cash', 'name': null});
        },
      ),
    );
    return Ledger(db);
  }

  /// Adds the messages that are payments and returns how many were new.
  Future<int> ingest(List<RawSms> messages, {Map<String, Bank> extraSenders = const {}}) async {
    final list = [...messages]..sort((a, b) => a.at.compareTo(b.at));
    return db.transaction((t) async {
      final rules = {for (final r in await t.query('rules')) r['party'] as String: r['cat'] as String};
      var added = 0;
      for (final m in list) {
        final bank = bankForSender(m.sender, extraSenders);
        if (bank == null || m.body.trim().isEmpty) continue;
        final text = _hash('${bank.name}\n${m.body.trim()}');
        final key = _hash('$text\n${m.at}');
        if ((await t.query('seen', where: 'sms_key = ?', whereArgs: [key])).isNotEmpty) continue;
        // The network sometimes delivers one message twice, minutes apart.
        final copy = await t.query('seen', where: 'text_key = ? AND at BETWEEN ? AND ?', whereArgs: [text, m.at - 600000, m.at + 600000], limit: 1);
        await t.insert('seen', {'sms_key': key, 'text_key': text, 'at': m.at});
        if (copy.isNotEmpty) continue;

        final at = DateTime.fromMillisecondsSinceEpoch(m.at);
        switch (parseSms(bank, m.body, at)) {
          case Ignored():
            break;
          case Unclear u:
            await _issue(t, key, bank, m, u.reason, u.amount, u.balance);
          case Payment p:
            if (p.ref != null) {
              final same = await t.query('txs', where: 'bank = ? AND is_in = ? AND ref = ?', whereArgs: [bank.name, p.isIn ? 1 : 0, p.ref]);
              if (same.isNotEmpty) {
                if (same.first['amount'] != p.amount) await _issue(t, key, bank, m, 'sameRef', p.amount, p.balance);
                continue;
              }
            }
            final (acc, sure) = await _account(t, bank, p.account);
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
    });
  }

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
  Future<void> readAgain() async {
    final clear = [
      for (final i in await issues())
        if (parseSms(i.bank, i.body, i.at) is! Unclear) i,
    ];
    await db.transaction((t) async {
      for (final i in clear) {
        await t.delete('issues', where: 'id = ?', whereArgs: [i.id]);
      }
      await t.delete('seen', where: 'sms_key NOT IN (SELECT sms_key FROM txs WHERE sms_key IS NOT NULL) AND sms_key NOT IN (SELECT sms_key FROM issues)');
    });
    await ingest([for (final i in clear) RawSms(i.bank.senders.first, i.body, i.at.millisecondsSinceEpoch)]);
  }

  Future<List<Account>> accounts() async => [for (final r in await db.query('accounts', orderBy: 'bank IS NULL, id')) Account(r)];
  Future<List<Tx>> txs() async => [for (final r in await db.query('txs', orderBy: 'at DESC, seq DESC, id DESC')) Tx(r)];
  Future<List<Issue>> issues() async => [for (final r in await db.query('issues', where: 'done = 0', orderBy: 'at DESC')) Issue(r)];
  Future<List<Debt>> debts() async => [for (final r in await db.query('debts', orderBy: 'at DESC, id DESC')) Debt(r)];
  Future<Map<String, String>> kv() async => {for (final r in await db.query('kv')) r['k'] as String: r['v'] as String};
  Future<void> put(String k, String v) => db.insert('kv', {'k': k, 'v': v}, conflictAlgorithm: ConflictAlgorithm.replace);

  Future<int> addManual({required int accountId, required bool isIn, required int amount, String? cat, String? party, String? note, required DateTime at}) => db.insert('txs', {
    'account_id': accountId,
    'at': at.millisecondsSinceEpoch,
    'seq': at.millisecondsSinceEpoch,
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

  Future<void> learn(String party, String cat) => db.transaction((t) async {
    await t.insert('rules', {'party': partyKey(party), 'cat': cat}, conflictAlgorithm: ConflictAlgorithm.replace);
    for (final r in await t.query('txs', where: 'cat IS NULL AND is_in = 0')) {
      final p = (r['user_party'] ?? r['party']) as String?;
      if (p != null && partyKey(p) == partyKey(party)) {
        await t.update('txs', {'cat': cat}, where: 'id = ?', whereArgs: [r['id']]);
      }
    }
  });

  Future<Map<String, Object?>> export() async => {
    'app': 'santimmap',
    'version': ledgerVersion,
    'tables': {for (final t in ledgerTables) t: await db.query(t)},
  };

  /// Replaces everything, or changes nothing if any row is bad.
  Future<void> restore(Map<String, Object?> data) async {
    if (data['app'] != 'santimmap' || data['version'] is! int || (data['version'] as int) > ledgerVersion) {
      throw const FormatException('not a SantimMap backup');
    }
    final tables = data['tables'] as Map<String, Object?>;
    await db.transaction((t) async {
      await t.execute('PRAGMA defer_foreign_keys = ON');
      for (final n in ledgerTables) {
        await t.delete(n);
      }
      for (final n in ledgerTables) {
        for (final r in tables[n] as List) {
          await t.insert(n, Map<String, Object?>.from(r as Map));
        }
      }
      if ((await t.rawQuery('PRAGMA foreign_key_check')).isNotEmpty) throw const FormatException('broken backup');
    });
  }

  Future<void> clear() => db.transaction((t) async {
    await t.execute('PRAGMA defer_foreign_keys = ON');
    for (final n in ledgerTables) {
      await t.delete(n);
    }
    await t.insert('accounts', {'bank': null, 'digits': 'cash', 'name': null});
  });
}

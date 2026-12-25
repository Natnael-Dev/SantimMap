import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'calendar.dart';
import 'ledger.dart';
import 'native.dart';
import 'sms_parser.dart';

/// Sums for one stretch of time. Moves between a person's own accounts are
/// neither income nor spending.
class Sums {
  Sums(Iterable<Tx> list) {
    for (final t in list) {
      if (t.isTransfer) {
        // The money stays yours, but the bank's charge for moving it is spent.
        if (!t.isIn && t.fee > 0) {
          spent += t.fee;
          fees += t.fee;
          byCat.update('transfer', (v) => v + t.fee, ifAbsent: () => t.fee);
        }
        continue;
      }
      if (t.isIn) {
        income += t.amount;
      } else {
        spent += t.total;
        fees += t.fee;
        byCat.update(t.cat ?? 'unsorted', (v) => v + t.total, ifAbsent: () => t.total);
      }
    }
  }
  int income = 0, spent = 0, fees = 0;
  final Map<String, int> byCat = {};
}

/// Money that moved with no message: the bank's balance jumped by [amount].
typedef Gap = ({Tx tx, int amount});
typedef Pair = ({Tx from, Tx to});

class CustomCat {
  const CustomCat(this.id, this.name, this.color);
  final String id, name;
  final int color;
}

const spendCats = ['home', 'food', 'family', 'shopping', 'phone', 'transport', 'health', 'other'];
const incomeCats = ['salary', 'business', 'gift', 'otherIn'];

class Store extends ChangeNotifier {
  Store(this.ledger, this.native, {DateTime Function()? clock}) : now = clock ?? DateTime.now;
  final Ledger ledger;
  final Native native;
  final DateTime Function() now;

  List<Account> accounts = [];
  List<Tx> txs = []; // Newest first, without deleted ones.
  List<Issue> issues = [];
  List<Debt> debts = [];
  List<CustomCat> customCats = [];
  Map<String, String> _kv = {};
  Map<int, int> balances = {};
  List<Gap> gaps = [];
  List<Pair> pairs = [];
  List<Tx> toCheck = [];
  late Period period;
  late Sums month;
  bool smsAllowed = false, syncing = false, syncFailed = false;
  Future<void> Function()? undo;
  Timer? _undoTimer;

  bool get am => _kv['lang'] == 'am';
  String get lang => _kv['lang'] ?? 'en';
  String get theme => _kv['theme'] ?? 'system';
  bool get ethiopian => _kv['calendar'] == 'eth';
  bool get onboarded => _kv['onboarded'] == '1';
  bool get useSms => _kv['sms'] == '1';
  bool get lock => _kv['lock'] == '1';
  bool get hideMoney => _kv['hide'] == '1';
  bool get notifications => _kv['notify'] == '1';
  int? get limit => int.tryParse(_kv['limit'] ?? '');
  Map<String, int> get caps => Map<String, int>.from(jsonDecode(_kv['caps'] ?? '{}') as Map);
  Map<String, Bank> get extraSenders => (jsonDecode(_kv['senders'] ?? '{}') as Map<String, Object?>).map((k, v) => MapEntry(k, Bank.byName(v as String)!));
  Set<String> get _dismissed => {...(jsonDecode(_kv['dismissed'] ?? '[]') as List).cast<String>()};

  int get balance => balances.values.fold(0, (a, b) => a + b);
  int? get left => limit == null ? null : limit! - month.spent;
  int get daysLeft => max(1, period.daysLeft(now()));

  /// Never more than the money actually held.
  int? get perDay => left == null ? null : max(0, min(left!, balance)) ~/ daysLeft ~/ 100 * 100;
  List<Tx> get monthTxs => [
    for (final t in txs)
      if (period.contains(t.at)) t,
  ];
  List<Tx> get unsorted => [
    for (final t in txs)
      if (!t.isIn && t.cat == null && period.contains(t.at)) t,
  ];
  int get attention => issues.length + toCheck.length + gaps.length + pairs.length;
  Account account(int id) => accounts.firstWhere((a) => a.id == id);
  Account get cash => accounts.firstWhere((a) => a.bank == null);
  List<String> get catIds => [...spendCats.take(7), ...customCats.map((c) => c.id), 'other'];

  Future<void> load() async {
    _kv = await ledger.kv();
    accounts = await ledger.accounts();
    issues = await ledger.issues();
    debts = await ledger.debts();
    customCats = [for (final r in await ledger.db.query('cats', orderBy: 'name')) CustomCat(r['id'] as String, r['name'] as String, r['color'] as int)];
    final all = await ledger.txs();
    txs = [
      for (final t in all)
        if (!t.hidden) t,
    ];
    period = Period.of(now(), ethiopian: ethiopian);
    month = Sums(monthTxs);
    _balances(all);
    _pairs();
    notifyListeners();
    unawaited(_widget());
  }

  void _balances(List<Tx> all) {
    balances = {};
    gaps = [];
    toCheck = [];
    final skip = _dismissed;
    for (final a in accounts) {
      final list = [
        for (final t in all)
          if (t.accountId == a.id) t,
      ]..sort((x, y) => x.seq != y.seq ? x.seq.compareTo(y.seq) : x.id.compareTo(y.id));
      int? known;
      var sum = a.opening;
      for (final t in list) {
        // A deleted payment still moved the bank's balance, but not our own sums.
        var agrees = false;
        if (t.balance != null) {
          if (known != null) {
            final jump = t.balance! - (known + t.signed);
            agrees = jump == 0;
            if (jump != 0 && !skip.contains('gap${t.id}')) gaps.add((tx: t, amount: jump));
          }
          known = t.balance;
        } else if (known != null) {
          if (!t.hidden) known += t.signed;
        } else if (!t.hidden) {
          sum += t.signed;
        }
        if (t.sms && !t.hidden && !t.checked && (t.warning != null || (!t.known && !agrees))) toCheck.add(t);
      }
      balances[a.id] = known ?? sum;
    }
    gaps.sort((a, b) => b.tx.seq.compareTo(a.tx.seq));
    toCheck.sort((a, b) => b.seq.compareTo(a.seq));
  }

  void _pairs() {
    pairs = [];
    final skip = _dismissed, used = <int>{};
    final ins = [
      for (final t in txs)
        if (t.isIn && t.cat == null && t.sms) t,
    ];
    for (final o in txs) {
      if (o.isIn || o.cat != null || !o.sms) continue;
      final m = ins
          .where((i) => i.amount == o.amount && i.accountId != o.accountId && !used.contains(i.id) && (i.seq - o.seq).abs() <= 1800000 && !skip.contains('pair${o.id}-${i.id}'))
          .firstOrNull;
      if (m == null) continue;
      used.add(m.id);
      pairs.add((from: o, to: m));
    }
  }

  Future<void> set(String k, String v) async {
    await ledger.put(k, v);
    await load();
  }

  Future<void> dismiss(String id) => set('dismissed', jsonEncode([..._dismissed, id]));

  Future<void>? _sync;

  /// Reads new messages from the phone's inbox. The inbox is the source, so a
  /// payment that came while the app was closed is never lost.
  Future<void> sync({bool all = false}) => _sync ??= _doSync(all).whenComplete(() => _sync = null);

  /// Android can announce a message before it is in the inbox, by many seconds on
  /// a slow phone. So look again a little later. [found] gets the new payments.
  Future<void> syncAfterSms({Future<void> Function(List<Tx>)? found, List<int> waits = const [0, 5000, 10000]}) async {
    final seen = {for (final t in txs) t.id};
    for (final w in waits) {
      await Future<void>.delayed(Duration(milliseconds: w));
      await sync();
      final fresh = [
        for (final t in txs)
          if (t.sms && seen.add(t.id)) t,
      ];
      if (fresh.isNotEmpty) await found?.call(fresh);
    }
  }

  Future<void> _doSync(bool all) async {
    smsAllowed = await native.canReadSms();
    if (!smsAllowed || !useSms) return notifyListeners();
    syncing = true;
    syncFailed = false;
    notifyListeners();
    try {
      final cursor = int.tryParse(_kv['cursor'] ?? '');
      // A message dated in the future (wrong phone clock) must not hide later ones.
      final today = now().millisecondsSinceEpoch;
      final since = all
          ? 0
          : cursor == null
          ? now().subtract(const Duration(days: 92)).millisecondsSinceEpoch
          : min(cursor, today) - const Duration(days: 3).inMilliseconds;
      final extra = extraSenders;
      final got = await native.readInbox([for (final b in Bank.values) ...b.senders.map(normalSender), ...extra.keys], since);
      await ledger.ingest(got, extraSenders: extra);
      if (got.isNotEmpty) await ledger.put('cursor', '${min(today, got.map((m) => m.at).fold(cursor ?? 0, max))}');
    } catch (_) {
      // The cursor has not moved, so the next try reads the same messages.
      syncFailed = true;
    } finally {
      syncing = false;
      await load();
    }
  }

  Future<void> addSender(String name, Bank bank) async {
    await set('senders', jsonEncode({...extraSenders.map((k, v) => MapEntry(k, v.name)), normalSender(name): bank.name}));
    await sync(all: true);
  }

  Future<void> _change(Future<void> Function() act, Future<void> Function() back) async {
    await act();
    undo = () async {
      undo = null;
      await back();
      await load();
    };
    _undoTimer?.cancel();
    _undoTimer = Timer(const Duration(seconds: 6), () {
      undo = null;
      notifyListeners();
    });
    await load();
  }

  Future<void> sort(Tx t, String? cat) => _change(() => ledger.edit(t.id, {'cat': cat}), () => ledger.edit(t.id, {'cat': t.cat}));

  Future<void> remove(Tx t) => _change(() => ledger.remove(t), () async {
    if (t.sms) return ledger.edit(t.id, {'hidden': 0});
    await ledger.addManual(accountId: t.accountId, isIn: t.isIn, amount: t.amount, cat: t.cat, party: t.party, note: t.note, at: t.at);
  });

  Future<void> always(Tx t, String cat) async {
    await ledger.edit(t.id, {'cat': cat});
    await ledger.learn(t.party!, cat);
    await load();
  }

  Future<void> add({required int accountId, required bool isIn, required int amount, String? cat, String? party, DateTime? at}) async {
    late int id;
    await _change(
      () async => id = await ledger.addManual(accountId: accountId, isIn: isIn, amount: amount, cat: cat, party: party, at: at ?? now()),
      () => ledger.db.delete('txs', where: 'id = ?', whereArgs: [id]),
    );
  }

  Future<void> rename(Tx t, String? party) async {
    await ledger.edit(t.id, {'user_party': (party ?? '').trim().isEmpty ? null : party!.trim()});
    await load();
  }

  Future<void> confirm(Tx t) async {
    await ledger.edit(t.id, {'checked': 1});
    await load();
  }

  /// The person's own reading of a message wins over the app's.
  Future<void> correct(Tx t, {required bool isIn, required int total}) async {
    await ledger.edit(t.id, {'is_in': isIn ? 1 : 0, 'amount': total, 'fee': 0, 'checked': 1, 'cat': t.isIn == isIn ? t.cat : null});
    await load();
  }

  Future<void> settle(Issue i, {bool? isIn, int? amount}) async {
    await ledger.settleIssue(i, isIn: isIn, amount: amount);
    await load();
  }

  Future<void> joinPair(Pair p) async {
    await ledger.edit(p.from.id, {'cat': 'transfer'});
    await ledger.edit(p.to.id, {'cat': 'transfer'});
    await load();
  }

  /// Records the missing payment just before the message that revealed it.
  Future<void> fillGap(Gap g) async {
    await ledger.addManual(accountId: g.tx.accountId, isIn: g.amount > 0, amount: g.amount.abs(), at: DateTime.fromMillisecondsSinceEpoch(g.tx.seq - 1000));
    await load();
  }

  Future<void> setCap(String cat, int? v) {
    final c = caps;
    v == null || v <= 0 ? c.remove(cat) : c[cat] = v;
    return set('caps', jsonEncode(c));
  }

  Future<void> setCashBalance(int v) async {
    final opening = cash.opening + v - (balances[cash.id] ?? 0);
    await ledger.db.update('accounts', {'opening': opening}, where: 'id = ?', whereArgs: [cash.id]);
    await load();
  }

  Future<void> nameAccount(Account a, String name) async {
    await ledger.db.update('accounts', {'name': name.trim().isEmpty ? null : name.trim()}, where: 'id = ?', whereArgs: [a.id]);
    await load();
  }

  Future<void> addCat(String name, int color) async {
    await ledger.db.insert('cats', {'id': 'c${now().microsecondsSinceEpoch}', 'name': name.trim(), 'color': color});
    await load();
  }

  Future<void> removeCat(String id) async {
    await ledger.db.transaction((t) async {
      await t.update('txs', {'cat': null}, where: 'cat = ?', whereArgs: [id]);
      await t.delete('rules', where: 'cat = ?', whereArgs: [id]);
      await t.delete('cats', where: 'id = ?', whereArgs: [id]);
    });
    await setCap(id, null);
  }

  Future<void> addDebt(String person, int amount, String? note) async {
    await ledger.db.insert('debts', {'person': person.trim(), 'amount': amount, 'at': now().millisecondsSinceEpoch, 'note': note});
    await load();
  }

  Future<void> removeDebt(Debt d) async {
    await ledger.db.delete('debts', where: 'id = ?', whereArgs: [d.id]);
    await load();
  }

  Map<String, int> get people {
    final m = <String, int>{};
    for (final d in debts) {
      m.update(d.person, (v) => v + d.amount, ifAbsent: () => d.amount);
    }
    return m;
  }

  String csv() {
    // A leading = + - or @ would run as a formula in a spreadsheet.
    String q(Object? v) {
      var s = '${v ?? ''}';
      if (RegExp(r'^[=+\-@\t\r]').hasMatch(s)) s = "'$s";
      return '"${s.replaceAll('"', '""')}"';
    }

    String n(int s) => '${s ~/ 100}.${(s % 100).toString().padLeft(2, '0')}';
    return [
      'date,direction,amount,charges,total,account,name,category,reference,note',
      for (final t in txs)
        [
          t.at.toIso8601String().substring(0, 19),
          t.isIn ? 'in' : 'out',
          n(t.amount),
          n(t.fee),
          n(t.total),
          q(account(t.accountId).bank?.label ?? 'Cash'),
          q(t.party),
          q(customCats.where((c) => c.id == t.cat).firstOrNull?.name ?? t.cat),
          q(t.ref),
          q(t.note),
        ].join(','),
    ].join('\r\n');
  }

  Future<void> restore(Map<String, Object?> data) async {
    await ledger.restore(data);
    await load();
  }

  Future<void> clear() async {
    await ledger.clear();
    await load();
  }

  Future<void> _widget() async {
    try {
      await native.setWidget(hideMoney || lock ? '' : '$balance', '${perDay ?? ''}');
    } catch (_) {
      // The home-screen widget is optional.
    }
  }

  @override
  void dispose() {
    _undoTimer?.cancel();
    super.dispose();
  }
}

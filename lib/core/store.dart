import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'calendar.dart';
import 'ledger.dart';
import 'native.dart';
import 'sms_parser.dart';
import 'version.dart';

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

/// Goes up when the message reader learns new banks or wordings.
const readerVersion = 2;
const incomeCats = ['salary', 'business', 'gift', 'otherIn'];

class Store extends ChangeNotifier {
  Store(this.ledger, this.native, {DateTime Function()? clock}) : now = clock ?? DateTime.now;
  final Ledger ledger;
  final Native native;
  final DateTime Function() now;

  List<Account> allAccounts = [];
  List<Account> accounts = []; // Without the banks and accounts the person left out.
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
  late Sums month, week, today;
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
  bool get daily => _kv['daily'] != '0';

  /// Minutes after midnight, Ethiopian time (UTC+3).
  int get dailyAt => int.tryParse(_kv['dailyAt'] ?? '') ?? 18 * 60;
  bool get budgetAlerts => _kv['budgetAlert'] != '0';
  bool get notifyAmounts => _kv['notifyAmounts'] != '0';
  bool get widgetAmounts => _kv['widgetAmounts'] == '1';
  int get lockAfter => int.tryParse(_kv['lockAfter'] ?? '') ?? 0;
  bool get sunday => _kv['week'] == 'sun';
  String get cardSpan => _kv['cardSpan'] ?? 'today';
  String get accent => _kv['accent'] ?? 'sun';
  double get textSize => double.tryParse(_kv['scale'] ?? '') ?? 1;
  bool get glass => _kv['glass'] != '0';
  bool shows(String part) => _kv['home_$part'] != '0';
  bool get askedNotify => _kv['askedNotify'] == '1';
  String get alerted => _kv['alerted'] ?? '';

  /// The app cannot see new versions, so it asks the person to look once a month.
  bool get updateRemind => _kv['updateRemind'] != '0';
  bool get updateDue {
    final last = int.tryParse((_kv['update'] ?? '').split(':').last);
    // A clock that was set back must not hide the reminder for years.
    return updateRemind && last != null && now().difference(DateTime.fromMillisecondsSinceEpoch(last)).abs() >= const Duration(days: 30);
  }

  String get updateMark => _kv['update'] ?? '';
  String get updateTold => _kv['updateTold'] ?? '';

  /// Starts the month again: after a look, after "Not now" and after an update.
  Future<void> updateSeen() => set('update', '$appVersion:${now().millisecondsSinceEpoch}');
  Future<void> startUpdateClock() async {
    if (!(_kv['update'] ?? '').startsWith('$appVersion:')) await updateSeen();
  }

  Future<void> checkUpdate() async {
    await updateSeen();
    await native.openLink(updatePage(am: am));
  }

  Set<String> get _off => {...(jsonDecode(_kv['off'] ?? '[]') as List).cast<String>()};
  bool bankOn(Bank b) => !_off.contains('b:${b.name}');
  bool accountOn(Account a) => !_off.contains('a:${a.id}') && (a.bank == null || bankOn(a.bank!));
  Period get thisWeek => Period.week(now(), sunday: sunday);

  /// True while the app itself opened a system screen, such as the file picker.
  bool outside = false;
  Future<T> away<T>(Future<T> Function() f) async {
    outside = true;
    try {
      return await f();
    } finally {
      outside = false;
    }
  }

  int? get limit => int.tryParse(_kv['limit'] ?? '');
  Map<String, int> get caps => Map<String, int>.from(jsonDecode(_kv['caps'] ?? '{}') as Map);
  Map<String, Bank> get extraSenders => {
    for (final e in (jsonDecode(_kv['senders'] ?? '{}') as Map<String, Object?>).entries)
      if (Bank.byName(e.value as String?) case final Bank b) e.key: b,
  };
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
  Account account(int id) => allAccounts.firstWhere((a) => a.id == id);
  Account get cash => allAccounts.firstWhere((a) => a.bank == null);
  List<String> get catIds => [...spendCats.take(7), ...customCats.map((c) => c.id), 'other'];

  Future<void> load() async {
    _kv = await ledger.kv();
    allAccounts = await ledger.accounts();
    accounts = [
      for (final a in allAccounts)
        if (accountOn(a)) a,
    ];
    issues = [
      for (final i in await ledger.issues())
        if (bankOn(i.bank)) i,
    ];
    debts = await ledger.debts();
    customCats = [for (final r in await ledger.db.query('cats', orderBy: 'name')) CustomCat(r['id'] as String, r['name'] as String, r['color'] as int)];
    final ids = {for (final a in accounts) a.id};
    final all = [
      for (final t in await ledger.txs())
        if (ids.contains(t.accountId)) t,
    ];
    txs = [
      for (final t in all)
        if (!t.hidden) t,
    ];
    period = Period.of(now(), ethiopian: ethiopian);
    month = Sums(monthTxs);
    week = sumsOf(thisWeek);
    today = sumsOf(Period.day(now()));
    _balances(all);
    _pairs();
    notifyListeners();
    unawaited(_widget());
  }

  Sums sumsOf(Period p) => Sums(txs.where((t) => p.contains(t.at)));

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
    if (!smsAllowed || !useSms) return load(); // The day may have changed.
    syncing = true;
    syncFailed = false;
    notifyListeners();
    try {
      final newRules = _kv['reader'] != '$readerVersion';
      if (newRules) await ledger.readAgain();
      final cursor = newRules ? null : int.tryParse(_kv['cursor'] ?? '');
      // A message dated in the future (wrong phone clock) must not hide later ones.
      final today = now().millisecondsSinceEpoch;
      final since = all
          ? 0
          : cursor == null
          ? now().subtract(const Duration(days: 92)).millisecondsSinceEpoch
          : min(cursor, today) - const Duration(days: 3).inMilliseconds;
      final extra = extraSenders;
      final got = await native.readInbox([
        for (final b in Bank.values)
          if (bankOn(b)) ...b.senders.map(normalSender),
        for (final e in extra.entries)
          if (bankOn(e.value)) e.key,
      ], since);
      await ledger.ingest(got, extraSenders: extra);
      if (newRules) await ledger.put('reader', '$readerVersion');
      if (got.isNotEmpty) await ledger.put('cursor', '${min(today, got.map((m) => m.at).fold(cursor ?? 0, max))}');
    } catch (_) {
      // The cursor has not moved, so the next try reads the same messages.
      syncFailed = true;
    } finally {
      syncing = false;
      await load();
    }
  }

  Future<void> _setOff(String id, bool on) => set('off', jsonEncode((_off..remove(id)).toList() + [if (!on) id]));

  /// A bank that is left out is not read, and its payments leave every sum.
  /// Nothing is deleted, so putting it back brings everything back.
  Future<void> setBank(Bank b, bool on) async {
    await _setOff('b:${b.name}', on);
    if (!on) return;
    await _sync; // One that is running would move the cursor again.
    await ledger.put('cursor', ''); // Read again what came while it was out.
    await load();
    await sync();
  }

  Future<void> setAccount(Account a, bool on) => _setOff('a:${a.id}', on);

  /// Locks by default, when the phone has a fingerprint, face or PIN to check.
  Future<void> secure() async {
    if (_kv['lock'] == null && await native.hasDeviceLock()) await set('lock', '1');
  }

  Future<void> planDaily() => native.setDaily(daily && onboarded, dailyAt);

  Future<Map<String, String>> rules() async => {for (final r in await ledger.db.query('rules', orderBy: 'party')) r['party'] as String: r['cat'] as String};
  Future<void> removeRule(String party) async {
    await ledger.db.delete('rules', where: 'party = ?', whereArgs: [party]);
    notifyListeners();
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
    // The next message will carry the bank's name for them, not the person's own.
    if (t.parsedParty != null) await ledger.learn(t.parsedParty!, cat);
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
    // Both sides of an own transfer can carry one reference, once in each direction.
    final taken = t.isIn != isIn && t.ref != null && (await ledger.txs()).any((x) => x.id != t.id && x.ref == t.ref && x.isIn == isIn);
    await ledger.edit(t.id, {if (taken) 'ref': null, 'is_in': isIn ? 1 : 0, 'amount': total, 'fee': 0, 'checked': 1, 'cat': t.isIn == isIn ? t.cat : null});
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
      final hidden = hideMoney || (lock && !widgetAmounts);
      await native.setWidget(hidden ? '' : '${today.income}', hidden ? '' : '${today.spent}');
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

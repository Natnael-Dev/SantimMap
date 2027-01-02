import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'calendar.dart';
import 'ledger.dart';
import 'native.dart';
import 'reconcile.dart';
import 'sms_parser.dart';
import 'version.dart';

export 'reconcile.dart' show Gap, Pair;

/// Sums for one stretch of time. Moves between a person's own accounts are
/// neither income nor spending.
class Sums {
  Sums(Iterable<Tx> list) {
    for (final t in list) {
      accounts.add(t.accountId);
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

  /// Whose payments are in the sums. A sum with a hidden account in it is hidden.
  final Set<int> accounts = {};
}

class CustomCat {
  const CustomCat(this.id, this.name, this.color);
  final String id, name;
  final int color;
}

const spendCats = ['home', 'food', 'family', 'shopping', 'phone', 'transport', 'health', 'other'];

/// Goes up when the message reader learns new banks or wordings.
const readerVersion = 5;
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
  List<Tx> _allTxs = []; // As stored, with deleted ones and banks left out.
  List<Issue> _allIssues = [];
  String? _stamp;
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
  int get dailyAt {
    final v = int.tryParse(_kv['dailyAt'] ?? '');
    return v == null || v < 0 || v >= 24 * 60 ? 21 * 60 + 30 : v;
  }

  /// The day in Ethiopia the daily message was last sent for.
  String get dailyTold => _kv['dailyTold'] ?? '';
  bool get budgetAlerts => _kv['budgetAlert'] != '0';
  bool get notifyAmounts => _kv['notifyAmounts'] != '0';
  bool get widgetAmounts => _kv['widgetAmounts'] == '1';
  int get lockAfter => max(0, int.tryParse(_kv['lockAfter'] ?? '') ?? 0);
  bool get sunday => _kv['week'] == 'sun';
  String get cardSpan => _kv['cardSpan'] ?? 'today';
  String get accent => _kv['accent'] ?? 'sun';
  double get textSize {
    final v = double.tryParse(_kv['scale'] ?? '');
    return v == null || !(v >= .8 && v <= 1.5) ? 1 : v;
  }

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

  /// Starts the month again: after a look, after "Not now" and after an update.
  Future<void> updateSeen() => set('update', '$appVersion:${now().millisecondsSinceEpoch}');
  Future<void> startUpdateClock() async {
    if (!(_kv['update'] ?? '').startsWith('$appVersion:')) await updateSeen();
  }

  Future<void> checkUpdate() async {
    await updateSeen();
    await native.openLink(updatePage(am: am));
  }

  /// A setting that is damaged counts as not set. It must never stop the app.
  Set<String> _set(String k) {
    try {
      return {...(jsonDecode(_kv[k] ?? '[]') as List).whereType<String>()};
    } catch (_) {
      return {};
    }
  }

  Map<String, Object?> _map(String k) {
    try {
      return Map<String, Object?>.from(jsonDecode(_kv[k] ?? '{}') as Map);
    } catch (_) {
      return {};
    }
  }

  Set<String> get _off => _set('off');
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

  int? get limit {
    final v = int.tryParse(_kv['limit'] ?? '');
    return v == null || v <= 0 ? null : v;
  }

  Map<String, int> get caps => {
    for (final e in _map('caps').entries)
      if (e.value case final int v when v > 0) e.key: v,
  };
  Map<String, Bank> get extraSenders => {
    for (final e in _map('senders').entries)
      if (e.value case final String n)
        if (Bank.byName(n) case final Bank b) e.key: b,
  };
  Set<String> get _dismissed => _set('dismissed');

  // What may be seen. [hideMoney] covers everything for now and leaves the
  // choices for one account, the week and the month as they are.
  Set<String> get _masked => _set('masked');
  bool get hideWeek => _kv['hideWeek'] == '1';
  bool get hideMonth => _kv['hideMonth'] == '1';

  /// The choice for this account alone, whatever the switch for all says.
  bool accountMasked(int id) => _masked.contains('$id');
  bool hidesAccount(int id) => hideMoney || accountMasked(id);

  /// A sum hides when any account in it does. Otherwise a hidden amount could be
  /// worked out from the sum and the accounts that still show.
  bool hidesSum(Sums x) => hideMoney || x.accounts.any(accountMasked);
  bool get hidesWeek => hideWeek || hidesSum(week);
  bool get hidesMonth => hideMonth || hidesSum(month);
  bool get hidesToday => hidesSum(today);

  /// The advice for each day also uses the money held.
  bool get hidesPerDay => hidesMonth || accounts.any((a) => accountMasked(a.id));
  bool hidesBank(Bank b) => hideMoney || allAccounts.any((a) => a.bank == b && accountMasked(a.id));

  Future<void> maskAccount(int id, bool on) => set('masked', jsonEncode([..._masked.where((x) => x != '$id'), if (on) '$id']));

  /// True when [list] holds payments of a week or month that is hidden.
  bool touchesHidden(Iterable<Tx> list) => list.any((t) => (hideWeek && thisWeek.contains(t.at)) || (hideMonth && period.contains(t.at)));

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

  /// Reads the database again, but only when something in it changed.
  Future<void> load() async {
    final stamp = await ledger.stamp();
    if (stamp != _stamp) {
      _kv = await ledger.kv();
      allAccounts = await ledger.accounts();
      _allIssues = await ledger.issues();
      debts = await ledger.debts();
      customCats = [for (final r in await ledger.db.query('cats', orderBy: 'name')) CustomCat(r['id'] as String, r['name'] as String, r['color'] as int)];
      _allTxs = await ledger.txs();
      _stamp = stamp;
    }
    _derive();
  }

  /// Works everything out from what was read. Also used when only the day or a
  /// setting changed.
  void _derive() {
    accounts = [
      for (final a in allAccounts)
        if (accountOn(a)) a,
    ];
    issues = [
      for (final i in _allIssues)
        if (bankOn(i.bank)) i,
    ];
    final ids = {for (final a in accounts) a.id};
    final all = [
      for (final t in _allTxs)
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
    // Both sides of a pair are equal, so one side that shows would tell the hidden one.
    pairs = [
      for (final p in findPairs(txs, skip: _dismissed))
        if (!accountMasked(p.from.accountId) && !accountMasked(p.to.accountId)) p,
    ];
    notifyListeners();
    unawaited(_widget());
  }

  Sums sumsOf(Period p) => Sums(txs.where((t) => p.contains(t.at)));

  void _balances(List<Tx> all) {
    final skip = _dismissed, of = <int, List<Tx>>{};
    for (final t in all) {
      of.putIfAbsent(t.accountId, () => []).add(t);
    }
    balances = {};
    gaps = [];
    toCheck = [];
    for (final a in accounts) {
      final list = of[a.id] ?? const <Tx>[], r = check(list, opening: a.opening);
      balances[a.id] = r.balance;
      gaps.addAll(r.gaps.where((g) => !skip.contains('gap${g.tx.id}')));
      toCheck.addAll(list.where((t) => t.sms && !t.hidden && !t.checked && (t.warning != null || (!t.known && !r.agrees.contains(t.id)))));
    }
    gaps.sort((a, b) => b.tx.seq.compareTo(a.tx.seq));
    toCheck.sort((a, b) => b.seq.compareTo(a.seq));
  }

  /// Payments are not read again for a setting.
  Future<void> set(String k, String v) async {
    await ledger.put(k, v);
    _kv = {..._kv, k: v};
    _derive();
    // Messages that are already on the screen may hold what is hidden now.
    if (k == 'masked' || (v == '1' && const {'hide', 'hideWeek', 'hideMonth'}.contains(k))) unawaited(native.clearNotices());
  }

  Future<void> dismiss(String id) => set('dismissed', jsonEncode([..._dismissed, id]));

  Future<void>? _sync;
  bool _syncAll = false;

  /// Reads new messages from the phone's inbox. The inbox is the source, so a
  /// payment that came while the app was closed is never lost.
  /// Ends when nothing is being read any more.
  Future<void> settled() async => _sync;

  Future<void> sync({bool all = false}) async {
    // A short read that is running does not stand in for reading everything.
    while (all && _sync != null && !_syncAll) {
      await _sync;
    }
    if (_sync == null) _syncAll = all;
    await (_sync ??= _doSync(all).whenComplete(() => _sync = null));
  }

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
      final stored = int.tryParse(_kv['cursor'] ?? ''), cursor = newRules ? null : stored;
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
      await ledger.ingest(got, extraSenders: extra, old: cursor == null || all);
      if (newRules) await ledger.put('reader', '$readerVersion');
      final next = got.isEmpty ? null : min(today, got.map((m) => m.at).fold(cursor ?? 0, max));
      if (next != null && next != stored) await ledger.put('cursor', '$next');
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

  /// Today in Ethiopia, which is not always today on the phone.
  Sums get todayInEthiopia => sumsOf(Period.dayInEthiopia(now()));

  /// The ledger was damaged and rebuilt. True until the person has read about it.
  bool get recovered => _kv['recovered'] == '1';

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
    // The next message will carry the bank's name for them, not the person's own.
    await ledger.learn(t.party!, cat, alsoParty: t.parsedParty, id: t.id);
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
    await ledger.joinPair(p.from.id, p.to.id);
    await load();
  }

  /// Records the missing payment just before the message that revealed it.
  Future<void> fillGap(Gap g) async {
    const just = Duration(milliseconds: 1);
    await ledger.addManual(accountId: g.tx.accountId, isIn: g.amount > 0, amount: g.amount.abs(), at: g.tx.at.subtract(just), seq: g.tx.seq - 1);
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
    await _sync;
    await ledger.restore(data);
    await load();
  }

  Future<void> clear() async {
    await _sync; // One that is running would write messages back.
    await ledger.clear();
    await load();
  }

  Future<void> _widget() async {
    try {
      final hidden = hidesToday || (lock && !widgetAmounts);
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

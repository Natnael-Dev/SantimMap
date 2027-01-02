/// Checks the payments against the balances the bank wrote.
library;

import 'dart:math';

import 'ledger.dart';

/// Money that moved with no message: the bank's balance jumped by [amount].
typedef Gap = ({Tx tx, int amount});
typedef Pair = ({Tx from, Tx to});

/// The balance after [t], when it was [known] before.
int? _next(int? known, Tx t) => t.balance ?? (known == null || t.hidden ? known : known + t.signed);

bool _breaks(int? known, Tx t) => known != null && t.balance != null && known + t.signed != t.balance;

int _count(Iterable<Tx> list, [int? known]) {
  var n = 0;
  for (final t in list) {
    if (_breaks(known, t)) n++;
    known = _next(known, t);
  }
  return n;
}

/// A payment is missing, or two messages came in the wrong order: the balances
/// can fit both. So a message never moves against the time written in it, and the
/// newest, which no later balance confirms, needs a reason to move.
bool _mayBeBefore(Tx late, Tx t, {required bool last}) {
  final written = late.at.millisecondsSinceEpoch != late.seq;
  if (written && late.at.isAfter(t.at)) return false;
  return !last || (written && late.at.isBefore(t.at)) || late.seq - t.seq < 120000;
}

/// The network can deliver messages in the wrong order. A later one is moved
/// forward only when the bank's own balances then agree better than before.
List<Tx> _repair(List<Tx> sorted) {
  final l = [...sorted];
  int? known;
  for (var i = 0; i < l.length; i++) {
    if (_breaks(known, l[i])) {
      for (var j = i + 1; j < min(i + 8, l.length); j++) {
        final late = l[j];
        if (late.seq - l[i].seq > const Duration(days: 3).inMilliseconds) break;
        if (late.balance == null || _breaks(known, late) || !_mayBeBefore(late, l[i], last: j == l.length - 1)) continue;
        // One more is counted, because its check depends on the order before it.
        final now = l.sublist(i, min(j + 2, l.length)), moved = [late, ...now.where((t) => t != late)];
        if (_count(moved, known) < _count(now, known)) {
          l
            ..removeAt(j)
            ..insert(i, late);
          break;
        }
      }
    }
    known = _next(known, l[i]);
  }
  return l;
}

/// Nothing before tells which message is the first of an account. So when the
/// balances do not fit, one that came at nearly the same time may go first.
List<Tx> _order(List<Tx> sorted) {
  var best = _repair(sorted), n = _count(best);
  final i = sorted.indexWhere((t) => t.balance != null);
  if (n == 0 || i < 0) return best;
  for (var j = i + 1; j < min(i + 8, sorted.length); j++) {
    final late = sorted[j];
    if (late.balance == null || !_mayBeBefore(late, sorted[i], last: true)) continue;
    final other = _repair(
          [...sorted]
            ..removeAt(j)
            ..insert(i, late),
        ),
        m = _count(other);
    if (m < n) (best, n) = (other, m);
  }
  return best;
}

/// True when [l] has no message without a time of its own, and puts none before
/// another that came long before it.
bool _sameTime(List<Tx> l) {
  var last = 0;
  for (final t in l.where((t) => t.balance != null)) {
    if (t.at.millisecondsSinceEpoch == t.seq || last - t.seq >= 120000) return false;
    last = max(last, t.seq);
  }
  return true;
}

/// One account's payments in the order they happened. That is the order they
/// arrived in, unless the times in the messages fit the bank's balances better.
List<Tx> bankOrder(Iterable<Tx> list) {
  int by(int a, int b, Tx x, Tx y) => a != b ? a.compareTo(b) : (x.seq != y.seq ? x.seq.compareTo(y.seq) : x.id.compareTo(y.id));
  final arrived = _order([...list]..sort((x, y) => by(x.seq, y.seq, x, y)));
  final n = _count(arrived);
  final written = _order([...list]..sort((x, y) => by(x.at.millisecondsSinceEpoch, y.at.millisecondsSinceEpoch, x, y)));
  if (_count(written) < n) return written;
  // Two that cancel out fit in both orders. The times in them decide only when
  // they came at nearly the same time, because a bank can write a wrong time.
  return n == 0 && _count(written) == 0 && _sameTime(written) ? written : arrived;
}

typedef Checked = ({int balance, List<Gap> gaps, Set<int> agrees});

/// The money in one account now, the jumps no message explains, and the payments
/// the bank's balance confirms.
Checked check(Iterable<Tx> list, {required int opening}) {
  final gaps = <Gap>[], agrees = <int>{};
  int? known;
  var sum = opening;
  for (final t in bankOrder(list)) {
    if (known != null && t.balance != null) {
      // A deleted payment still moved the bank's balance, but not our own sums.
      final jump = t.balance! - (known + t.signed);
      jump == 0 ? agrees.add(t.id) : gaps.add((tx: t, amount: jump));
    }
    if (known == null && t.balance == null && !t.hidden) sum += t.signed;
    known = _next(known, t);
  }
  return (balance: known ?? sum, gaps: gaps, agrees: agrees);
}

/// Money that left one account and came into another within half an hour. The
/// closest in time belong together. The person is asked about each pair.
List<Pair> findPairs(Iterable<Tx> txs, {Set<String> skip = const {}}) {
  final ins = <int, List<Tx>>{};
  for (final t in txs) {
    if (t.isIn && t.cat == null && t.sms) ins.putIfAbsent(t.amount, () => []).add(t);
  }
  final all = [
    for (final o in txs)
      if (!o.isIn && o.cat == null && o.sms)
        for (final i in ins[o.amount] ?? const <Tx>[])
          if (i.accountId != o.accountId && (i.seq - o.seq).abs() <= 1800000 && !skip.contains('pair${o.id}-${i.id}')) (from: o, to: i),
  ];
  int gap(Pair p) => (p.from.seq - p.to.seq).abs();
  all.sort((a, b) => gap(a) != gap(b) ? gap(a).compareTo(gap(b)) : a.from.id.compareTo(b.from.id));
  final used = <int>{}, found = <Pair>[];
  for (final p in all) {
    if (used.contains(p.from.id) || used.contains(p.to.id)) continue;
    used.addAll([p.from.id, p.to.id]);
    found.add(p);
  }
  return found..sort((a, b) => b.from.seq.compareTo(a.from.seq));
}

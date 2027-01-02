import 'package:flutter/material.dart';

import '../../core/calendar.dart';
import '../../core/ledger.dart';
import '../../core/money.dart';
import '../../core/store.dart';
import '../kit.dart';

class CheckPage extends StatelessWidget {
  const CheckPage({super.key});
  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c);
    // [even] when the app does not know the answer: then no button stands out.
    Widget two(String a, VoidCallback fa, String b, VoidCallback fb, {bool even = false}) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        children: [
          Expanded(child: Big(a, fa, quiet: true)),
          const SizedBox(width: 10),
          Expanded(child: Big(b, fb, quiet: even)),
        ],
      ),
    );
    Widget quote(String t, bool hidden) => Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Look.of(c).line, borderRadius: BorderRadius.circular(16)),
      child: Text(s.hid(t, hidden), style: const TextStyle(fontSize: 14, height: 1.45)),
    );
    String acc(Tx t) => s.accountName(s.account(t.accountId));
    Future<int?> amount(int? v) async => v ?? await askAmount(c, s.t('amount'));
    return SubPage(
      title: s.t(s.attention == 0 ? 'allChecked' : 'Check'),
      children: [
        if (s.attention == 0) const Icon(Icons.task_alt_rounded, size: 64),
        for (final i in s.issues)
          Paper(
            key: ValueKey('i${i.id}'),
            title: '${i.bank.label}, ${s.day(i.at)} ${clock(i.at)}',
            trailing: BankLogo(i.bank, size: 32),
            children: [
              Text(s.t('r_${i.reason}'), style: const TextStyle(fontWeight: FontWeight.w700)),
              quote(i.body, s.hidesBank(i.bank)),
              two(
                '↑ ${s.t('isOut')}',
                () async {
                  final v = await amount(i.amount);
                  if (v != null) await s.settle(i, isIn: false, amount: v);
                },
                '↓ ${s.t('isIn')}',
                () async {
                  final v = await amount(i.amount);
                  if (v != null) await s.settle(i, isIn: true, amount: v);
                },
                even: true,
              ),
              TextButton(
                onPressed: () => s.settle(i),
                child: Text(s.t(i.reason == 'byHand' ? 'haveIt' : 'notPay'), style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        for (final t in s.toCheck)
          Paper(
            key: ValueKey('t${t.id}'),
            title: '${acc(t)}, ${s.day(t.at)} ${clock(t.at)}',
            trailing: BankLogo(s.account(t.accountId).bank, size: 32),
            children: [
              Text(s.t(t.warning == null ? 'newLayout' : 'w_${t.warning}'), style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: Money(t.total, isIn: t.isIn, size: 26, hidden: s.hidesAccount(t.accountId)),
              ),
              if (t.fee > 0) Line(s.t('charges'), s.hid(fmt(t.fee), s.hidesAccount(t.accountId))),
              if (t.party != null) Line(s.t('name'), t.party!),
              if (t.body != null) quote(t.body!, s.hidesAccount(t.accountId)),
              two(s.t('wrong'), () => _correct(c, s, t), s.t('right'), () => s.confirm(t)),
            ],
          ),
        for (final p in s.pairs)
          Paper(
            key: ValueKey('p${p.from.id}'),
            title: '${acc(p.from)} / ${acc(p.to)}',
            children: [
              Text(s.t('pair'), style: const TextStyle(fontWeight: FontWeight.w700)),
              Line('${acc(p.from)}, ${clock(p.from.at)}', '', child: Money(p.from.amount, isIn: false, hidden: s.hidesAccount(p.from.accountId) || s.hidesAccount(p.to.accountId))),
              Line('${acc(p.to)}, ${clock(p.to.at)}', '', child: Money(p.to.amount, isIn: true, hidden: s.hidesAccount(p.from.accountId) || s.hidesAccount(p.to.accountId))),
              two(s.t('no'), () => s.dismiss('pair${p.from.id}-${p.to.id}'), s.t('yes'), () => s.joinPair(p)),
            ],
          ),
        for (final g in s.gaps)
          Paper(
            key: ValueKey('g${g.tx.id}'),
            title: '${acc(g.tx)}, ${s.day(g.tx.at)} ${clock(g.tx.at)}',
            trailing: BankLogo(s.account(g.tx.accountId).bank, size: 32),
            children: [
              Text(s.t('gap'), style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: Money(g.amount.abs(), isIn: g.amount > 0, size: 24, hidden: s.hidesAccount(g.tx.accountId)),
              ),
              two(s.t('skip'), () => s.dismiss('gap${g.tx.id}'), s.t('addIt'), () => s.fillGap(g)),
            ],
          ),
      ],
    );
  }

  Future<void> _correct(BuildContext c, Store s, Tx t) async {
    final isIn = await showDialog<bool>(
      context: c,
      builder: (d) => AlertDialog(
        title: Text(s.t('wrong')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [Big('↑ ${s.t('isOut')}', () => Navigator.pop(d, false)), const SizedBox(height: 10), Big('↓ ${s.t('isIn')}', () => Navigator.pop(d, true))],
        ),
      ),
    );
    if (isIn == null || !c.mounted) return;
    final v = await askAmount(c, s.t('total'), initial: s.hidesAccount(t.accountId) ? null : t.total);
    if (v != null) await s.correct(t, isIn: isIn, total: v);
  }
}

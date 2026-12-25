import 'dart:math';

import 'package:flutter/material.dart';

import '../core/calendar.dart';
import '../core/ledger.dart';
import '../core/money.dart';
import '../core/store.dart';
import 'bank_card.dart';
import 'home.dart';
import 'kit.dart';

class AccountsPage extends StatelessWidget {
  const AccountsPage({super.key});
  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c);
    return SubPage(
      title: s.t('Accounts'),
      children: [
        for (final a in s.accounts)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BankCard(account: a, onEye: () => s.set('hide', s.hideMoney ? '0' : '1')),
                Wrap(
                  children: [
                    TextButton.icon(
                      onPressed: () async {
                        final v = await askText(c, s.t('name'), initial: s.accountName(a));
                        if (v != null) await s.nameAccount(a, v);
                      },
                      icon: Icon(Icons.edit_outlined, size: 18, color: Look.of(c).onGround),
                      label: Text(s.t('name'), style: TextStyle(color: Look.of(c).onGround)),
                    ),
                    if (a.bank == null)
                      TextButton.icon(
                        onPressed: () async {
                          final v = await askAmount(c, s.t('cashHave'), initial: max(0, s.balances[a.id] ?? 0), zero: true);
                          if (v != null) await s.setCashBalance(v);
                        },
                        icon: Icon(Icons.payments_outlined, size: 18, color: Look.of(c).onGround),
                        label: Text(s.t('cashHave'), style: TextStyle(color: Look.of(c).onGround)),
                      ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class SortPage extends StatefulWidget {
  const SortPage({super.key});
  @override
  State<SortPage> createState() => _SortPageState();
}

class _SortPageState extends State<SortPage> {
  bool always = false;
  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c), x = s.unsorted.firstOrNull;
    if (x == null) {
      return SubPage(
        title: s.t('allSorted'),
        bottom: Big(s.t('done'), () => Navigator.pop(c), onGround: true),
        children: [
          Paper(title: s.t('Where'), children: [FlowBars(s.month)]),
        ],
      );
    }
    return SubPage(
      title: '${s.unsorted.length} ${s.t('toSort')}',
      children: [
        Paper(
          title: '${s.day(x.at)}, ${clock(x.at)}',
          children: [
            Align(alignment: Alignment.centerLeft, child: Money(x.total, isIn: false, size: 38)),
            Line(s.title(x), s.accountName(s.account(x.accountId))),
            const SizedBox(height: 8),
          ],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.t('what'),
                style: TextStyle(color: Look.of(c).onGround, fontSize: 20, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              StampPicker(
                isIn: false,
                value: null,
                onPick: (id) {
                  always && x.party != null && id != 'transfer' ? s.always(x, id) : s.sort(x, id);
                  setState(() => always = false);
                },
              ),
              if (x.party != null)
                Material(
                  color: Colors.transparent,
                  child: CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    activeColor: ink,
                    checkColor: Colors.white,
                    side: BorderSide(color: Look.of(c).onGround, width: 2),
                    value: always,
                    onChanged: (v) => setState(() => always = v!),
                    title: Text('${s.t('always')} ${x.party}', style: TextStyle(color: Look.of(c).onGround)),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class WherePage extends StatefulWidget {
  const WherePage({super.key});
  @override
  State<WherePage> createState() => _WherePageState();
}

class _WherePageState extends State<WherePage> {
  Period? p;
  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c), g = Look.of(c).onGround, e = s.ethiopian;
    final cur = p ?? s.period;
    Sums of(Period q) => Sums(s.txs.where((t) => q.contains(t.at)));
    final sums = of(cur);
    final cats = sums.byCat.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final months = [s.period];
    while (months.length < 6) {
      months.add(months.last.step(-1, ethiopian: e));
    }
    final all = [for (final m in months.reversed) (m, of(m))];
    final top = all.fold(1, (v, m) => max(v, max(m.$2.income, m.$2.spent)));
    return SubPage(
      title: s.t('Where'),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              tooltip: monthLabel(
                cur.step(-1, ethiopian: e),
                am: s.am,
                ethiopian: e,
              ),
              onPressed: () => setState(() => p = cur.step(-1, ethiopian: e)),
              icon: Icon(Icons.chevron_left, color: g),
            ),
            SizedBox(
              width: 190,
              child: Text(
                monthLabel(cur, am: s.am, ethiopian: e),
                textAlign: TextAlign.center,
                style: TextStyle(color: g, fontSize: 18, fontWeight: FontWeight.w700),
              ),
            ),
            IconButton(
              tooltip: s.t('thisMonth'),
              onPressed: cur.contains(s.now()) ? null : () => setState(() => p = cur.step(1, ethiopian: e)),
              icon: Icon(Icons.chevron_right, color: cur.contains(s.now()) ? g.withValues(alpha: .3) : g),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Paper(
          title: '${s.t('in')} / ${s.t('out')}',
          children: [
            FlowBars(sums),
            if (sums.fees > 0) Line(s.t('charges'), s.hideMoney ? '••••' : fmt(sums.fees)),
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(s.t('transferNote'), style: const TextStyle(color: soft, fontSize: 13)),
            ),
          ],
        ),
        Paper(
          title: s.t('out'),
          children: [
            if (cats.isEmpty) Text(s.t('nothing')),
            for (final x in cats)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(s.cat(x.key == 'unsorted' ? null : x.key), style: const TextStyle(fontWeight: FontWeight.w700)),
                        ),
                        Text('${(x.value * 100 / sums.spent).round()}%  ', style: const TextStyle(color: soft, fontSize: 14)),
                        Money(x.value, isIn: false),
                      ],
                    ),
                    const SizedBox(height: 4),
                    FractionallySizedBox(
                      widthFactor: max(.01, x.value / cats.first.value),
                      child: Container(
                        height: 12,
                        decoration: BoxDecoration(
                          color: s.catColor(x.key == 'unsorted' ? null : x.key),
                          border: Border.all(color: ink),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        Paper(
          title: s.t('months'),
          children: [
            SizedBox(
              height: 130,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final (m, v) in all)
                    Expanded(
                      child: Semantics(
                        label: '${monthLabel(m, am: s.am, ethiopian: e)}: ${s.t('in')} ${s.hideMoney ? '' : whole(v.income)}, ${s.t('out')} ${s.hideMoney ? '' : whole(v.spent)}',
                        button: true,
                        excludeSemantics: true,
                        child: InkWell(
                          onTap: () => setState(() => p = m),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Container(width: 12, height: max(1, 96 * v.income / top), color: moneyIn),
                                  const SizedBox(width: 3),
                                  Container(width: 12, height: max(1, 96 * v.spent / top), color: moneyOut),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                monthLabel(m, am: s.am, ethiopian: e).characters.take(3).toString(),
                                maxLines: 1,
                                textScaler: TextScaler.noScaling,
                                style: TextStyle(fontSize: 13, fontWeight: m.start == cur.start ? FontWeight.w700 : FontWeight.w400),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                for (final i in [true, false]) ...[
                  Container(width: 12, height: 12, color: i ? moneyIn : moneyOut),
                  const SizedBox(width: 6),
                  Text(s.t(i ? 'in' : 'out')),
                  const SizedBox(width: 18),
                ],
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class CheckPage extends StatelessWidget {
  const CheckPage({super.key});
  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c);
    Widget two(String a, VoidCallback fa, String b, VoidCallback fb) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        children: [
          Expanded(child: Big(a, fa, quiet: true)),
          const SizedBox(width: 10),
          Expanded(child: Big(b, fb)),
        ],
      ),
    );
    Widget quote(String t) => Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      color: const Color(0x0D17181C),
      child: Text(s.hideMoney ? '••••' : t, style: const TextStyle(fontSize: 14, height: 1.45)),
    );
    String acc(Tx t) => s.accountName(s.account(t.accountId));
    Future<int?> amount(int? v) async => v ?? await askAmount(c, s.t('amount'));
    return SubPage(
      title: s.t(s.attention == 0 ? 'allChecked' : 'Check'),
      children: [
        if (s.attention == 0) const Icon(Icons.task_alt, size: 64),
        for (final i in s.issues)
          Paper(
            key: ValueKey('i${i.id}'),
            title: '${i.bank.label}, ${s.day(i.at)} ${clock(i.at)}',
            children: [
              Text(s.t('r_${i.reason}'), style: const TextStyle(fontWeight: FontWeight.w700)),
              quote(i.body),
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
              ),
              TextButton(
                onPressed: () => s.settle(i),
                child: Text(
                  s.t('notPay'),
                  style: const TextStyle(color: ink, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        for (final t in s.toCheck)
          Paper(
            key: ValueKey('t${t.id}'),
            title: '${acc(t)}, ${s.day(t.at)} ${clock(t.at)}',
            children: [
              Text(s.t(t.warning == null ? 'newLayout' : 'w_${t.warning}'), style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: Money(t.total, isIn: t.isIn, size: 26),
              ),
              if (t.fee > 0) Line(s.t('charges'), s.hideMoney ? '••••' : fmt(t.fee)),
              if (t.party != null) Line(s.t('name'), t.party!),
              if (t.body != null) quote(t.body!),
              two(s.t('wrong'), () => _correct(c, s, t), s.t('right'), () => s.confirm(t)),
            ],
          ),
        for (final p in s.pairs)
          Paper(
            key: ValueKey('p${p.from.id}'),
            title: '${acc(p.from)} / ${acc(p.to)}',
            children: [
              Text(s.t('pair'), style: const TextStyle(fontWeight: FontWeight.w700)),
              Line('${acc(p.from)}, ${clock(p.from.at)}', '', child: Money(p.from.amount, isIn: false)),
              Line('${acc(p.to)}, ${clock(p.to.at)}', '', child: Money(p.to.amount, isIn: true)),
              two(s.t('no'), () => s.dismiss('pair${p.from.id}-${p.to.id}'), s.t('yes'), () => s.joinPair(p)),
            ],
          ),
        for (final g in s.gaps)
          Paper(
            key: ValueKey('g${g.tx.id}'),
            title: '${acc(g.tx)}, ${s.day(g.tx.at)} ${clock(g.tx.at)}',
            children: [
              Text(s.t('gap'), style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: Money(g.amount.abs(), isIn: g.amount > 0, size: 24),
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
    final v = await askAmount(c, s.t('total'), initial: t.total);
    if (v != null) await s.correct(t, isIn: isIn, total: v);
  }
}

class PeoplePage extends StatelessWidget {
  const PeoplePage({super.key});
  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c);
    final list = s.people.entries.toList()..sort((a, b) => b.value.abs().compareTo(a.value.abs()));
    return SubPage(
      title: s.t('People'),
      bottom: Big(s.t('addDebt'), () => showDialog<void>(context: c, builder: (_) => const _DebtBox()), onGround: true),
      children: [
        if (list.isEmpty) Paper(children: [Text(s.t('peopleHelp'))]),
        for (final p in list)
          Paper(
            key: ValueKey(p.key),
            title: p.key,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      s.t(
                        p.value == 0
                            ? 'even'
                            : p.value > 0
                            ? 'owesMe'
                            : 'iOwe',
                      ),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  if (p.value != 0) Money(p.value.abs(), isIn: p.value > 0, size: 20),
                ],
              ),
              for (final d in s.debts.where((d) => d.person == p.key))
                Row(
                  children: [
                    Expanded(
                      child: Text('${s.day(d.at)}${d.note == null ? '' : ', ${d.note}'}', style: const TextStyle(color: soft, fontSize: 14)),
                    ),
                    Text(s.hideMoney ? '••••' : fmtSigned(d.amount), style: figures(13)),
                    IconButton(
                      tooltip: s.t('del'),
                      onPressed: () async => await confirmBox(c, s.t('del'), '${p.key}, ${fmt(d.amount)} ${s.t('birr')}', s.t('del')) ? s.removeDebt(d) : null,
                      icon: const Icon(Icons.close, size: 18),
                    ),
                  ],
                ),
              if (p.value != 0) Big(s.t('settle'), () => s.addDebt(p.key, -p.value, s.t('even')), quiet: true),
            ],
          ),
      ],
    );
  }
}

class _DebtBox extends StatefulWidget {
  const _DebtBox();
  @override
  State<_DebtBox> createState() => _DebtBoxState();
}

class _DebtBoxState extends State<_DebtBox> {
  final who = TextEditingController(), much = TextEditingController(), note = TextEditingController();
  bool mine = true;
  @override
  void dispose() {
    who.dispose();
    much.dispose();
    note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c), v = parseSantim(much.text) ?? 0, ok = v > 0 && who.text.trim().isNotEmpty;
    Widget field(TextEditingController t, String l, {bool number = false}) => TextField(
      controller: t,
      onChanged: (_) => setState(() {}),
      maxLength: 80,
      keyboardType: number ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
      style: const TextStyle(color: ink),
      decoration: InputDecoration(labelText: l, counterText: ''),
    );
    return AlertDialog(
      scrollable: true,
      title: Text(s.t('addDebt')),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Seg<bool>({true: s.t('owesMe'), false: s.t('iOwe')}, mine, (x) => setState(() => mine = x)),
            field(who, s.t('person')),
            field(much, '${s.t('amount')} (${s.t('birr')})', number: true),
            field(note, s.t('note')),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c),
          child: Text(s.t('cancel'), style: const TextStyle(color: ink)),
        ),
        TextButton(
          onPressed: ok
              ? () {
                  s.addDebt(who.text, mine ? v : -v, note.text.trim().isEmpty ? null : note.text.trim());
                  Navigator.pop(c);
                }
              : null,
          child: Text(
            s.t('save'),
            style: TextStyle(color: ok ? ink : soft, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

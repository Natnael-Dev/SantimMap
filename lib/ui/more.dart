import 'dart:math';

import 'package:flutter/material.dart';

import '../core/calendar.dart';
import '../core/ledger.dart';
import '../core/money.dart';
import '../core/store.dart';
import 'bank_card.dart';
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
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BankCard(account: a, onEye: () => s.set('hide', s.hideMoney ? '0' : '1')),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                  child: Line(s.t('balanceNow'), s.hid('${fmtSigned(s.balances[a.id] ?? 0)} ${s.t('birr')}'), strong: true),
                ),
                Wrap(
                  children: [
                    TextButton.icon(
                      onPressed: () async {
                        final v = await askText(c, s.t('name'), initial: s.accountName(a));
                        if (v != null) await s.nameAccount(a, v);
                      },
                      icon: const Icon(Icons.edit_rounded, size: 18),
                      label: Text(s.t('name')),
                    ),
                    if (a.bank == null)
                      TextButton.icon(
                        onPressed: () async {
                          final v = await askAmount(c, s.t('cashHave'), initial: max(0, s.balances[a.id] ?? 0), zero: true);
                          if (v != null) await s.setCashBalance(v);
                        },
                        icon: const Icon(Icons.payments_rounded, size: 18),
                        label: Text(s.t('cashHave')),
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
        bottom: Big(s.t('done'), () => Navigator.pop(c)),
        children: [
          Paper(title: s.t('Where'), children: [InOut(s.month)]),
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
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.t('what'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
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
                    checkboxShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                    value: always,
                    onChanged: (v) => setState(() => always = v!),
                    title: Text('${s.t('always')} ${x.party}'),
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
  const WherePage({super.key, this.weekly = false});
  final bool weekly;
  @override
  State<WherePage> createState() => _WherePageState();
}

class _WherePageState extends State<WherePage> {
  late bool weekly = widget.weekly;
  Period? p;
  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c), l = Look.of(c), e = s.ethiopian;
    final newest = weekly ? s.thisWeek : s.period, cur = p ?? newest;
    Period step(Period x, int by) => weekly ? x.stepWeek(by) : x.step(by, ethiopian: e);
    String day(DateTime d) => dayLabel(d, am: s.am, ethiopian: e);
    String name(Period x) => weekly ? '${day(x.start)} – ${day(x.end.subtract(const Duration(hours: 12)))}' : monthLabel(x, am: s.am, ethiopian: e);
    final sums = s.sumsOf(cur);
    final cats = sums.byCat.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final spans = [newest];
    while (spans.length < 6) {
      spans.add(step(spans.last, -1));
    }
    final all = [for (final m in spans.reversed) (m, s.sumsOf(m))];
    final top = all.fold(1, (v, m) => max(v, max(m.$2.income, m.$2.spent)));
    Widget bar(int v, Color color) => Container(
      width: 12,
      height: max(3, 96 * v / top),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6)),
    );
    final last = cur.contains(s.now());
    return SubPage(
      title: s.t('Where'),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Seg<bool>(
            {true: s.t('week'), false: s.t('month')},
            weekly,
            (v) => setState(() {
              weekly = v;
              p = null;
            }),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(
            children: [
              GlassButton(Icons.chevron_left_rounded, name(step(cur, -1)), () => setState(() => p = step(cur, -1))),
              Expanded(
                child: Text(
                  name(cur),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
              ),
              GlassButton(Icons.chevron_right_rounded, last ? name(cur) : name(step(cur, 1)), last ? null : () => setState(() => p = step(cur, 1))),
            ],
          ),
        ),
        Paper(
          children: [
            InOut(sums, size: 23),
            const Hair(),
            Line(s.t('net'), s.hid(fmtSigned(sums.income - sums.spent)), strong: true),
            if (sums.fees > 0) Line(s.t('charges'), s.hid(fmt(sums.fees))),
            Text(s.t('transferNote'), style: TextStyle(color: l.soft, fontSize: 13)),
          ],
        ),
        Paper(
          title: s.t('spent'),
          children: [
            if (cats.isEmpty) Text(s.t('nothing')),
            for (final x in cats)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(
                  children: [
                    CatDot(x.key, size: 38),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(s.cat(x.key == 'unsorted' ? null : x.key), style: const TextStyle(fontWeight: FontWeight.w600)),
                              ),
                              Text('${(x.value * 100 / sums.spent).round()}%  ', style: TextStyle(color: l.soft, fontSize: 14)),
                              Tail(child: Money(x.value, isIn: false, size: 15)),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Bar(x.value / cats.first.value, s.catColor(x.key)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        Paper(
          title: s.t(weekly ? 'weeks' : 'months'),
          children: [
            SizedBox(
              height: 130,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final (m, v) in all)
                    Expanded(
                      child: Semantics(
                        label: '${name(m)}: ${s.t('in')} ${s.hideMoney ? '' : whole(v.income)}, ${s.t('out')} ${s.hideMoney ? '' : whole(v.spent)}',
                        button: true,
                        excludeSemantics: true,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => setState(() => p = m),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [bar(v.income, l.moneyIn), const SizedBox(width: 3), bar(v.spent, l.moneyOut)],
                              ),
                              const SizedBox(height: 6),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  weekly ? day(m.start) : monthLabel(m, am: s.am, ethiopian: e).characters.take(3).toString(),
                                  maxLines: 1,
                                  textScaler: TextScaler.noScaling,
                                  style: TextStyle(fontSize: 13, fontWeight: m.start == cur.start ? FontWeight.w700 : FontWeight.w400),
                                ),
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
                  CircleAvatar(radius: 5, backgroundColor: i ? l.moneyIn : l.moneyOut),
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
      decoration: BoxDecoration(color: Look.of(c).line, borderRadius: BorderRadius.circular(16)),
      child: Text(s.hideMoney ? '••••' : t, style: const TextStyle(fontSize: 14, height: 1.45)),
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
                child: Text(s.t('notPay'), style: const TextStyle(fontWeight: FontWeight.w600)),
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
            trailing: BankLogo(s.account(g.tx.accountId).bank, size: 32),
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
      bottom: Big(s.t('addDebt'), () => showDialog<void>(context: c, builder: (_) => const _DebtBox())),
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
                      child: Text('${s.day(d.at)}${d.note == null ? '' : ', ${d.note}'}', style: TextStyle(color: Look.of(c).soft, fontSize: 14)),
                    ),
                    Text(s.hideMoney ? '••••' : fmtSigned(d.amount), style: figures(13)),
                    IconButton(
                      tooltip: s.t('del'),
                      onPressed: () async => await confirmBox(c, s.t('del'), '${p.key}, ${fmt(d.amount)} ${s.t('birr')}', s.t('del')) ? s.removeDebt(d) : null,
                      icon: const Icon(Icons.close_rounded, size: 18),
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
            const SizedBox(height: 10),
            field(who, s.t('person')),
            const SizedBox(height: 10),
            field(much, '${s.t('amount')} (${s.t('birr')})', number: true),
            const SizedBox(height: 10),
            field(note, s.t('note')),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: Text(s.t('cancel'))),
        TextButton(
          onPressed: ok
              ? () {
                  s.addDebt(who.text, mine ? v : -v, note.text.trim().isEmpty ? null : note.text.trim());
                  Navigator.pop(c);
                }
              : null,
          child: Text(s.t('save'), style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
      ],
    );
  }
}

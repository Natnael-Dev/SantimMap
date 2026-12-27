import 'package:flutter/material.dart';

import '../../core/calendar.dart';
import '../../core/ledger.dart';
import '../../core/money.dart';
import '../../core/store.dart';
import '../kit.dart';
import '../tx_sheet.dart';
import 'sort.dart';
import 'check.dart';

class ActivityPage extends StatefulWidget {
  const ActivityPage({super.key, this.cat, required this.onClearCat});
  final String? cat;
  final VoidCallback onClearCat;
  @override
  State<ActivityPage> createState() => _ActivityPageState();
}

class _ActivityPageState extends State<ActivityPage> {
  final q = TextEditingController();
  String span = 'month';
  bool? isIn;
  @override
  void dispose() {
    q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c), l = Look.of(c);
    final want = q.text.trim().toLowerCase(), cat = widget.cat;
    // A search looks through everything, whatever stretch of time is chosen.
    final when = want.isNotEmpty
        ? null
        : switch (cat == null ? span : 'month') {
            'today' => Period.day(s.now()),
            'week' => s.thisWeek,
            'month' => s.period,
            _ => null,
          };
    final list = [
      for (final t in s.txs)
        if ((when == null || when.contains(t.at)) &&
            (isIn == null || t.isIn == isIn) &&
            (cat == null || (!t.isIn && (t.cat ?? 'unsorted') == cat)) &&
            (want.isEmpty ||
                '${s.title(t)} ${s.cat(t.cat)} ${t.note ?? ''} ${t.ref ?? ''} ${s.hidesAccount(t.accountId) ? '' : '${fmt(t.amount)} ${fmt(t.total)}'}'.toLowerCase().contains(
                  want,
                )))
          t,
    ];
    final days = <List<Tx>>[];
    for (final t in list) {
      if (days.isEmpty || !DateUtils.isSameDay(days.last.last.at, t.at)) days.add([]);
      days.last.add(t);
    }
    final all = Sums(list), net = all.income - all.spent;
    final view = want.isNotEmpty
        ? null
        : switch (cat == null ? span : 'month') {
            'week' => 'hideWeek',
            'month' => 'hideMonth',
            _ => null,
          };
    final viewShut = (view == 'hideWeek' && s.hideWeek) || (view == 'hideMonth' && s.hideMonth), part = view == null && (want.isNotEmpty || span == 'all') && s.touchesHidden(list);
    final masked = viewShut || part || s.hidesSum(all);
    final top = [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 16, 12),
        child: Row(
          children: [
            Expanded(child: Heading(s.t('Activity'))),
            Eye(round: true, all: true, shut: s.hideMoney, name: s.t('allMoney'), onTap: () => s.set('hide', s.hideMoney ? '0' : '1')),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: TextField(
          controller: q,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: s.t('search'),
            fillColor: l.pane,
            prefixIcon: Icon(Icons.search_rounded, color: l.soft),
            suffixIcon: q.text.isEmpty ? null : IconButton(tooltip: s.t('del'), onPressed: () => setState(q.clear), icon: const Icon(Icons.cancel_rounded)),
          ),
        ),
      ),
      const SizedBox(height: 10),
      if (cat == null)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Seg<String>({'today': s.t('today'), 'week': s.t('week'), 'month': s.t('month'), 'all': s.t('all')}, span, (v) => setState(() => span = v)),
        ),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
        child: Row(
          spacing: 8,
          children: [
            if (cat != null) Pill(s.cat(cat == 'unsorted' ? null : cat), icon: Icons.close_rounded, on: true, onTap: widget.onClearCat),
            if (cat == null)
              for (final i in [true, false])
                Pill(s.t(i ? 'in' : 'out'), icon: i ? Icons.south_west_rounded : Icons.north_east_rounded, on: isIn == i, onTap: () => setState(() => isIn = isIn == i ? null : i)),
            if (s.attention > 0) Pill('${s.attention} ${s.t('toCheck')}', icon: Icons.error_outline_rounded, onTap: () => go(c, const CheckPage())),
            if (s.unsorted.isNotEmpty) Pill('${s.unsorted.length} ${s.t('toSort')}', icon: Icons.sell_outlined, onTap: () => go(c, const SortPage())),
          ],
        ),
      ),
      if (list.isEmpty)
        Paper(
          title: s.t(s.txs.isEmpty ? 'none' : 'nothing'),
          children: [if (s.txs.isEmpty) Text(s.t('noneHelp'), style: const TextStyle(height: 1.45))],
        )
      else
        Paper(
          key: const ValueKey('total'),
          title: s.t('total'),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // With very large text the title needs the room.
              if (MediaQuery.textScalerOf(c).scale(10) < 15) Text('${list.length} ${s.t('payments')}', style: TextStyle(color: l.soft, fontSize: 14)),
              if (view != null) Eye(shut: viewShut, name: s.t(view == 'hideWeek' ? 'thisWeek' : 'thisMonth'), onTap: () => s.set(view, viewShut ? '0' : '1')),
            ],
          ),
          children: [
            InOut(all, size: 22, hidden: masked),
            const Hair(),
            Line(s.t('net'), s.hid(fmtSigned(net), masked), strong: true),
            if (masked && !viewShut && !s.hideMoney) Text(s.t(part ? 'viewHidden' : 'partHidden'), style: TextStyle(color: l.soft, fontSize: 13)),
          ],
        ),
    ];
    return ListView.builder(
      padding: EdgeInsets.only(bottom: barRoom(c)),
      itemCount: top.length + days.length,
      itemBuilder: (_, i) {
        if (i < top.length) return top[i];
        final day = days[i - top.length];
        return Paper(
          key: ValueKey(day.first.at.toString().substring(0, 10)),
          title: s.day(day.first.at),
          children: [
            InOut(Sums(day), hidden: s.hidesSum(Sums(day))),
            const Hair(),
            for (final t in day) TxRow(t),
          ],
        );
      },
    );
  }
}

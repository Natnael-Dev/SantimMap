import 'package:flutter/material.dart';

import '../core/ledger.dart';
import '../core/money.dart';
import '../core/store.dart';
import 'kit.dart';
import 'tx_sheet.dart';

class ActivityPage extends StatefulWidget {
  const ActivityPage({super.key, this.cat, required this.onClearCat});
  final String? cat;
  final VoidCallback onClearCat;
  @override
  State<ActivityPage> createState() => _ActivityPageState();
}

class _ActivityPageState extends State<ActivityPage> {
  final q = TextEditingController();
  bool? isIn;
  @override
  void dispose() {
    q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c), look = Look.of(c);
    final want = q.text.trim().toLowerCase();
    final list = [
      for (final t in s.txs)
        if ((isIn == null || t.isIn == isIn) &&
            (widget.cat == null || (!t.isIn && (t.cat ?? 'unsorted') == widget.cat && s.period.contains(t.at))) &&
            (want.isEmpty || '${s.title(t)} ${s.cat(t.cat)} ${t.note ?? ''} ${t.ref ?? ''} ${fmt(t.amount)} ${fmt(t.total)}'.toLowerCase().contains(want)))
          t,
    ];
    final days = <List<Tx>>[];
    for (final t in list) {
      if (days.isEmpty || !DateUtils.isSameDay(days.last.last.at, t.at)) days.add([]);
      days.last.add(t);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
          child: Column(
            children: [
              Container(
                color: look.paper,
                child: TextField(
                  controller: q,
                  onChanged: (_) => setState(() {}),
                  style: const TextStyle(color: ink),
                  decoration: InputDecoration(
                    hintText: s.t('search'),
                    prefixIcon: const Icon(Icons.search, color: ink),
                    suffixIcon: q.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: s.t('del'),
                            onPressed: () => setState(q.clear),
                            icon: const Icon(Icons.close, color: ink),
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Seg<bool?>({null: s.t('all'), true: '↓ ${s.t('in')}', false: '↑ ${s.t('out')}'}, isIn, (v) => setState(() => isIn = v)),
              if (widget.cat != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Row(
                    children: [
                      Stamp(widget.cat == 'unsorted' ? null : widget.cat),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(s.t('thisMonth'), style: TextStyle(color: look.onGround)),
                      ),
                      TextButton(
                        onPressed: widget.onClearCat,
                        child: Text(
                          s.t('all'),
                          style: TextStyle(color: look.onGround, fontWeight: FontWeight.w700, decoration: TextDecoration.underline),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: list.isEmpty
              ? ListView(
                  children: [
                    Paper(
                      title: s.t(s.txs.isEmpty ? 'none' : 'nothing'),
                      children: [if (s.txs.isEmpty) Text(s.t('noneHelp'), style: const TextStyle(height: 1.45))],
                    ),
                  ],
                )
              : ListView.builder(
                  itemCount: days.length,
                  itemBuilder: (_, i) {
                    final sums = Sums(days[i]);
                    return Paper(
                      title: s.day(days[i].first.at),
                      children: [
                        for (final t in days[i]) TxRow(t),
                        const SizedBox(height: 6),
                        const Dashes(),
                        if (sums.income > 0) Line(s.t('in'), '', child: Money(sums.income, isIn: true, size: 15)),
                        if (sums.spent > 0) Line(s.t('out'), '', child: Money(sums.spent, isIn: false, size: 15)),
                      ],
                    );
                  },
                ),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';

import '../core/money.dart';
import 'kit.dart';

class AddPage extends StatefulWidget {
  const AddPage({super.key, required this.onDone});
  final VoidCallback onDone;
  @override
  State<AddPage> createState() => _AddPageState();
}

class _AddPageState extends State<AddPage> {
  bool isIn = false;
  String v = '';
  String? cat, party;
  int? accountId;
  DateTime? at;

  int get santim => parseSantim(v.endsWith('.') ? v.substring(0, v.length - 1) : v) ?? 0;

  void key(String k) => setState(() {
    if (k == '⌫') {
      if (v.isNotEmpty) v = v.substring(0, v.length - 1);
    } else if (k == '.') {
      if (!v.contains('.')) v = v.isEmpty ? '0.' : '$v.';
    } else {
      final next = v == '0' ? k : v + k;
      if (RegExp(r'^\d{1,9}(\.\d{0,2})?$').hasMatch(next)) v = next;
    }
  });

  String get shown {
    if (v.isEmpty) return '0';
    final p = v.split('.');
    return fmt(int.parse(p[0]) * 100) + (p.length > 1 ? '.${p[1]}' : '');
  }

  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c), look = Look.of(c);
    final acc = s.accounts.where((a) => a.id == accountId).firstOrNull ?? s.cash;
    final color = isIn ? moneyIn : moneyOut;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(top: 10),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Seg<bool>(
                  {false: '↑ ${s.t('spentNew')}', true: '↓ ${s.t('gotNew')}'},
                  isIn,
                  (x) => setState(() {
                    isIn = x;
                    cat = null;
                  }),
                ),
              ),
              Paper(
                title: s.t(isIn ? 'gotNew' : 'spentNew'),
                children: [
                  Semantics(
                    liveRegion: true,
                    label: '$shown ${s.t('birr')}',
                    excludeSemantics: true,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        children: [
                          Icon(isIn ? Icons.south_west : Icons.north_east, color: color, size: 34),
                          const SizedBox(width: 8),
                          Text(
                            shown,
                            style: figures(46, weight: FontWeight.w800, color: color),
                          ),
                          const SizedBox(width: 8),
                          Text(s.t('birr'), style: const TextStyle(fontSize: 18)),
                        ],
                      ),
                    ),
                  ),
                  const Dashes(),
                  Wrap(
                    spacing: 4,
                    children: [
                      PopupMenuButton<int>(
                        tooltip: s.t('account'),
                        color: look.paper,
                        onSelected: (x) => setState(() => accountId = x),
                        itemBuilder: (_) => [
                          for (final a in s.accounts)
                            PopupMenuItem(
                              value: a.id,
                              child: Text('${s.accountName(a)}${a.bank != null && a.digits.isNotEmpty ? ' ${a.digits}' : ''}', style: const TextStyle(color: ink)),
                            ),
                        ],
                        child: _tag(Icons.account_balance_wallet_outlined, s.accountName(acc)),
                      ),
                      InkWell(
                        onTap: () async {
                          final n = s.now();
                          final d = await showDatePicker(context: c, initialDate: at ?? n, firstDate: DateTime(n.year - 3), lastDate: n);
                          if (d != null) setState(() => at = DateUtils.isSameDay(d, n) ? null : DateTime(d.year, d.month, d.day, 12));
                        },
                        child: _tag(Icons.event_outlined, at == null ? s.t('today') : s.day(at!)),
                      ),
                      InkWell(
                        onTap: () async {
                          final p = await askText(c, s.t('name'), initial: party ?? '');
                          if (p != null) setState(() => party = p.trim().isEmpty ? null : p.trim());
                        },
                        child: _tag(Icons.person_outline, party ?? s.t('optional')),
                      ),
                    ],
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                child: StampPicker(isIn: isIn, value: cat, onPick: (x) => setState(() => cat = cat == x ? null : x)),
              ),
            ],
          ),
        ),
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: Column(
            children: [
              for (final row in const [
                ['1', '2', '3'],
                ['4', '5', '6'],
                ['7', '8', '9'],
                ['.', '0', '⌫'],
              ])
                Row(
                  children: [
                    for (final k in row)
                      Expanded(
                        child: InkWell(
                          onTap: () => key(k),
                          child: SizedBox(
                            height: 50,
                            child: Center(
                              child: k == '⌫'
                                  ? Icon(Icons.backspace_outlined, color: look.onGround, semanticLabel: s.t('del'))
                                  : Text(
                                      k,
                                      style: TextStyle(color: look.onGround, fontSize: 25, fontWeight: FontWeight.w700),
                                    ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
          child: Big(
            s.t('save'),
            santim == 0
                ? null
                : () async {
                    await s.add(accountId: acc.id, isIn: isIn, amount: santim, cat: cat, party: party, at: at);
                    widget.onDone();
                  },
            onGround: true,
          ),
        ),
      ],
    );
  }

  Widget _tag(IconData i, String t) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 48),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(i, size: 19, color: ink),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              t,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: ink, fontSize: 15, fontWeight: FontWeight.w600, decoration: TextDecoration.underline),
            ),
          ),
        ],
      ),
    ),
  );
}

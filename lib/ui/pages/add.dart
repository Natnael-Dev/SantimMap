import 'package:flutter/material.dart';

import '../../core/money.dart';
import '../kit.dart';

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
    final s = StoreScope.of(c), l = Look.of(c);
    final acc = s.accounts.where((a) => a.id == accountId).firstOrNull ?? s.cash;
    final color = isIn ? l.moneyIn : l.moneyOut;
    final form = [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        child: Seg<bool>(
          {false: s.t('spentNew'), true: s.t('gotNew')},
          isIn,
          (x) => setState(() {
            isIn = x;
            cat = null;
          }),
        ),
      ),
      Paper(
        children: [
          Semantics(
            liveRegion: true,
            label: '$shown ${s.t('birr')}',
            excludeSemantics: true,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                children: [
                  Icon(isIn ? Icons.south_west_rounded : Icons.north_east_rounded, color: color, size: 34),
                  const SizedBox(width: 8),
                  Text(
                    shown,
                    style: figures(50, weight: FontWeight.w700, color: color),
                  ),
                  const SizedBox(width: 8),
                  Text(s.t('birr'), style: const TextStyle(fontSize: 18)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Pill(
                '${s.accountName(acc)}${acc.bank != null && acc.digits.isNotEmpty ? ' ${acc.digits}' : ''}',
                lead: BankLogo(acc.bank, size: 32),
                onTap: () async {
                  final v = await choose(
                    c,
                    s.t('account'),
                    {for (final a in s.accounts) a.id: '${s.accountName(a)}${a.bank != null && a.digits.isNotEmpty ? ' ${a.digits}' : ''}'},
                    value: acc.id,
                    lead: (id) => BankLogo(s.account(id).bank, size: 38),
                  );
                  if (v != null) setState(() => accountId = v);
                },
              ),
              Pill(
                at == null ? s.t('today') : s.day(at!),
                icon: Icons.event_rounded,
                onTap: () async {
                  final n = s.now();
                  final d = await showDatePicker(context: c, initialDate: at ?? n, firstDate: DateTime(n.year - 3), lastDate: n);
                  if (d != null) setState(() => at = DateUtils.isSameDay(d, n) ? null : DateTime(d.year, d.month, d.day, 12));
                },
              ),
              Pill(
                party ?? s.t('optional'),
                icon: Icons.person_rounded,
                onTap: () async {
                  final p = await askText(c, s.t('name'), initial: party ?? '');
                  if (p != null) setState(() => party = p.trim().isEmpty ? null : p.trim());
                },
              ),
            ],
          ),
        ],
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        child: StampPicker(isIn: isIn, value: cat, onPick: (x) => setState(() => cat = cat == x ? null : x)),
      ),
    ];
    final pad = MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 13),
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
                      child: Padding(
                        padding: const EdgeInsets.all(3),
                        child: Material(
                          color: l.pane,
                          borderRadius: BorderRadius.circular(16),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => key(k),
                            child: SizedBox(
                              height: 48,
                              child: Center(
                                child: k == '⌫'
                                    ? Icon(Icons.backspace_rounded, size: 21, semanticLabel: s.t('del'))
                                    : Text(k, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w600)),
                              ),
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
    );
    final save = Padding(
      padding: EdgeInsets.fromLTRB(16, 6, 16, barRoom(c)),
      child: Big(
        s.t('save'),
        santim == 0
            ? null
            : () async {
                await s.add(accountId: acc.id, isIn: isIn, amount: santim, cat: cat, party: party, at: at);
                widget.onDone();
              },
      ),
    );
    return LayoutBuilder(
      builder: (_, b) => b.maxHeight < 640
          ? ListView(children: [...form.take(2), pad, const SizedBox(height: 10), form.last, save])
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: ListView(children: form)),
                pad,
                save,
              ],
            ),
    );
  }
}

import 'package:flutter/material.dart';

import '../core/calendar.dart';
import '../core/ledger.dart';
import '../core/money.dart';
import '../core/sms_parser.dart';
import 'kit.dart';

class TxRow extends StatelessWidget {
  const TxRow(this.x, {super.key});
  final Tx x;
  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c);
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => showTx(c, x),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Semantics(
              label: s.cat(x.cat),
              child: SizedBox.square(
                dimension: 46,
                child: Stack(
                  children: [
                    BankLogo(s.account(x.accountId).bank, size: 41),
                    if (x.cat != null)
                      Align(
                        alignment: Alignment.bottomRight,
                        child: Container(
                          padding: const EdgeInsets.all(1.5),
                          decoration: BoxDecoration(color: Look.of(c).solid, shape: BoxShape.circle),
                          child: CatDot(x.cat, size: 20),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.title(x),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    '${clock(x.at)}, ${s.accountName(s.account(x.accountId))}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Look.of(c).soft, fontSize: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Tail(
              child: Money(x.total, isIn: x.isIn, hidden: s.hidesAccount(x.accountId)),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> showTx(BuildContext c, Tx x) => sheet<void>(c, (_) => TxSheet(x.id));

class TxSheet extends StatefulWidget {
  const TxSheet(this.id, {super.key});
  final int id;
  @override
  State<TxSheet> createState() => _TxSheetState();
}

class _TxSheetState extends State<TxSheet> {
  bool sure = false;
  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c);
    final x = s.txs.where((t) => t.id == widget.id).firstOrNull;
    if (x == null) return const SizedBox(height: 1);
    final acc = s.account(x.accountId);
    final read = x.body == null || acc.bank == null ? null : parseSms(acc.bank!, x.body!, DateTime.fromMillisecondsSinceEpoch(x.seq));
    final split = read is Payment && read.charge + read.vat + read.recovery == x.fee ? read : null;
    final hidden = s.hidesAccount(x.accountId);
    String m(int v) => s.hid(fmtSigned(v), hidden);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 18, 20, 18 + MediaQuery.viewInsetsOf(c).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('${s.day(x.at)}, ${clock(x.at)}', style: TextStyle(color: Look.of(c).soft)),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: Money(x.total, isIn: x.isIn, size: 36, hidden: hidden),
          ),
          Row(
            children: [
              Expanded(
                child: Text(x.party ?? s.t('noName'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              ),
              IconButton(
                tooltip: s.t('name'),
                onPressed: () async {
                  final v = await askText(c, s.t('name'), initial: x.party ?? '');
                  if (v != null) await s.rename(x, v);
                },
                icon: Icon(Icons.edit_rounded, color: Look.of(c).ink),
              ),
            ],
          ),
          const Hair(),
          Line(
            s.t('account'),
            '',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                BankLogo(acc.bank, size: 26),
                const SizedBox(width: 8),
                Flexible(
                  child: Text('${s.accountName(acc)}${acc.bank == null || acc.digits.isEmpty ? '' : ' ${acc.digits}'}', style: figures(15, weight: FontWeight.w600)),
                ),
              ],
            ),
          ),
          if (x.fee > 0) ...[
            Line(s.t('amount'), m(x.amount)),
            if (split != null) ...[
              if (split.charge > 0) Line(s.t('service'), m(split.charge)),
              if (split.vat > 0) Line(s.t('vat'), m(split.vat)),
              if (split.recovery > 0) Line(s.t('recovery'), m(split.recovery)),
            ] else
              Line(s.t('charges'), m(x.fee)),
            Line(s.t('total'), m(x.total), strong: true),
          ],
          if (x.balance != null) Line(s.t('after'), m(x.balance!)),
          if (x.ref != null) Line(s.t('ref'), x.ref!),
          const SizedBox(height: 18),
          Text(s.t(x.isIn ? 'fromWhat' : 'what'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          StampPicker(isIn: x.isIn, value: x.cat, onPick: (v) => s.sort(x, x.cat == v ? null : v)),
          if (!x.isIn && x.party != null && x.cat != null && x.cat != 'transfer')
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () async {
                  await s.always(x, x.cat!);
                  if (c.mounted) say(c, s.t('saved'));
                },
                icon: Icon(Icons.repeat_rounded, color: Look.of(c).ink, size: 19),
                label: Text('${s.t('always')} ${x.party}: ${s.cat(x.cat)}', style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
            ),
          if (x.body != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Look.of(c).line, borderRadius: BorderRadius.circular(16)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.t('message'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                  const SizedBox(height: 4),
                  Text(s.hid(x.body!, hidden), style: const TextStyle(fontSize: 14, height: 1.45)),
                ],
              ),
            ),
          ],
          if (x.link != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => s.native.openLink(x.link!),
                icon: Icon(Icons.open_in_new_rounded, color: Look.of(c).ink, size: 19),
                label: Text(s.t('receipt'), style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
            ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Big(s.t(sure ? 'delSure' : 'del'), () {
                  if (!sure) return setState(() => sure = true);
                  s.remove(x);
                  Navigator.pop(c);
                }, quiet: true),
              ),
              const SizedBox(width: 10),
              Expanded(child: Big(s.t('done'), () => Navigator.pop(c))),
            ],
          ),
        ],
      ),
    );
  }
}

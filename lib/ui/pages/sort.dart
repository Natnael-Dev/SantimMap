import 'package:flutter/material.dart';

import '../../core/calendar.dart';
import '../kit.dart';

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
          Paper(
            title: s.t('Where'),
            children: [InOut(s.month, hidden: s.hidesMonth)],
          ),
        ],
      );
    }
    return SubPage(
      title: '${s.unsorted.length} ${s.t('toSort')}',
      children: [
        Paper(
          title: '${s.day(x.at)}, ${clock(x.at)}',
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Money(x.total, isIn: false, size: 38, hidden: s.hidesAccount(x.accountId)),
            ),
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

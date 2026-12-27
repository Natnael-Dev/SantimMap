import 'package:flutter/material.dart';

import '../../core/money.dart';
import '../kit.dart';

class PeoplePage extends StatelessWidget {
  const PeoplePage({super.key});
  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c);
    final list = s.people.entries.toList()
      // By name while hidden: the order would tell which one is largest.
      ..sort((a, b) => s.hideMoney ? a.key.compareTo(b.key) : b.value.abs().compareTo(a.value.abs()));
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
              LabelRow(
                label: Text(
                  s.t(
                    p.value == 0
                        ? 'even'
                        : p.value > 0
                        ? 'owesMe'
                        : 'iOwe',
                  ),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                child: p.value == 0 ? const SizedBox() : Money(p.value.abs(), isIn: p.value > 0, size: 20, hidden: s.hideMoney),
              ),
              for (final d in s.debts.where((d) => d.person == p.key))
                Row(
                  children: [
                    Expanded(
                      child: Text('${s.day(d.at)}${d.note == null ? '' : ', ${d.note}'}', style: TextStyle(color: Look.of(c).soft, fontSize: 14)),
                    ),
                    Tail(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(s.hid(fmtSigned(d.amount), s.hideMoney), style: figures(13)),
                      ),
                    ),
                    IconButton(
                      tooltip: s.t('del'),
                      onPressed: () async => await confirmBox(c, s.t('del'), '${p.key}, ${s.hid(fmt(d.amount), s.hideMoney)} ${s.t('birr')}', s.t('del')) ? s.removeDebt(d) : null,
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

import 'package:flutter/material.dart';

import '../../core/native.dart';
import '../../core/sms_parser.dart';
import '../kit.dart';

/// Asks Android for SMS access. Offers the phone settings if it is blocked.
Future<bool> askSmsAccess(BuildContext c) async {
  final s = StoreScope.read(c);
  if (await s.native.askSms()) return true;
  if (c.mounted && await confirmBox(c, s.t('smsOff'), s.t('denied'), s.t('openSettings'))) await s.native.openSettings();
  return false;
}

Future<void> turnOnSms(BuildContext c) async {
  final s = StoreScope.read(c);
  if (!await askSmsAccess(c)) return;
  await s.set('sms', '1');
  await s.sync();
}

/// The supported banks with what was found in the inbox. Banks switched off are
/// not read and not counted.
class BankPicker extends StatefulWidget {
  const BankPicker({super.key});
  @override
  State<BankPicker> createState() => _BankPickerState();
}

class _BankPickerState extends State<BankPicker> {
  bool more = false;
  late final Future<List<Sender>> found = StoreScope.read(context).native.senders().catchError((_) => <Sender>[]);
  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c);
    return FutureBuilder(
      future: found,
      builder: (c, f) {
        // Banks with messages or payments first. The rest wait behind a button.
        final here = {for (final a in s.allAccounts) ?a.bank, for (final x in f.data ?? const <Sender>[]) ?bankForSender(x.name, s.extraSenders)};
        final mine = [...Bank.values.where(here.contains)], rest = [...Bank.values.where((b) => !here.contains(b))];
        return Paper(
          children: [
            for (final b in [...mine, if (more || mine.isEmpty) ...rest]) ...[
              Builder(
                builder: (_) {
                  final mine = [
                    for (final x in f.data ?? const <Sender>[])
                      if (bankForSender(x.name, s.extraSenders) == b) x,
                  ];
                  final n = mine.fold(0, (v, x) => v + x.count);
                  final last = mine.fold(0, (v, x) => x.last > v ? x.last : v);
                  return Item(
                    null,
                    b.label,
                    lead: BankLogo(b),
                    help: !f.hasData
                        ? '…'
                        : n == 0
                        ? s.t('noMessages')
                        : '$n ${s.t('messages')}, ${s.t('lastOne')} ${s.day(DateTime.fromMillisecondsSinceEpoch(last))}',
                    on: s.bankOn(b),
                    onSwitch: (v) => s.setBank(b, v),
                  );
                },
              ),
              if (s.bankOn(b) && s.allAccounts.where((a) => a.bank == b).length > 1)
                for (final a in s.allAccounts.where((a) => a.bank == b))
                  Padding(
                    padding: const EdgeInsets.only(left: 54),
                    child: Item(null, '${s.accountName(a)} ${a.digits}', on: s.accountOn(a), onSwitch: (v) => s.setAccount(a, v)),
                  ),
            ],
            if (mine.isNotEmpty) TextButton(onPressed: () => setState(() => more = !more), child: Text(more ? s.t('showLess') : '${s.t('otherBanks')} (${rest.length})')),
          ],
        );
      },
    );
  }
}

class BanksPage extends StatelessWidget {
  const BanksPage({super.key});
  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c);
    return SubPage(
      title: s.t('pickBanks'),
      bottom: !s.smsAllowed
          ? null
          : Big(s.t('addSender'), () async {
              final names = {
                for (final n in await s.native.senders())
                  if (bankForSender(n.name, s.extraSenders) == null) n.name: n.name,
              };
              if (!c.mounted) return;
              final name = await choose(c, s.t('addSender'), names);
              if (name == null || !c.mounted) return;
              final bank = await choose(c, s.t('whichBank'), {for (final b in Bank.values) b: b.label}, lead: (b) => BankLogo(b, size: 38));
              if (bank != null) await s.addSender(name, bank);
            }, quiet: true),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
          child: Text(s.t('pickHelp'), style: const TextStyle(height: 1.4)),
        ),
        const BankPicker(),
        Paper(
          title: s.t('senders'),
          children: [
            Text(s.t('banksHelp'), style: TextStyle(color: Look.of(c).soft, fontSize: 14, height: 1.4)),
            const SizedBox(height: 6),
            for (final b in Bank.values) Line(b.label, [...b.senders, ...s.extraSenders.entries.where((e) => e.value == b).map((e) => e.key)].join(', ')),
          ],
        ),
      ],
    );
  }
}

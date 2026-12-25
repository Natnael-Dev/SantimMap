import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../core/backup.dart';
import '../core/native.dart';
import '../core/sms_parser.dart';
import '../core/store.dart';
import 'kit.dart';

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

String _bit(bool v) => v ? '1' : '0';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});
  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c), l = Look.of(c);
    Item pick(IconData i, String t, String k, String now, Map<String, String> o, {String? help}) => Item(
      i,
      t,
      help: help,
      value: o[now],
      onTap: () async {
        final v = await choose(c, t, o, value: now);
        if (v != null) await s.set(k, v);
      },
    );
    Item flip(IconData i, String t, String k, bool v, {String? help}) => Item(i, t, help: help, on: v, onSwitch: (x) => s.set(k, _bit(x)));
    // Turning a message on may need Android's permission first.
    Item tell(IconData i, String t, String k, bool v, {String? help}) => Item(
      i,
      t,
      help: help,
      on: v,
      onSwitch: (x) async {
        final ok = !x || await s.native.askNotify();
        await s.set(k, _bit(x && ok));
        await s.planDaily();
        if (!ok && c.mounted && await confirmBox(c, s.t('notifyOff'), s.t('notifyDenied'), s.t('openSettings'))) await s.native.openSettings();
      },
    );
    String two(int n) => '$n'.padLeft(2, '0');
    final at = s.dailyAt;
    return SubPage(
      title: s.t('Settings'),
      children: [
        Paper(
          title: s.t('security'),
          children: [
            Item(
              Icons.fingerprint_rounded,
              s.t('lock'),
              help: s.t('lockHelp'),
              on: s.lock,
              onSwitch: (v) async {
                if (!await s.native.hasDeviceLock() && v) {
                  if (c.mounted) say(c, s.t('noLock'));
                  return;
                }
                // The same check is needed to turn it off as to turn it on.
                if (await s.away(() => s.native.unlock(s.t('unlock')))) await s.set('lock', _bit(v));
              },
            ),
            if (s.lock) pick(Icons.timer_outlined, s.t('lockAfter'), 'lockAfter', '${s.lockAfter}', {'0': s.t('atOnce'), '30': s.t('sec30'), '300': s.t('min5')}),
            flip(Icons.visibility_off_rounded, s.t('hide'), 'hide', s.hideMoney, help: s.t('hideHelp')),
            if (s.lock) flip(Icons.widgets_rounded, s.t('widgetAmounts'), 'widgetAmounts', s.widgetAmounts),
          ],
        ),
        Paper(
          title: s.t('Banks'),
          children: [
            Item(Icons.sms_rounded, s.t('readSms'), on: s.useSms && s.smsAllowed, onSwitch: (v) => v ? turnOnSms(c) : s.set('sms', '0')),
            Item(
              Icons.account_balance_rounded,
              s.t('pickBanks'),
              value: Bank.values.every(s.bankOn) ? s.t('all') : Bank.values.where(s.bankOn).map((b) => b.label).join(', '),
              onTap: () => go(c, const BanksPage()),
            ),
            if (s.useSms && s.smsAllowed)
              Item(
                Icons.history_rounded,
                s.t('readOld'),
                onTap: () async {
                  await s.sync(all: true);
                  if (c.mounted) say(c, s.t(s.syncFailed ? 'syncFailed' : 'done'));
                },
              ),
          ],
        ),
        Paper(
          title: s.t('notifications'),
          children: [
            tell(Icons.today_rounded, s.t('daily'), 'daily', s.daily, help: s.t('dailyHelp')),
            if (s.daily)
              Item(
                Icons.schedule_rounded,
                s.t('dailyAt'),
                help: s.t('dailyZone'),
                value: '${two(at ~/ 60)}:${two(at % 60)}',
                onTap: () async {
                  final t = await showTimePicker(
                    context: c,
                    initialTime: TimeOfDay(hour: at ~/ 60, minute: at % 60),
                    builder: (d, w) => MediaQuery(data: MediaQuery.of(d).copyWith(alwaysUse24HourFormat: true), child: w!),
                  );
                  if (t == null) return;
                  await s.set('dailyAt', '${t.hour * 60 + t.minute}');
                  await s.planDaily();
                },
              ),
            tell(Icons.notifications_rounded, s.t('notify'), 'notify', s.notifications, help: s.t('notifyHelp')),
            tell(Icons.donut_large_rounded, s.t('budgetAlert'), 'budgetAlert', s.budgetAlerts, help: s.t('budgetAlertHelp')),
            flip(Icons.pin_rounded, s.t('notifyAmounts'), 'notifyAmounts', s.notifyAmounts),
          ],
        ),
        Paper(
          title: s.t('looks'),
          children: [
            pick(Icons.dark_mode_rounded, s.t('theme'), 'theme', s.theme, {'system': s.t('system'), 'light': s.t('light'), 'dark': s.t('dark')}),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(s.t('color'), style: const TextStyle(fontWeight: FontWeight.w600)),
                  ),
                  for (final e in accents.entries)
                    Semantics(
                      button: true,
                      selected: s.accent == e.key,
                      label: s.t(e.key),
                      child: InkResponse(
                        onTap: () => s.set('accent', e.key),
                        radius: 24,
                        child: Container(
                          width: 32,
                          height: 32,
                          margin: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: e.value,
                            shape: BoxShape.circle,
                            border: Border.all(color: s.accent == e.key ? l.ink : l.edge, width: s.accent == e.key ? 2.5 : 1),
                          ),
                          child: s.accent == e.key ? const Icon(Icons.check_rounded, size: 18, color: ink) : null,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            pick(Icons.format_size_rounded, s.t('textSize'), 'scale', s.textSize == 1 ? '1' : '${s.textSize}', {
              '0.9': s.t('small'),
              '1': s.t('normal'),
              '1.15': s.t('large'),
              '1.3': s.t('larger'),
            }),
            flip(Icons.blur_on_rounded, s.t('glass'), 'glass', s.glass, help: s.t('glassHelp')),
            pick(Icons.language_rounded, s.t('language'), 'lang', s.lang, const {'en': 'English', 'am': 'አማርኛ'}),
            pick(Icons.calendar_month_rounded, s.t('calendar'), 'calendar', s.ethiopian ? 'eth' : 'greg', {'greg': s.t('greg'), 'eth': s.t('eth')}),
          ],
        ),
        Paper(
          title: s.t('homeScreen'),
          children: [
            pick(Icons.credit_card_rounded, s.t('cardSpan'), 'cardSpan', s.cardSpan, {'today': s.t('today'), 'week': s.t('thisWeek'), 'month': s.t('thisMonth')}),
            pick(Icons.view_week_rounded, s.t('weekStart'), 'week', s.sunday ? 'sun' : 'mon', {'mon': s.t('monday'), 'sun': s.t('sunday')}),
            for (final (k, t) in [('spend', 'showSpend'), ('budget', 'showBudget'), ('today', 'showToday')]) flip(Icons.dashboard_customize_rounded, s.t(t), 'home_$k', s.shows(k)),
          ],
        ),
        Paper(
          title: s.t('Categories'),
          children: [
            Item(Icons.sell_rounded, s.t('Categories'), onTap: () => go(c, const CatsPage())),
            Item(Icons.auto_awesome_rounded, s.t('rules'), help: s.t('rulesHelp'), onTap: () => go(c, const RulesPage())),
          ],
        ),
        Paper(
          title: s.t('data'),
          children: [
            Item(Icons.lock_rounded, s.t('backup'), onTap: () => _backup(c, s)),
            Item(Icons.restore_rounded, s.t('restore'), onTap: () => _restore(c, s)),
            Item(
              Icons.table_chart_rounded,
              s.t('csv'),
              onTap: () async {
                if (!await confirmBox(c, s.t('csv'), s.t('csvWarn'), s.t('continue'))) return;
                final ok = await s.away(() => s.native.saveFile('santimmap.csv', Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(s.csv())])));
                if (ok && c.mounted) say(c, s.t('fileSaved'));
              },
            ),
            Item(
              Icons.delete_rounded,
              s.t('wipe'),
              onTap: () async {
                if (await confirmBox(c, s.t('wipe'), s.t('wipeWarn'), s.t('wipe'))) {
                  if (c.mounted) Navigator.of(c).popUntil((r) => r.isFirst);
                  await s.clear();
                  await s.planDaily();
                }
              },
            ),
          ],
        ),
        Paper(
          children: [
            Text(s.t('private')),
            const SizedBox(height: 8),
            Text(s.t('about'), style: TextStyle(color: l.soft, fontSize: 14)),
            Item(
              Icons.description_rounded,
              s.t('licences'),
              value: '1.1.0',
              onTap: () => showLicensePage(context: c, applicationName: 'SantimMap', applicationVersion: '1.1.0'),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _backup(BuildContext c, Store s) async {
    final pass = await showDialog<String>(context: c, builder: (_) => const _Password(twice: true));
    if (pass == null) return;
    final file = await encryptBackup(await s.ledger.export(), pass);
    final d = s.now();
    final ok = await s.away(() => s.native.saveFile('santimmap-${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}.smbackup', file));
    if (ok && c.mounted) say(c, s.t('fileSaved'));
  }

  Future<void> _restore(BuildContext c, Store s) async {
    if (!await confirmBox(c, s.t('restore'), s.t('restoreWarn'), s.t('continue'))) return;
    final file = await s.away(s.native.openFile);
    if (file == null || !c.mounted) return;
    final pass = await showDialog<String>(context: c, builder: (_) => const _Password(twice: false));
    if (pass == null) return;
    var text = 'restored';
    try {
      await s.restore(await decryptBackup(file, pass));
      await s.planDaily();
    } on WrongPassword {
      text = 'badPass';
    } on FormatException {
      text = 'badFile';
    } catch (_) {
      text = 'failed';
    }
    if (c.mounted) say(c, s.t(text));
  }
}

class _Password extends StatefulWidget {
  const _Password({required this.twice});
  final bool twice;
  @override
  State<_Password> createState() => _PasswordState();
}

class _PasswordState extends State<_Password> {
  final a = TextEditingController(), b = TextEditingController();
  @override
  void dispose() {
    a.dispose();
    b.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c);
    final long = a.text.length >= minPassword, ok = widget.twice ? long && a.text == b.text : a.text.isNotEmpty;
    Widget field(TextEditingController t, String l) => TextField(
      controller: t,
      obscureText: true,
      enableSuggestions: false,
      autocorrect: false,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(labelText: l),
    );
    return AlertDialog(
      scrollable: true,
      title: Text(s.t('password')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          field(a, s.t('password')),
          if (widget.twice) ...[
            const SizedBox(height: 10),
            field(b, s.t('again')),
            const SizedBox(height: 12),
            Text(s.t(b.text.isNotEmpty && a.text != b.text ? 'passDiffer' : 'passHelp'), style: TextStyle(color: Look.of(c).soft, fontSize: 14)),
          ],
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: Text(s.t('cancel'))),
        TextButton(
          onPressed: ok ? () => Navigator.pop(c, a.text) : null,
          child: Text(s.t('continue'), style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
      ],
    );
  }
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

class CatsPage extends StatelessWidget {
  const CatsPage({super.key});
  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c);
    Widget row(String id, [Widget? end]) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          CatDot(id, size: 38),
          const SizedBox(width: 14),
          Expanded(
            child: Text(s.cat(id), style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
          ?end,
        ],
      ),
    );
    return SubPage(
      title: s.t('Categories'),
      bottom: Big(s.t('addCat'), () async {
        final n = await askText(c, s.t('addCat'));
        if (n != null && n.trim().isNotEmpty) await s.addCat(n, customColors[s.customCats.length % customColors.length]);
      }),
      children: [
        Paper(
          children: [
            for (final k in s.customCats)
              row(
                k.id,
                IconButton(
                  tooltip: s.t('del'),
                  onPressed: () async => await confirmBox(c, s.t('del'), k.name, s.t('del')) ? s.removeCat(k.id) : null,
                  icon: const Icon(Icons.delete_rounded),
                ),
              ),
            for (final id in spendCats) row(id),
          ],
        ),
      ],
    );
  }
}

/// The "Always for" choices, so a wrong one can be taken back.
class RulesPage extends StatelessWidget {
  const RulesPage({super.key});
  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c);
    return SubPage(
      title: s.t('rules'),
      children: [
        FutureBuilder(
          future: s.rules(),
          builder: (c, f) => Paper(
            children: [
              if (f.data?.isEmpty ?? true) Text(s.t('rulesNone')),
              for (final e in (f.data ?? const <String, String>{}).entries)
                Item(
                  null,
                  e.key,
                  lead: CatDot(e.value, size: 38),
                  help: s.cat(e.value),
                  value: s.t('del'),
                  onTap: () async => await confirmBox(c, s.t('del'), '${e.key}: ${s.cat(e.value)}', s.t('del')) ? s.removeRule(e.key) : null,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

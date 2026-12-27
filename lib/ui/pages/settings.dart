import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/backup.dart';
import '../../core/ledger.dart';
import '../../core/sms_parser.dart';
import '../../core/store.dart';
import '../../core/version.dart';
import '../kit.dart';
import 'banks.dart';
import 'categories.dart';
import 'rules.dart';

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
                  if (c.mounted) say(c, s.t(s.syncFailed ? 'syncFailed' : 'finished'));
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
                    helpText: s.t('dailyAt'),
                    cancelText: s.t('cancel'),
                    confirmText: s.t('save'),
                    hourLabelText: s.t('hour'),
                    minuteLabelText: s.t('minute'),
                    builder: (d, w) => MediaQuery(data: MediaQuery.of(d).copyWith(alwaysUse24HourFormat: true), child: w!),
                  );
                  if (t == null) return;
                  await s.set('dailyAt', '${t.hour * 60 + t.minute}');
                  await s.planDaily();
                },
              ),
            if (s.daily) const _DailyState(),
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
              // The dots go below the word when there is no room beside it.
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(s.t('color'), style: const TextStyle(fontWeight: FontWeight.w600)),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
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
                              margin: const EdgeInsets.all(8),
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
            Item(Icons.system_update_rounded, s.t('updateCheck'), value: appVersion, onTap: s.checkUpdate),
            flip(Icons.event_repeat_rounded, s.t('updateRemind'), 'updateRemind', s.updateRemind),
            Item(
              Icons.description_rounded,
              s.t('licences'),
              onTap: () => showLicensePage(context: c, applicationName: 'SantimMap', applicationVersion: appVersion),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _backup(BuildContext c, Store s) async {
    final pass = await showDialog<String>(context: c, builder: (_) => const _Password(twice: true));
    if (pass == null) return;
    if (!c.mounted) return;
    final file = await _busy(c, s.ledger.export().then((d) => encryptBackup(d, pass)));
    final d = s.now();
    final ok = await s.away(() => s.native.saveFile('santimmap-${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}.smbackup', file));
    if (ok && c.mounted) say(c, s.t('fileSaved'));
  }

  Future<void> _restore(BuildContext c, Store s) async {
    if (!await confirmBox(c, s.t('restore'), s.t('restoreWarn'), s.t('continue'))) return;
    final file = await s.away(s.native.openFile);
    if (file == null || !c.mounted) return;
    final pass = await showDialog<String>(context: c, builder: (_) => const _Password(twice: false));
    if (pass == null || !c.mounted) return;
    var text = 'restored';
    try {
      await _busy(c, decryptBackup(file, pass).then(s.restore));
      if (s.daily) await s.native.askNotify(); // A new phone was not asked yet.
      await s.planDaily();
      await s.sync();
    } on WrongPassword {
      text = 'badPass';
    } on NewerData {
      text = 'newerFile';
    } on FormatException {
      text = 'badFile';
    } catch (_) {
      text = 'failed';
    }
    if (c.mounted) say(c, s.t(text));
  }
}

/// Making the key from the password takes some seconds on a slow phone.
Future<T> _busy<T>(BuildContext c, Future<T> work) async {
  final nav = Navigator.of(c, rootNavigator: true);
  final box = DialogRoute<void>(
    context: c,
    barrierDismissible: false,
    builder: (d) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(
          children: [
            SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 3, color: Look.of(d).ink)),
            const SizedBox(width: 18),
            Expanded(child: Text(StoreScope.of(d).t('working'))),
          ],
        ),
      ),
    ),
  );
  nav.push(box).ignore();
  try {
    return await work;
  } finally {
    if (box.isActive) nav.removeRoute(box);
  }
}

/// Says honestly if Android lets the daily message come on time.
class _DailyState extends StatefulWidget {
  const _DailyState();
  @override
  State<_DailyState> createState() => _DailyStateState();
}

class _DailyStateState extends State<_DailyState> with WidgetsBindingObserver {
  String? state;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    look();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // The person may come back from the phone's settings.
  @override
  void didChangeAppLifecycleState(AppLifecycleState x) => x == AppLifecycleState.resumed ? look() : null;

  Future<void> look() async {
    final v = await StoreScope.read(context).native.dailyState();
    if (mounted) setState(() => state = v);
  }

  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c), l = Look.of(c);
    if (state == null) return const SizedBox.shrink();
    final fine = state == 'exact';
    final line = Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(fine ? Icons.check_circle_rounded : Icons.info_rounded, size: 18, color: fine ? l.moneyIn : l.moneyOut),
          const SizedBox(width: 10),
          Expanded(
            child: Text(s.t('daily_$state'), style: TextStyle(color: l.soft, fontSize: 14, height: 1.3)),
          ),
        ],
      ),
    );
    return fine
        ? line
        : InkWell(
            onTap: state == 'blocked' ? s.native.openSettings : s.native.openExactTime,
            child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 48), child: line),
          );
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

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../core/backup.dart';
import '../core/sms_parser.dart';
import '../core/store.dart';
import 'kit.dart';

/// Asks Android for SMS access and reads the inbox. Offers the phone settings if blocked.
Future<void> turnOnSms(BuildContext c) async {
  final s = StoreScope.read(c);
  if (!await s.native.askSms()) {
    if (c.mounted && await confirmBox(c, s.t('smsOff'), s.t('denied'), s.t('openSettings'))) await s.native.openSettings();
    return;
  }
  await s.set('sms', '1');
  await s.sync();
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});
  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c);
    Widget row(IconData i, String t, VoidCallback f) => InkWell(
      onTap: f,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Row(
          children: [
            Icon(i, size: 21),
            const SizedBox(width: 14),
            Expanded(
              child: Text(t, style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
            const Icon(Icons.chevron_right, size: 20),
          ],
        ),
      ),
    );
    Widget toggle(String t, bool v, ValueChanged<bool> f) => MergeSemantics(
      child: InkWell(
        onTap: () => f(!v),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Row(
            children: [
              Expanded(
                child: Text(t, style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
              Switch(
                value: v,
                onChanged: f,
                activeTrackColor: ink,
                activeThumbColor: const Color(0xFFFFCF24),
                inactiveThumbColor: soft,
                inactiveTrackColor: const Color(0x2217181C),
              ),
            ],
          ),
        ),
      ),
    );
    Widget pick(String t, Map<String, String> o, String v, String k) => Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t, style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Seg<String>(o, v, (x) => s.set(k, x)),
        ],
      ),
    );
    return SubPage(
      title: s.t('Settings'),
      children: [
        Paper(
          children: [
            pick(s.t('language'), const {'en': 'English', 'am': 'አማርኛ'}, s.lang, 'lang'),
            pick(s.t('calendar'), {'greg': s.t('greg'), 'eth': s.t('eth')}, s.ethiopian ? 'eth' : 'greg', 'calendar'),
            pick(s.t('theme'), {'system': s.t('system'), 'light': s.t('light'), 'dark': s.t('dark')}, s.theme, 'theme'),
          ],
        ),
        Paper(
          title: s.t('Banks'),
          children: [
            toggle(s.t('readSms'), s.useSms && s.smsAllowed, (v) => v ? turnOnSms(c) : s.set('sms', '0')),
            if (s.useSms && s.smsAllowed) ...[
              toggle(s.t('notify'), s.notifications, (v) async => s.set('notify', v && await s.native.askNotify() ? '1' : '0')),
              row(Icons.history, s.t('readOld'), () async {
                await s.sync(all: true);
                if (c.mounted) say(c, s.t('done'));
              }),
            ],
            row(Icons.sms_outlined, s.t('senders'), () => go(c, const BanksPage())),
          ],
        ),
        Paper(
          title: s.t('more'),
          children: [
            toggle(s.t('hide'), s.hideMoney, (v) => s.set('hide', v ? '1' : '0')),
            toggle(s.t('lock'), s.lock, (v) async {
              if (!await s.native.hasDeviceLock() && v) {
                if (c.mounted) say(c, s.t('noLock'));
                return;
              }
              // The same check is needed to turn it off as to turn it on.
              if (await s.native.unlock(s.t('unlock'))) await s.set('lock', v ? '1' : '0');
            }),
            row(Icons.label_outline, s.t('Categories'), () => go(c, const CatsPage())),
          ],
        ),
        Paper(
          title: s.t('data'),
          children: [
            row(Icons.lock_outline, s.t('backup'), () => _backup(c, s)),
            row(Icons.restore, s.t('restore'), () => _restore(c, s)),
            row(Icons.table_chart_outlined, s.t('csv'), () async {
              if (!await confirmBox(c, s.t('csv'), s.t('csvWarn'), s.t('continue'))) return;
              final ok = await s.native.saveFile('santimmap.csv', Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(s.csv())]));
              if (ok && c.mounted) say(c, s.t('fileSaved'));
            }),
            row(Icons.delete_outline, s.t('wipe'), () async {
              if (await confirmBox(c, s.t('wipe'), s.t('wipeWarn'), s.t('wipe'))) {
                if (c.mounted) Navigator.of(c).popUntil((r) => r.isFirst);
                await s.clear();
              }
            }),
          ],
        ),
        Paper(
          children: [
            Text(s.t('private')),
            const SizedBox(height: 8),
            Text(s.t('about'), style: const TextStyle(color: soft, fontSize: 14)),
            row(Icons.description_outlined, s.t('licences'), () => showLicensePage(context: c, applicationName: 'SantimMap', applicationVersion: '1.0.0')),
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
    final ok = await s.native.saveFile('santimmap-${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}.smbackup', file);
    if (ok && c.mounted) say(c, s.t('fileSaved'));
  }

  Future<void> _restore(BuildContext c, Store s) async {
    if (!await confirmBox(c, s.t('restore'), s.t('restoreWarn'), s.t('continue'))) return;
    final file = await s.native.openFile();
    if (file == null || !c.mounted) return;
    final pass = await showDialog<String>(context: c, builder: (_) => const _Password(twice: false));
    if (pass == null) return;
    var text = 'restored';
    try {
      await s.restore(await decryptBackup(file, pass));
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
      style: const TextStyle(color: ink),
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
            field(b, s.t('again')),
            const SizedBox(height: 12),
            Text(s.t(b.text.isNotEmpty && a.text != b.text ? 'passDiffer' : 'passHelp'), style: const TextStyle(color: soft, fontSize: 14)),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c),
          child: Text(s.t('cancel'), style: const TextStyle(color: ink)),
        ),
        TextButton(
          onPressed: ok ? () => Navigator.pop(c, a.text) : null,
          child: Text(
            s.t('continue'),
            style: TextStyle(color: ok ? ink : soft, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class BanksPage extends StatelessWidget {
  const BanksPage({super.key});
  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c);
    return SubPage(
      title: s.t('Banks'),
      bottom: !s.smsAllowed
          ? null
          : Big(s.t('addSender'), () async {
              final names = [
                for (final n in await s.native.senderNames())
                  if (bankForSender(n, s.extraSenders) == null) n,
              ];
              if (!c.mounted) return;
              final name = await _choose(c, s.t('addSender'), {for (final n in names) n: n});
              if (name == null || !c.mounted) return;
              final bank = await _choose(c, s.t('whichBank'), {for (final b in Bank.values) b.name: b.label});
              if (bank != null) await s.addSender(name, Bank.byName(bank)!);
            }, onGround: true),
      children: [
        Paper(children: [Text(s.t('banksHelp'), style: const TextStyle(height: 1.4))]),
        for (final b in Bank.values)
          Paper(
            title: b.label,
            children: [
              Text([...b.senders, ...s.extraSenders.entries.where((e) => e.value == b).map((e) => e.key)].join(', ')),
            ],
          ),
      ],
    );
  }

  Future<String?> _choose(BuildContext c, String title, Map<String, String> o) => showDialog<String>(
    context: c,
    builder: (d) => SimpleDialog(
      title: Text(title),
      children: [
        if (o.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(StoreScope.read(c).t('nothing'), style: const TextStyle(color: ink)),
          ),
        for (final e in o.entries)
          SimpleDialogOption(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            onPressed: () => Navigator.pop(d, e.key),
            child: Text(e.value, style: const TextStyle(color: ink, fontSize: 17)),
          ),
      ],
    ),
  );
}

class CatsPage extends StatelessWidget {
  const CatsPage({super.key});
  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c);
    Widget row(String id, [Widget? end]) => ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: s.catColor(id),
              border: Border.all(color: ink, width: 1.5),
            ),
          ),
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
      }, onGround: true),
      children: [
        Paper(
          children: [
            for (final k in s.customCats)
              row(
                k.id,
                IconButton(
                  tooltip: s.t('del'),
                  onPressed: () async => await confirmBox(c, s.t('del'), k.name, s.t('del')) ? s.removeCat(k.id) : null,
                  icon: const Icon(Icons.delete_outline),
                ),
              ),
            for (final id in spendCats) row(id),
          ],
        ),
      ],
    );
  }
}

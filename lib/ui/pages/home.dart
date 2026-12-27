import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/calendar.dart';
import '../../core/ledger.dart';
import '../../core/money.dart';
import '../../core/store.dart';
import '../bank_card.dart';
import '../kit.dart';
import 'settings.dart';
import '../tx_sheet.dart';
import 'accounts.dart';
import 'where.dart';
import 'people.dart';
import 'banks.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.onBudget});
  final VoidCallback onBudget;
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final pages = PageController(viewportFraction: .9);
  int at = 0;
  @override
  void dispose() {
    pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c), look = Look.of(c);
    final cards = <Account?>[null, if (s.accounts.length > 1) ...s.accounts];
    final n = s.now(), day = Period.day(n);
    final today = [
      for (final t in s.txs)
        if (day.contains(t.at)) t,
    ];
    final limit = s.limit;
    return RefreshIndicator(
      onRefresh: () => s.sync(),
      child: ListView(
        padding: EdgeInsets.only(bottom: barRoom(c)),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 16, 12),
            child: Row(
              children: [
                const Expanded(child: Heading('SantimMap', size: 26)),
                if (s.syncing)
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2.5, color: look.ink, semanticsLabel: s.t('reading')),
                    ),
                  ),
                GlassButton(Icons.people_rounded, s.t('People'), () => go(c, const PeoplePage())),
                const SizedBox(width: 8),
                GlassButton(Icons.settings_rounded, s.t('Settings'), () => go(c, const SettingsPage())),
              ],
            ),
          ),
          LayoutBuilder(
            builder: (c, b) => SizedBox(
              height: (min(b.maxWidth, 460) * .9 - 12) * 53.98 / 85.6 + 34,
              child: PageView(
                controller: pages,
                onPageChanged: (i) => setState(() => at = i),
                children: [
                  for (final a in cards)
                    Align(
                      alignment: Alignment.topCenter,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 402),
                          child: BankCard(account: a, onTap: () => go(c, const AccountsPage())),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (cards.length > 1)
            ExcludeSemantics(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < cards.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: i == at.clamp(0, cards.length - 1) ? 20 : 7,
                      height: 7,
                      margin: const EdgeInsets.fromLTRB(3, 0, 3, 16),
                      decoration: BoxDecoration(
                        color: look.ink.withValues(alpha: i == at ? 1 : .28),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
            ),
          if (s.recovered)
            Paper(
              title: s.t('recovered'),
              children: [
                Text(s.t('recoveredHelp'), style: const TextStyle(height: 1.45)),
                const SizedBox(height: 12),
                Big(s.t('done'), () => s.set('recovered', '')),
              ],
            ),
          if (s.useSms && !s.smsAllowed && !s.syncing) _Notice(Icons.sms_failed_rounded, s.t('smsOff'), () => turnOnSms(c)),
          if (s.syncFailed) _Notice(Icons.refresh_rounded, s.t('syncFailed'), s.sync),
          if (s.updateDue)
            Paper(
              title: s.t('updateDue'),
              children: [
                Text(s.t('updateHelp'), style: const TextStyle(height: 1.45)),
                const SizedBox(height: 12),
                Big(s.t('updateLook'), s.checkUpdate),
                Center(
                  child: TextButton(onPressed: s.updateSeen, child: Text(s.t('notNow'))),
                ),
              ],
            ),
          if (s.shows('spend'))
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: _Spent(s.t('thisWeek'), s.week, s.hidesWeek, s.hideWeek, 'hideWeek', () => go(c, const WherePage(weekly: true)))),
                    const SizedBox(width: 12),
                    Expanded(child: _Spent(s.t('thisMonth'), s.month, s.hidesMonth, s.hideMonth, 'hideMonth', () => go(c, const WherePage()))),
                  ],
                ),
              ),
            ),
          if (limit != null && s.shows('budget'))
            Paper(
              title: s.t('Budget'),
              trailing: Text(s.hid('${(s.month.spent * 100 / limit).round()}%', s.hidesMonth), style: figures(15, weight: FontWeight.w700)),
              onTap: widget.onBudget,
              children: [
                Bar(s.hidesMonth ? 0 : s.month.spent / limit, s.left! < 0 ? look.moneyOut : look.accent, height: 10),
                const SizedBox(height: 8),
                Line(s.t(s.left! < 0 && !s.hidesMonth ? 'over' : 'left'), s.hid(fmt(s.left!.abs()), s.hidesMonth)),
                Line(s.t('perDay'), s.hid(whole(s.perDay!), s.hidesPerDay)),
              ],
            ),
          if (s.shows('today'))
            Paper(
              title: '${s.t('today')}, ${dayLabel(n, am: s.am, ethiopian: s.ethiopian)}',
              children: [
                if (s.txs.isEmpty) ...[
                  Text(s.t('none'), style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(s.t('noneHelp'), style: const TextStyle(height: 1.45)),
                ] else if (today.isEmpty)
                  Text(s.t('nothingToday'), style: TextStyle(color: look.soft))
                else ...[
                  InOut(s.today, hidden: s.hidesToday),
                  const Hair(),
                  for (final t in today.take(5)) TxRow(t),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

/// What went out in one stretch of time, with what came in below it.
class _Spent extends StatelessWidget {
  const _Spent(this.name, this.sums, this.hidden, this.shut, this.setting, this.onTap);
  final String name, setting;
  final Sums sums;
  final bool hidden, shut;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c), soft = Look.of(c).soft;
    // The eye lies on top of the card, so that all of it can be tapped.
    return Stack(
      children: [
        Paper(
          margin: EdgeInsets.zero,
          onTap: onTap,
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 32, bottom: 8),
              child: SizedBox(
                height: 24,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                ),
              ),
            ),
            Text(s.t('spent'), style: TextStyle(color: soft, fontSize: 13)),
            Money(sums.spent, isIn: false, size: 22, hidden: hidden),
            const SizedBox(height: 6),
            Text(s.t('in'), style: TextStyle(color: soft, fontSize: 13)),
            Money(sums.income, isIn: true, size: 15, hidden: hidden),
            if (hidden && !shut && !s.hideMoney) Text(s.t('partHidden'), style: TextStyle(color: soft, fontSize: 12)),
          ],
        ),
        Positioned(
          top: 4,
          right: 4,
          child: Eye(shut: shut, name: name, onTap: () => s.set(setting, shut ? '0' : '1')),
        ),
      ],
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice(this.icon, this.text, this.onTap);
  final IconData icon;
  final String text;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext c) => Paper(
    onTap: onTap,
    children: [Item(icon, text, onTap: onTap)],
  );
}

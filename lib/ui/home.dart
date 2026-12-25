import 'dart:math';

import 'package:flutter/material.dart';

import '../core/calendar.dart';
import '../core/ledger.dart';
import '../core/money.dart';
import '../core/store.dart';
import 'bank_card.dart';
import 'kit.dart';
import 'more.dart';
import 'settings.dart';
import 'tx_sheet.dart';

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
    final n = s.now();
    final today = [
      for (final t in s.txs)
        if (DateUtils.isSameDay(t.at, n)) t,
    ];
    final sorting = s.unsorted.length;
    return RefreshIndicator(
      color: ink,
      onRefresh: () => s.sync(),
      child: ListView(
        padding: const EdgeInsets.only(bottom: 8),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 8, 4),
            child: Row(
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'SantimMap',
                      maxLines: 1,
                      style: TextStyle(color: look.onGround, fontSize: 19, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                if (s.syncing)
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2.5, color: look.onGround, semanticsLabel: s.t('reading')),
                    ),
                  ),
                IconButton(
                  tooltip: s.t('People'),
                  onPressed: () => go(c, const PeoplePage()),
                  icon: Icon(Icons.people_outline, color: look.onGround),
                ),
                IconButton(
                  tooltip: s.t('Settings'),
                  onPressed: () => go(c, const SettingsPage()),
                  icon: Icon(Icons.settings_outlined, color: look.onGround),
                ),
              ],
            ),
          ),
          LayoutBuilder(
            builder: (c, b) => SizedBox(
              height: (min(b.maxWidth, 460) * .9 - 12) * 53.98 / 85.6 + 20,
              child: PageView(
                controller: pages,
                onPageChanged: (i) => setState(() => at = i),
                children: [
                  for (final a in cards)
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 402),
                          child: BankCard(account: a, onTap: () => go(c, const AccountsPage()), onEye: () => s.set('hide', s.hideMoney ? '0' : '1')),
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
                    Container(width: i == at.clamp(0, cards.length - 1) ? 18 : 6, height: 6, margin: const EdgeInsets.fromLTRB(3, 2, 3, 12), color: look.onGround),
                ],
              ),
            ),
          // The card sits in the machine and the receipts come out below it.
          Container(
            height: 10,
            margin: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(color: look.onGround, borderRadius: BorderRadius.circular(5)),
          ),
          ClipRect(
            child: _Print(
              child: Paper(
                title: '${s.t('today')}, ${dayLabel(n, am: s.am, ethiopian: s.ethiopian)}',
                children: [
                  if (s.txs.isEmpty) ...[
                    Text(s.t('none'), style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(s.t('noneHelp'), style: const TextStyle(height: 1.45)),
                  ] else if (today.isEmpty)
                    Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(s.t('nothingToday')))
                  else ...[
                    for (final t in today.take(5)) TxRow(t),
                    _InOut(Sums(today)),
                  ],
                ],
              ),
            ),
          ),
          if (s.useSms && !s.smsAllowed && !s.syncing) _Strip(Icons.sms_failed_outlined, s.t('smsOff'), () => turnOnSms(c)),
          if (s.syncFailed) _Strip(Icons.refresh, s.t('syncFailed'), s.sync),
          if (sorting > 0) _Strip(Icons.label_outline, '$sorting ${s.t('toSort')}', () => go(c, const SortPage())),
          if (s.attention > 0) _Strip(Icons.fact_check_outlined, '${s.attention} ${s.t('toCheck')}', () => go(c, const CheckPage())),
          Paper(
            title: monthLabel(s.period, am: s.am, ethiopian: s.ethiopian),
            trailing: const Icon(Icons.chevron_right, size: 20),
            onTap: () => go(c, const WherePage()),
            children: [
              FlowBars(s.month),
              const SizedBox(height: 6),
              const Dashes(),
              if (s.limit == null) ...[
                const SizedBox(height: 12),
                Text(s.t('limitHelp')),
                const SizedBox(height: 10),
                Big(s.t('setLimit'), widget.onBudget),
              ] else ...[
                Line(s.t(s.left! < 0 ? 'over' : 'left'), s.hideMoney ? '••••' : fmt(s.left!), strong: true),
                Line(s.t('perDay'), s.hideMoney ? '••••' : whole(s.perDay!)),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _InOut extends StatelessWidget {
  const _InOut(this.s);
  final Sums s;
  @override
  Widget build(BuildContext c) {
    final st = StoreScope.of(c);
    return Column(
      children: [
        const SizedBox(height: 6),
        const Dashes(),
        if (s.income > 0) Line(st.t('in'), '', child: Money(s.income, isIn: true, size: 15)),
        if (s.spent > 0) Line(st.t('out'), '', child: Money(s.spent, isIn: false, size: 15)),
      ],
    );
  }
}

/// Money in and money out drawn to the same scale, so neither is hidden.
class FlowBars extends StatelessWidget {
  const FlowBars(this.sums, {super.key});
  final Sums sums;
  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c), top = max(1, max(sums.income, sums.spent));
    Widget bar(int v, bool isIn) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(s.t(isIn ? 'in' : 'out'), style: figures(14))),
              Money(v, isIn: isIn, size: 16),
            ],
          ),
          const SizedBox(height: 4),
          Container(
            height: 12,
            color: const Color(0x1417181C),
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: v / top,
              child: Container(color: isIn ? moneyIn : moneyOut),
            ),
          ),
        ],
      ),
    );
    return Column(children: [bar(sums.income, true), bar(sums.spent, false), const SizedBox(height: 8)]);
  }
}

class _Strip extends StatelessWidget {
  const _Strip(this.icon, this.text, this.onTap);
  final IconData icon;
  final String text;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext c) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
    child: Material(
      color: ink,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 54),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Icon(icon, color: Colors.white, size: 21),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    text,
                    style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                ),
                const Icon(Icons.arrow_forward, color: Colors.white, size: 20),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Slides the receipt out of the slot once, unless the phone asks for less motion.
class _Print extends StatelessWidget {
  const _Print({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext c) => MediaQuery.disableAnimationsOf(c)
      ? child
      : TweenAnimationBuilder<double>(
          tween: Tween(begin: -.7, end: 0),
          duration: const Duration(milliseconds: 520),
          curve: Curves.easeOut,
          builder: (_, v, w) => FractionalTranslation(translation: Offset(0, v), child: w),
          child: child,
        );
}

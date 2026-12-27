import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/calendar.dart';
import '../../core/store.dart';
import '../../core/money.dart';
import '../kit.dart';

class WherePage extends StatefulWidget {
  const WherePage({super.key, this.weekly = false});
  final bool weekly;
  @override
  State<WherePage> createState() => _WherePageState();
}

class _WherePageState extends State<WherePage> {
  late bool weekly = widget.weekly;
  Period? p;
  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c), l = Look.of(c), e = s.ethiopian;
    final newest = weekly ? s.thisWeek : s.period, cur = p ?? newest;
    Period step(Period x, int by) => weekly ? x.stepWeek(by) : x.step(by, ethiopian: e);
    String day(DateTime d) => dayLabel(d, am: s.am, ethiopian: e);
    String name(Period x) => weekly ? '${day(x.start)} – ${day(x.end.subtract(const Duration(hours: 12)))}' : monthLabel(x, am: s.am, ethiopian: e);
    final sums = s.sumsOf(cur), key = weekly ? 'hideWeek' : 'hideMonth', shut = weekly ? s.hideWeek : s.hideMonth;
    final masked = shut || s.hidesSum(sums);
    // Sorted by name while hidden: the order would tell which one is largest.
    final cats = sums.byCat.entries.toList()..sort((a, b) => masked ? a.key.compareTo(b.key) : b.value.compareTo(a.value));
    final spans = [newest];
    while (spans.length < 6) {
      spans.add(step(spans.last, -1));
    }
    final all = [for (final m in spans.reversed) (m, s.sumsOf(m))];
    bool veiled(Sums x) => shut || s.hidesSum(x);
    final top = all.where((m) => !veiled(m.$2)).fold(1, (v, m) => max(v, max(m.$2.income, m.$2.spent)));
    // A bar tells the amount too, so it is flat while amounts are hidden.
    Widget bar(int v, Color color, bool hidden) => Container(
      width: 12,
      height: hidden ? 3 : max(3, 96 * v / top),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6)),
    );
    final last = cur.contains(s.now());
    final large = largeText(c);
    Widget label(String k) => Text(s.cat(k == 'unsorted' ? null : k), style: const TextStyle(fontWeight: FontWeight.w600));
    return SubPage(
      title: s.t('Where'),
      action: Eye(round: true, shut: shut, name: s.t(weekly ? 'week' : 'month'), onTap: () => s.set(key, shut ? '0' : '1')),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Seg<bool>(
            {true: s.t('week'), false: s.t('month')},
            weekly,
            (v) => setState(() {
              weekly = v;
              p = null;
            }),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(
            children: [
              GlassButton(Icons.chevron_left_rounded, name(step(cur, -1)), () => setState(() => p = step(cur, -1))),
              Expanded(
                child: Text(
                  name(cur),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
              ),
              GlassButton(Icons.chevron_right_rounded, last ? name(cur) : name(step(cur, 1)), last ? null : () => setState(() => p = step(cur, 1))),
            ],
          ),
        ),
        Paper(
          children: [
            InOut(sums, size: 23, hidden: masked),
            const Hair(),
            Line(s.t('net'), s.hid(fmtSigned(sums.income - sums.spent), masked), strong: true),
            if (sums.fees > 0) Line(s.t('charges'), s.hid(fmt(sums.fees), masked)),
            if (masked && !shut && !s.hideMoney) Text(s.t('partHidden'), style: TextStyle(color: l.soft, fontSize: 13)),
            Text(s.t('transferNote'), style: TextStyle(color: l.soft, fontSize: 13)),
          ],
        ),
        Paper(
          title: s.t('spent'),
          children: [
            if (cats.isEmpty) Text(s.t('nothing')),
            for (final x in cats)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(
                  children: [
                    CatDot(x.key, size: 38),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // With large text the amount gets a line of its own.
                          Flex(
                            direction: large ? Axis.vertical : Axis.horizontal,
                            crossAxisAlignment: large ? CrossAxisAlignment.start : CrossAxisAlignment.center,
                            children: [
                              large ? label(x.key) : Expanded(child: label(x.key)),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (!masked) Text('${(x.value * 100 / sums.spent).round()}%  ', style: TextStyle(color: l.soft, fontSize: 14)),
                                  if (large) Flexible(child: Money(x.value, isIn: false, size: 15, hidden: masked)) else Money(x.value, isIn: false, size: 15, hidden: masked),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Bar(masked ? 0 : x.value / cats.first.value, s.catColor(x.key)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        Paper(
          title: s.t(weekly ? 'weeks' : 'months'),
          children: [
            SizedBox(
              height: 130,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final (m, v) in all)
                    Expanded(
                      child: Semantics(
                        label: '${name(m)}: ${s.t('in')} ${veiled(v) ? s.t('hidden') : whole(v.income)}, ${s.t('out')} ${veiled(v) ? s.t('hidden') : whole(v.spent)}',
                        button: true,
                        excludeSemantics: true,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => setState(() => p = m),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [bar(v.income, l.moneyIn, veiled(v)), const SizedBox(width: 3), bar(v.spent, l.moneyOut, veiled(v))],
                              ),
                              const SizedBox(height: 6),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  weekly ? day(m.start) : monthLabel(m, am: s.am, ethiopian: e).characters.take(3).toString(),
                                  maxLines: 1,
                                  textScaler: TextScaler.noScaling,
                                  style: TextStyle(fontSize: 13, fontWeight: m.start == cur.start ? FontWeight.w700 : FontWeight.w400),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                for (final i in [true, false]) ...[
                  CircleAvatar(radius: 5, backgroundColor: i ? l.moneyIn : l.moneyOut),
                  const SizedBox(width: 6),
                  Text(s.t(i ? 'in' : 'out')),
                  const SizedBox(width: 18),
                ],
              ],
            ),
          ],
        ),
      ],
    );
  }
}

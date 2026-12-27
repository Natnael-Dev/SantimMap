import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/calendar.dart';
import '../../core/money.dart';
import '../kit.dart';

class BudgetPage extends StatefulWidget {
  const BudgetPage({super.key, required this.onCat});
  final ValueChanged<String> onCat;
  @override
  State<BudgetPage> createState() => _BudgetPageState();
}

class _BudgetPageState extends State<BudgetPage> {
  bool more = false;
  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c), l = Look.of(c);
    final spent = s.month.byCat, caps = s.caps, limit = s.limit, left = s.left, over = !s.hidesMonth && (left ?? 0) < 0;
    final masked = s.hidesMonth;
    String m(int v) => s.hid(whole(v), masked);
    Future<void> edit() async {
      final v = await askAmount(c, s.t('limit'), initial: masked ? null : limit, other: limit == null ? null : s.t('removeLimit'));
      if (v != null) await s.set('limit', v < 0 ? '' : '$v');
    }

    Future<void> cap(String id) async {
      final v = await askAmount(c, '${s.t('capFor')} ${s.cat(id)}', initial: masked ? null : caps[id], other: caps[id] == null ? null : s.t('removeLimit'));
      if (v != null) await s.setCap(id, v < 0 ? null : v);
    }

    Future<void> open(String id) async {
      final v = await choose(c, s.cat(id), {'cap': s.t(caps[id] == null ? 'setCap' : 'changeCap'), 'see': s.t('seePayments')});
      if (v == 'see') widget.onCat(id);
      if (v == 'cap' && c.mounted) await cap(id);
    }

    final ids = [...s.catIds];
    if (!masked) ids.sort((a, b) => (spent[b] ?? 0).compareTo(spent[a] ?? 0));
    final used = [
      for (final id in ids)
        if ((spent[id] ?? 0) > 0 || caps[id] != null) id,
    ];
    final show = more || used.isEmpty ? ids : used;
    final unsorted = spent['unsorted'] ?? 0;
    return ListView(
      padding: EdgeInsets.only(bottom: barRoom(c)),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 16, 12),
          child: Row(
            children: [
              Expanded(child: Heading(s.t('Budget'))),
              Eye(round: true, shut: s.hideMonth, name: s.t('month'), onTap: () => s.set('hideMonth', s.hideMonth ? '0' : '1')),
              if (limit != null) const SizedBox(width: 8),
              if (limit != null) GlassButton(Icons.edit_rounded, s.t('change'), edit),
            ],
          ),
        ),
        Paper(
          children: [
            Center(
              child: Text(
                monthLabel(s.period, am: s.am, ethiopian: s.ethiopian),
                style: TextStyle(color: l.soft, fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(height: 14),
            Center(
              child: SizedBox.square(
                dimension: min(230, MediaQuery.sizeOf(c).width - 90),
                child: CustomPaint(
                  painter: _Ring(limit == null || masked ? 0 : s.month.spent / limit, l.line, over ? l.moneyOut : l.accent),
                  child: Padding(
                    padding: const EdgeInsets.all(42),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        children: [
                          Text(
                            s.t(
                              left == null
                                  ? 'spent'
                                  : over
                                  ? 'over'
                                  : 'left',
                            ),
                            style: TextStyle(color: l.soft, fontSize: 16, fontWeight: FontWeight.w600),
                          ),
                          Text(
                            m((left ?? s.month.spent).abs()),
                            style: figures(40, weight: FontWeight.w700, color: over ? l.moneyOut : null),
                          ),
                          Text(limit == null ? s.t('birr') : '${s.t('of')} ${m(limit)} ${s.t('birr')}', style: TextStyle(color: l.soft, fontSize: 15)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (limit == null) ...[
              Text(s.t('limitHelp'), textAlign: TextAlign.center),
              const SizedBox(height: 12),
              Big(s.t('setLimit'), edit),
            ] else ...[
              Line(s.t('spent'), '', child: Money(s.month.spent, isIn: false, hidden: masked)),
              Line(s.t('perDay'), s.hid(whole(s.perDay!), s.hidesPerDay), strong: true),
              if (s.hidesPerDay && !s.hideMoney && !s.hideMonth) Text(s.t('partHidden'), style: TextStyle(color: l.soft, fontSize: 13)),
            ],
          ],
        ),
        Paper(
          title: s.t('Categories'),
          children: [
            for (final id in show)
              _Cat(
                id,
                name: s.cat(id),
                text: caps[id] == null ? m(spent[id] ?? 0) : '${m(spent[id] ?? 0)} / ${m(caps[id]!)}',
                part: caps[id] == null || masked ? null : (spent[id] ?? 0) / caps[id]!,
                over: !masked && caps[id] != null && (spent[id] ?? 0) > caps[id]! ? '${s.t('over')} ${m(spent[id]! - caps[id]!)}' : null,
                onTap: () => open(id),
              ),
            if (unsorted > 0) _Cat('unsorted', name: s.cat(null), text: m(unsorted), onTap: () => widget.onCat('unsorted')),
            if (used.isNotEmpty && used.length < ids.length) TextButton(onPressed: () => setState(() => more = !more), child: Text(s.t(more ? 'showLess' : 'showAll'))),
          ],
        ),
      ],
    );
  }
}

class _Ring extends CustomPainter {
  _Ring(this.part, this.track, this.color);
  final double part;
  final Color track, color;
  @override
  void paint(Canvas c, Size s) {
    const w = 18.0;
    final r = (Offset.zero & s).deflate(w / 2);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round;
    c.drawArc(r, 0, 2 * pi, false, p..color = track);
    if (part > 0) c.drawArc(r, -pi / 2, 2 * pi * part.clamp(0, 1), false, p..color = color);
  }

  @override
  bool shouldRepaint(_Ring o) => o.part != part || o.color != color || o.track != track;
}

class _Cat extends StatelessWidget {
  const _Cat(this.id, {required this.name, required this.text, this.part, this.over, required this.onTap});
  final String id, name, text;
  final double? part;
  final String? over;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c), l = Look.of(c);
    return MergeSemantics(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              CatDot(id, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
                        ),
                        const SizedBox(width: 8),
                        Tail(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(text, style: figures(15, weight: FontWeight.w600)),
                          ),
                        ),
                      ],
                    ),
                    if (part != null) ...[const SizedBox(height: 7), Bar(part!, over == null ? s.catColor(id) : l.moneyOut)],
                    if (over != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 5),
                        child: Row(
                          children: [
                            Icon(Icons.error_outline_rounded, size: 15, color: l.moneyOut),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                over!,
                                style: TextStyle(color: l.moneyOut, fontSize: 13, fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

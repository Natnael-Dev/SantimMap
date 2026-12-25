import 'dart:math';

import 'package:flutter/material.dart';

import '../core/calendar.dart';
import '../core/money.dart';
import 'kit.dart';

typedef Plot = ({String id, int v, Rect r});

/// Squarified treemap: keeps every plot close to a square so small ones can be tapped.
List<Plot> plots(Map<String, int> items, Size size) {
  final list = items.entries.where((e) => e.value > 0).toList()..sort((a, b) => b.value.compareTo(a.value));
  final total = list.fold(0, (s, e) => s + e.value);
  final out = <Plot>[];
  var x = 0.0, y = 0.0, w = size.width, h = size.height, i = 0;
  double area(MapEntry<String, int> e) => e.value / total * size.width * size.height;
  double worst(List<MapEntry<String, int>> row, double side) {
    final s = row.fold(0.0, (p, e) => p + area(e));
    return row.map((e) => max(side * side * area(e) / (s * s), s * s / (side * side * area(e)))).reduce(max);
  }

  while (i < list.length) {
    final side = min(w, h);
    final row = [list[i++]];
    while (i < list.length && worst([...row, list[i]], side) <= worst(row, side)) {
      row.add(list[i++]);
    }
    final t = row.fold(0.0, (p, e) => p + area(e)) / side;
    var o = 0.0;
    for (final e in row) {
      final len = area(e) / t;
      out.add((id: e.key, v: e.value, r: w >= h ? Rect.fromLTWH(x, y + o, t, len) : Rect.fromLTWH(x + o, y, len, t)));
      o += len;
    }
    if (w >= h) {
      x += t;
      w -= t;
    } else {
      y += t;
      h -= t;
    }
  }
  return out;
}

class BudgetPage extends StatelessWidget {
  const BudgetPage({super.key, required this.onCat});
  final ValueChanged<String> onCat;

  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c);
    final spent = s.month.byCat, caps = s.caps, limit = s.limit, left = s.left;
    String m(int v) => s.hideMoney ? '••••' : whole(v);
    Future<void> edit() async {
      final v = await askAmount(c, s.t('limit'), initial: limit, other: limit == null ? null : s.t('removeLimit'));
      if (v != null) await s.set('limit', v < 0 ? '' : '$v');
    }

    final ids = [...s.catIds]..sort((a, b) => (spent[b] ?? 0).compareTo(spent[a] ?? 0));
    return ListView(
      padding: const EdgeInsets.only(top: 10, bottom: 16),
      children: [
        Paper(
          title: '${s.t('limit')}, ${monthLabel(s.period, am: s.am, ethiopian: s.ethiopian)}',
          children: [
            if (limit == null) ...[
              Text(s.t('limitHelp')),
              const SizedBox(height: 12),
              Big(s.t('setLimit'), edit),
            ] else ...[
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: edit,
                      child: Semantics(
                        button: true,
                        label: '${s.t('change')} ${s.t('limit')}',
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(m(limit), style: figures(44, weight: FontWeight.w800)),
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: s.t('change'),
                    onPressed: edit,
                    icon: const Icon(Icons.edit_outlined, color: ink),
                  ),
                ],
              ),
              _LimitSlider(limit),
              Line(s.t('out'), '', child: Money(s.month.spent, isIn: false, size: 15)),
              Line(s.t(left! < 0 ? 'over' : 'left'), m(left), strong: true),
              Line(s.t('perDay'), m(s.perDay!)),
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(s.t('perDayHelp'), style: const TextStyle(color: soft, fontSize: 13)),
              ),
            ],
          ],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: LayoutBuilder(
            builder: (c, b) {
              final size = Size(b.maxWidth, min(380, b.maxWidth * 1.02));
              final items = {...spent, if (left != null && left > 0) 'left': left};
              final list = plots(items.isEmpty ? {'left': 1} : items, size);
              return SizedBox(
                height: size.height,
                child: Stack(
                  clipBehavior: Clip.hardEdge,
                  children: [
                    for (final p in list)
                      AnimatedPositioned.fromRect(
                        key: ValueKey(p.id),
                        rect: p.r,
                        duration: MediaQuery.disableAnimationsOf(c) ? Duration.zero : const Duration(milliseconds: 420),
                        curve: Curves.easeOutCubic,
                        child: _PlotTile(
                          p,
                          name: p.id == 'left' ? s.t('left') : s.cat(p.id == 'unsorted' ? null : p.id),
                          value: items.isEmpty ? '' : m(p.v),
                          onTap: p.id == 'left' ? edit : () => onCat(p.id),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
          child: Text(
            s.t('tapCap'),
            style: TextStyle(color: Look.of(c).onGround, fontWeight: FontWeight.w600),
          ),
        ),
        for (final id in ids)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
            child: _Parcel(
              name: s.cat(id),
              color: s.catColor(id),
              part: caps[id] == null ? 0 : (spent[id] ?? 0) / caps[id]!,
              text: caps[id] == null ? '${m(spent[id] ?? 0)}  ${s.t('noLimit')}' : '${m(spent[id] ?? 0)} / ${m(caps[id]!)}',
              over: caps[id] != null && (spent[id] ?? 0) > caps[id]! ? '${s.t('over')} ${m(spent[id]! - caps[id]!)}' : null,
              onTap: () async {
                final v = await askAmount(c, '${s.t('capFor')} ${s.cat(id)}', initial: caps[id], other: caps[id] == null ? null : s.t('removeLimit'));
                if (v != null) await s.setCap(id, v < 0 ? null : v);
              },
            ),
          ),
      ],
    );
  }
}

/// Moves freely while dragged and saves once, when the finger lifts.
class _LimitSlider extends StatefulWidget {
  const _LimitSlider(this.limit);
  final int limit;
  @override
  State<_LimitSlider> createState() => _LimitSliderState();
}

class _LimitSliderState extends State<_LimitSlider> {
  double? drag;
  late double top = _top();
  double _top() => max(5000000, widget.limit * 2).toDouble();
  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c);
    if (widget.limit > top) top = _top();
    final v = drag ?? widget.limit.toDouble();
    int snap(double x) => max(50000, (x / 50000).round() * 50000);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Slider(
          value: v.clamp(0, top),
          max: top,
          activeColor: ink,
          inactiveColor: const Color(0x3317181C),
          label: whole(snap(v)),
          semanticFormatterCallback: (x) => '${whole(snap(x))} ${s.t('birr')}',
          onChanged: (x) => setState(() => drag = x),
          onChangeEnd: (x) async {
            await s.set('limit', '${snap(x)}');
            if (mounted) setState(() => drag = null);
          },
        ),
        if (drag != null) Text('${whole(snap(drag!))} ${s.t('birr')}', style: figures(15)),
      ],
    );
  }
}

class _PlotTile extends StatelessWidget {
  const _PlotTile(this.p, {required this.name, required this.value, required this.onTap});
  final Plot p;
  final String name, value;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c), dark = Theme.of(c).brightness == Brightness.dark;
    final big = p.r.width > 120 && p.r.height > 90, tiny = p.r.width < 40 || p.r.height < 30, isLeft = p.id == 'left';
    return Semantics(
      button: true,
      label: '$name $value ${s.t('birr')}',
      excludeSemantics: true,
      child: Container(
        decoration: BoxDecoration(border: Border.all(color: Look.of(c).ground, width: 1.5)),
        child: Material(
          color: isLeft ? (dark ? const Color(0xFFDCD6BE) : const Color(0xFFFFF3C4)) : (p.id == 'unsorted' ? Colors.white : s.catColor(p.id)),
          child: InkWell(
            onTap: onTap,
            child: CustomPaint(
              painter: isLeft || p.id == 'unsorted' ? _Ground(isLeft) : null,
              child: tiny
                  ? const SizedBox.expand()
                  : Padding(
                      padding: EdgeInsets.all(big ? 11 : 6),
                      child: MediaQuery.withClampedTextScaling(
                        maxScaleFactor: 1.2,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.topLeft,
                                child: Text(
                                  name,
                                  style: TextStyle(color: ink, fontSize: big ? 23 : 15, height: 1.2, fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                            if (p.r.height > 56) ...[
                              const Spacer(),
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.bottomLeft,
                                  child: Text(value, style: figures(big ? 16 : 13, color: ink)),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Dots for open ground, stripes for payments nobody has sorted yet.
class _Ground extends CustomPainter {
  _Ground(this.dots);
  final bool dots;
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = const Color(0x2417181C)
      ..strokeWidth = 2;
    c.clipRect(Offset.zero & s);
    if (dots) {
      for (var x = 6.0; x < s.width; x += 12) {
        for (var y = 6.0; y < s.height; y += 12) {
          c.drawCircle(Offset(x, y), 1.2, p);
        }
      }
    } else {
      for (var x = -s.height; x < s.width; x += 10) {
        c.drawLine(Offset(x, s.height), Offset(x + s.height, 0), p);
      }
    }
  }

  @override
  bool shouldRepaint(_Ground o) => o.dots != dots;
}

class _Parcel extends StatelessWidget {
  const _Parcel({required this.name, required this.color, required this.part, required this.text, required this.over, required this.onTap});
  final String name, text;
  final String? over;
  final Color color;
  final double part;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext c) => Material(
    color: Look.of(c).paper,
    child: InkWell(
      onTap: onTap,
      child: Stack(
        children: [
          Positioned.fill(
            child: Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: part.clamp(0, 1).toDouble(),
                heightFactor: 1,
                child: ColoredBox(color: color),
              ),
            ),
          ),
          Positioned(left: 0, top: 0, bottom: 0, width: 8, child: ColoredBox(color: color)),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 58),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      name,
                      style: const TextStyle(color: ink, fontSize: 17, fontWeight: FontWeight.w700),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          text,
                          textAlign: TextAlign.right,
                          style: figures(13, color: ink),
                        ),
                        if (over != null)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.warning_amber, size: 15, color: ink),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  over!,
                                  style: const TextStyle(color: ink, fontSize: 13, fontWeight: FontWeight.w700),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

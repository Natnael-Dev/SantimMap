import 'package:flutter/material.dart';

import 'kit.dart';
import 'pages/activity.dart';
import 'pages/add.dart';
import 'pages/budget.dart';
import 'pages/home.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int at = 0;
  String? cat;
  void to(int i, {String? c}) => setState(() {
    at = i;
    cat = c;
  });

  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c), l = Look.of(c);
    const tabs = [('Home', Icons.home_rounded), ('Activity', Icons.receipt_long_rounded), ('Budget', Icons.donut_large_rounded), ('Add', Icons.add_circle_rounded)];
    final low = MediaQuery.viewPaddingOf(c).bottom;
    return PopScope(
      canPop: at == 0,
      onPopInvokedWithResult: (done, _) => done ? null : to(0),
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        body: Ground(
          child: Stack(
            children: [
              SafeArea(
                bottom: false,
                child: switch (at) {
                  0 => HomePage(onBudget: () => to(2)),
                  1 => ActivityPage(cat: cat, onClearCat: () => to(1)),
                  2 => BudgetPage(onCat: (id) => to(1, c: id)),
                  _ => AddPage(onDone: () => to(0)),
                },
              ),
              if (s.undo != null && at != 3)
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: low + 90,
                  child: Frost(
                    radius: BorderRadius.circular(24),
                    child: Material(
                      color: Colors.transparent,
                      child: Padding(
                        padding: const EdgeInsets.only(left: 18, right: 6),
                        child: Row(
                          children: [
                            Expanded(
                              child: Semantics(liveRegion: true, child: Text(s.t('saved'), style: const TextStyle(fontSize: 16))),
                            ),
                            TextButton(
                              onPressed: s.undo,
                              child: Text(s.t('undo'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              Positioned(
                left: 16,
                right: 16,
                bottom: low + 12,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(34),
                    boxShadow: const [BoxShadow(color: Color(0x29000000), blurRadius: 24, offset: Offset(0, 8), blurStyle: BlurStyle.outer)],
                  ),
                  child: Frost(
                    child: Material(
                      color: Colors.transparent,
                      child: MediaQuery.withClampedTextScaling(
                        maxScaleFactor: 1.2,
                        child: Padding(
                          padding: const EdgeInsets.all(5),
                          child: Stack(
                            children: [
                              Positioned.fill(
                                child: AnimatedAlign(
                                  duration: MediaQuery.disableAnimationsOf(c) ? Duration.zero : const Duration(milliseconds: 280),
                                  curve: Curves.easeOutCubic,
                                  alignment: Alignment(-1 + 2 * at / 3, 0),
                                  child: FractionallySizedBox(
                                    widthFactor: .25,
                                    heightFactor: 1,
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: l.accent.withValues(alpha: l.dark ? .28 : .75),
                                        borderRadius: BorderRadius.circular(28),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Row(
                                children: [
                                  for (final (i, (name, icon)) in tabs.indexed)
                                    Expanded(
                                      child: Semantics(
                                        button: true,
                                        selected: at == i,
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(28),
                                          onTap: () => to(i),
                                          child: SizedBox(
                                            height: 58,
                                            child: Column(
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              children: [
                                                Badge(
                                                  isLabelVisible: i == 1 && s.attention > 0,
                                                  backgroundColor: l.moneyOut,
                                                  smallSize: 8,
                                                  child: Icon(icon, size: 24, color: at == i ? l.ink : l.soft),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  s.t(name),
                                                  maxLines: 1,
                                                  style: TextStyle(
                                                    color: at == i ? l.ink : l.soft,
                                                    fontSize: 12.5,
                                                    height: 1.2,
                                                    fontWeight: at == i ? FontWeight.w700 : FontWeight.w500,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

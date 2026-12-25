import 'dart:math';

import 'package:flutter/material.dart';

import '../core/calendar.dart';
import '../core/ledger.dart';
import '../core/money.dart';
import '../core/sms_parser.dart';
import '../core/store.dart';
import 'kit.dart';

/// The balance as a real-size bank card. The contour lines are SantimMap's own
/// mark: every account has a different piece of the same map.
class BankCard extends StatelessWidget {
  const BankCard({super.key, this.account, this.onTap, required this.onEye});
  final Account? account; // Null shows all the money together.
  final VoidCallback? onTap;
  final VoidCallback onEye;

  static Color colorOf(Account? a) => a == null ? const Color(0xFF22242E) : colorFor(a.bank);
  static Color colorFor(Bank? b) => switch (b) {
    Bank.cbe => const Color(0xFF5A1E6B),
    Bank.telebirr => const Color(0xFF0B5CA8),
    Bank.awash => const Color(0xFF1D2B6B),
    Bank.boa => const Color(0xFF7A5200),
    Bank.dashen => const Color(0xFF1A2170),
    Bank.cbeBirr => const Color(0xFF7D2380),
    Bank.mpesa => const Color(0xFF0A7030),
    Bank.zemen => const Color(0xFFA31537),
    Bank.nib => const Color(0xFF6B3F14),
    Bank.hibret => const Color(0xFF3B1C66),
    Bank.amhara => const Color(0xFF0A4E94),
    Bank.ahadu => const Color(0xFF7A0A35),
    Bank.berhan => const Color(0xFF80570A),
    Bank.apollo => const Color(0xFF5E1520),
    Bank.abay => const Color(0xFF06435F),
    Bank.addis => const Color(0xFF0B5AA8),
    Bank.bunna => const Color(0xFF541A1A),
    Bank.coop => const Color(0xFF066A94),
    Bank.enat => const Color(0xFF1F3F7A),
    Bank.gadaa => const Color(0xFF9C1B22),
    Bank.global => const Color(0xFF0A5130),
    Bank.goh => const Color(0xFF44308F),
    Bank.hijra => const Color(0xFF0B4DA8),
    Bank.lion => const Color(0xFF1F5670),
    Bank.oromia => const Color(0xFF414A93),
    Bank.rammis => const Color(0xFF0A3E7A),
    Bank.sidama => const Color(0xFF1C6B2A),
    Bank.siinqee => const Color(0xFF9C4212),
    Bank.tsedey => const Color(0xFF1C6660),
    Bank.tsehay => const Color(0xFF1C5C2A),
    Bank.wegagen => const Color(0xFF9E400C),
    Bank.zamzam => const Color(0xFF0C6462),
    null => const Color(0xFF14523A),
  };

  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c), a = account;
    final span = switch (s.cardSpan) {
      'week' => s.thisWeek,
      'month' => s.period,
      _ => Period.day(s.now()),
    };
    final sums = Sums(s.txs.where((t) => span.contains(t.at) && (a == null || t.accountId == a.id)));
    final value = a == null ? s.balance : s.balances[a.id] ?? 0;
    final name = a == null ? s.t('allMoney') : s.accountName(a);
    const white = Colors.white;
    return Semantics(
      container: true,
      button: onTap != null,
      child: AspectRatio(
        aspectRatio: 85.6 / 53.98,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color.lerp(colorOf(a), white, .16)!, colorOf(a), Color.lerp(colorOf(a), Colors.black, .28)!],
            ),
            border: Border.all(color: const Color(0x4DFFFFFF)),
            boxShadow: [BoxShadow(color: colorOf(a).withValues(alpha: .34), blurRadius: 22, offset: const Offset(0, 10))],
          ),
          child: Material(
            color: Colors.transparent,
            clipBehavior: Clip.antiAlias,
            borderRadius: BorderRadius.circular(24),
            child: InkWell(
              onTap: onTap,
              child: CustomPaint(
                painter: _Land(a?.id ?? 0),
                child: FittedBox(
                  // Drawn at one size and scaled, so proportions never break.
                  child: SizedBox(
                    width: 320,
                    height: 320 * 53.98 / 85.6,
                    child: MediaQuery.withNoTextScaling(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 12, 13),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(color: white, fontSize: 17, fontWeight: FontWeight.w700),
                                  ),
                                ),
                                IconButton(
                                  tooltip: s.t(s.hideMoney ? 'show' : 'hide'),
                                  onPressed: onEye,
                                  icon: Icon(s.hideMoney ? Icons.visibility_off_rounded : Icons.visibility_rounded, color: white, size: 21),
                                ),
                              ],
                            ),
                            Row(
                              children: [
                                const _Chip(),
                                const SizedBox(width: 12),
                                if (a != null && a.bank != null)
                                  Text(
                                    a.digits.isEmpty ? '' : '••••  ${a.digits}',
                                    semanticsLabel: a.digits,
                                    style: figures(13, color: const Color(0xE6FFFFFF), weight: FontWeight.w500),
                                  ),
                              ],
                            ),
                            const Spacer(),
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.baseline,
                                  textBaseline: TextBaseline.alphabetic,
                                  children: [
                                    Text(
                                      s.hideMoney ? '••••••' : fmtSigned(value),
                                      style: figures(35, color: white, weight: FontWeight.w700),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(s.t('birr'), style: const TextStyle(color: white, fontSize: 15)),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              s.t(switch (s.cardSpan) {
                                'week' => 'thisWeek',
                                'month' => 'thisMonth',
                                _ => 'today',
                              }),
                              style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 2),
                            Row(children: [_side(s, sums.income, true), const SizedBox(width: 14), _side(s, sums.spent, false)]),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _side(Store s, int v, bool isIn) => Expanded(
    child: Row(
      children: [
        Text(s.t(isIn ? 'in' : 'out'), style: const TextStyle(color: Colors.white, fontSize: 13)),
        const SizedBox(width: 6),
        Flexible(child: Money(v, isIn: isIn, size: 15, light: true)),
      ],
    ),
  );
}

class _Chip extends StatelessWidget {
  const _Chip();
  @override
  Widget build(BuildContext c) => const CustomPaint(size: Size(38, 28), painter: _ChipPainter());
}

class _ChipPainter extends CustomPainter {
  const _ChipPainter();
  @override
  void paint(Canvas c, Size s) {
    c.drawRRect(RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(6)), Paint()..color = const Color(0xFFEBCB7A));
    final p = Paint()
      ..color = const Color(0xFF8A6A1E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final w = s.width, h = s.height;
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(w / 2, h / 2), width: w * .34, height: h * .5), const Radius.circular(4)), p);
    for (final y in [h * .36, h * .64]) {
      c.drawLine(Offset(0, y), Offset(w * .33, y), p);
      c.drawLine(Offset(w * .67, y), Offset(w, y), p);
    }
    c.drawLine(Offset(w / 2, 0), Offset(w / 2, h * .25), p);
    c.drawLine(Offset(w / 2, h * .75), Offset(w / 2, h), p);
  }

  @override
  bool shouldRepaint(_) => false;
}

class _Land extends CustomPainter {
  const _Land(this.seed);
  final int seed;
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = const Color(0x24FFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final r = Random(seed * 7 + 3), a = r.nextDouble() * 6, b = r.nextDouble() * 6;
    final mid = Offset(s.width * (.72 + r.nextDouble() * .2), s.height * (.2 + r.nextDouble() * .4));
    for (var i = 1; i < 11; i++) {
      final path = Path(), base = s.width * .052 * i;
      for (var k = 0; k <= 72; k++) {
        final t = k / 72 * 2 * pi;
        final d = base * (1 + .16 * sin(2 * t + a) + .09 * sin(3 * t + b + i * .12));
        final o = mid + Offset(cos(t) * d * 1.25, sin(t) * d);
        k == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
      }
      c.drawPath(path, p);
    }
  }

  @override
  bool shouldRepaint(_Land o) => o.seed != seed;
}

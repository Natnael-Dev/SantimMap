import 'package:flutter/material.dart';

import '../core/calendar.dart';
import '../core/ledger.dart';
import '../core/money.dart';
import '../core/sms_parser.dart';
import '../core/store.dart';
import 'kit.dart';

const _paper = Color(0xFFFBF7EC);

/// A bank-card shaped slip that says in words what came in and what went out.
/// It never shows how much money there is; the edge has the bank's colour.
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
    return Semantics(
      container: true,
      button: onTap != null,
      child: AspectRatio(
        aspectRatio: 85.6 / 53.98,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: _paper,
            borderRadius: BorderRadius.circular(24),
            boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 22, offset: Offset(0, 10))],
          ),
          child: Material(
            color: Colors.transparent,
            clipBehavior: Clip.antiAlias,
            borderRadius: BorderRadius.circular(24),
            child: InkWell(
              onTap: onTap,
              child: FittedBox(
                // Drawn at one size and scaled, so proportions never break.
                child: SizedBox(
                  width: 320,
                  height: 320 * 53.98 / 85.6,
                  child: MediaQuery.withNoTextScaling(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(width: 12, color: colorOf(a)),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 10, 14, 18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _head(s, a),
                                const Spacer(),
                                Text(
                                  s.t(switch (s.cardSpan) {
                                    'week' => 'thisWeek',
                                    'month' => 'thisMonth',
                                    _ => 'today',
                                  }),
                                  style: const TextStyle(color: Color(0xFF565862), fontSize: 14, fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 4),
                                _line(s, sums.income, const Color(0xFF14683C), 'cameIn', 'noneIn'),
                                _line(s, sums.spent, const Color(0xFFB92518), 'wentOut', 'noneOut'),
                              ],
                            ),
                          ),
                        ),
                      ],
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

  Widget _head(Store s, Account? a) => Row(
    children: [
      if (a != null) ...[BankLogo(a.bank, size: 32), const SizedBox(width: 10)],
      Expanded(
        child: Text(
          a == null ? s.t('allMoney') : s.accountName(a),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: ink, fontSize: 17, fontWeight: FontWeight.w700),
        ),
      ),
      if (a?.bank != null && a!.digits.isNotEmpty)
        Text(
          '•• ${a.digits}',
          semanticsLabel: a.digits,
          style: figures(13, color: ink),
        ),
      IconButton(
        tooltip: s.t(s.hideMoney ? 'show' : 'hide'),
        onPressed: onEye,
        icon: Icon(s.hideMoney ? Icons.visibility_off_rounded : Icons.visibility_rounded, color: ink, size: 21),
      ),
    ],
  );

  /// "1,250 birr came in." While amounts are hidden, zero is hidden as well.
  Widget _line(Store s, int v, Color color, String end, String none) {
    TextStyle style(Color k) =>
        TextStyle(color: k, fontSize: 23, height: 1.25, fontWeight: FontWeight.w700, letterSpacing: s.am ? 0 : -.4, fontFeatures: const [FontFeature.tabularFigures()]);
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text.rich(
        TextSpan(
          children: v == 0 && !s.hideMoney ? [TextSpan(text: s.t(none))] : [TextSpan(text: '${s.hid(fmt(v))} ${s.t('birr')}', style: style(color)), TextSpan(text: ' ${s.t(end)}')],
        ),
        maxLines: 1,
        style: style(ink),
      ),
    );
  }
}

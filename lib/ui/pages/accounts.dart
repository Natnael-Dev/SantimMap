import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/money.dart';
import '../bank_card.dart';
import '../kit.dart';

class AccountsPage extends StatelessWidget {
  const AccountsPage({super.key});
  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c);
    return SubPage(
      title: s.t('Accounts'),
      children: [
        for (final a in s.accounts)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BankCard(account: a, onEye: () => s.set('hide', s.hideMoney ? '0' : '1')),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                  child: Line(s.t('balanceNow'), s.hid('${fmtSigned(s.balances[a.id] ?? 0)} ${s.t('birr')}'), strong: true),
                ),
                Wrap(
                  children: [
                    TextButton.icon(
                      onPressed: () async {
                        final v = await askText(c, s.t('name'), initial: s.accountName(a));
                        if (v != null) await s.nameAccount(a, v);
                      },
                      icon: const Icon(Icons.edit_rounded, size: 18),
                      label: Text(s.t('name')),
                    ),
                    if (a.bank == null)
                      TextButton.icon(
                        onPressed: () async {
                          final v = await askAmount(c, s.t('cashHave'), initial: max(0, s.balances[a.id] ?? 0), zero: true);
                          if (v != null) await s.setCashBalance(v);
                        },
                        icon: const Icon(Icons.payments_rounded, size: 18),
                        label: Text(s.t('cashHave')),
                      ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}

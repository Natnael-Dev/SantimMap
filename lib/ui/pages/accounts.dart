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
        Paper(
          children: [
            Item(
              s.hideMoney ? Icons.visibility_off_rounded : Icons.visibility_rounded,
              s.t('showAccounts'),
              help: s.t('showAccountsHelp'),
              on: !s.hideMoney,
              onSwitch: (v) => s.set('hide', v ? '0' : '1'),
            ),
          ],
        ),
        for (final a in s.accounts)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BankCard(account: a),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                  child: Line(s.t('balanceNow'), s.hid('${fmtSigned(s.balances[a.id] ?? 0)} ${s.t('birr')}', s.hidesAccount(a.id)), strong: true),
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
                          final v = await askAmount(c, s.t('cashHave'), initial: s.hidesAccount(a.id) ? null : max(0, s.balances[a.id] ?? 0), zero: true);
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

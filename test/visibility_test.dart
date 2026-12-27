import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:santimmap/core/ledger.dart';
import 'package:santimmap/core/store.dart';
import 'package:santimmap/main.dart';
import 'package:santimmap/ui/bank_card.dart';
import 'package:santimmap/ui/kit.dart';
import 'package:santimmap/ui/notices.dart';
import 'package:santimmap/ui/pages/accounts.dart';
import 'package:santimmap/ui/pages/budget.dart';
import 'package:santimmap/ui/pages/check.dart';
import 'package:santimmap/ui/pages/people.dart';
import 'package:santimmap/ui/pages/sort.dart';
import 'package:santimmap/ui/pages/where.dart';
import 'package:santimmap/ui/shell.dart';
import 'package:santimmap/ui/tx_sheet.dart';

import 'support.dart';

/// Every amount below is used once, so that a leak shows where it came from.
/// All are of the CBE account, which is the one that is hidden.
const secret = ['1,111.11', '1111.11', '7,777.77', '7777.77', '1,111', '7,777', '3,333.33', '3333.33', '3,333', '91,919.19', '91919.19', '88,030.31', '95,252.52', '91,919'];
final inbox = [
  RawSms('CBE', 'Dear xyz your Account 1*****0001 has been Credited with ETB 7,777.77. Your Current Balance is ETB 95,252.52.', ms(25, 9)),
  RawSms('CBE', 'Dear xyz your Account 1*****0001 has been debited with ETB 3,333.33. Your Current Balance is ETB 91,919.19.', ms(25, 10)),
  RawSms('CBE', 'A transfer of ETB 1,111.11 took place. Your balance is ETB 88,030.31', ms(25, 11)),
  RawSms(
    '127',
    'Dear xyz You have paid ETB 40.00 for goods purchased from 1234 - Example Store on 25/12/2026 12:00:00. Your transaction number is EXA0000001. Your current balance is ETB 60.00.',
    ms(25, 12),
  ),
];

void main() {
  late FakeNative native;
  late Store s;

  Future<void> start(WidgetTester t, {List<RawSms>? messages}) async {
    t.view.physicalSize = const Size(400, 6000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    native = FakeNative()
      ..allowed = true
      ..inbox = messages ?? inbox;
    await t.runAsync(() async {
      s = await openStore(native);
      for (final k in ['onboarded', 'askedNotify', 'sms', 'notify']) {
        await s.set(k, '1');
      }
      await s.set('limit', '2000000');
      await s.sync();
    });
  }

  Future<void> show(WidgetTester t, [Widget? page]) async {
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(SantimMapApp(s));
    await t.pumpAndSettle();
    if (page != null) {
      go(t.element(find.byType(Shell)), page);
      await t.pumpAndSettle();
    }
  }

  Future<void> end(WidgetTester t) async {
    await t.pump(const Duration(seconds: 8));
    await t.pumpWidget(const SizedBox());
    await t.runAsync(() => s.ledger.db.close());
  }

  /// Everything a person can see, and everything a screen reader says.
  String all(WidgetTester t) {
    final out = StringBuffer();
    for (final x in t.widgetList(find.byWidgetPredicate((w) => w is RichText || w is EditableText || w is Semantics || w is Tooltip))) {
      if (x is RichText) out.writeln(x.text.toPlainText());
      if (x is EditableText) out.writeln(x.controller.text);
      if (x is Semantics) out.writeln('${x.properties.label ?? ''} ${x.properties.value ?? ''}');
      if (x is Tooltip) out.writeln(x.message ?? '');
    }
    return '$out';
  }

  void clean(WidgetTester t, String where) {
    final seen = all(t);
    for (final a in secret) {
      expect(seen, isNot(contains(a)), reason: '$a on $where');
    }
  }

  Map<String, Widget Function()> pages() => {
    'Home': () => const SizedBox(),
    'Accounts': () => const AccountsPage(),
    'Where, month': () => const WherePage(),
    'Where, week': () => const WherePage(weekly: true),
    'Budget': () => Material(child: BudgetPage(onCat: (_) {})),
    'Check': () => const CheckPage(),
    'Sort': () => const SortPage(),
  };

  testWidgets('a hidden account does not leak on any page, the widget or a notification', (t) async {
    await start(t);
    final cbe = s.accounts.firstWhere((a) => a.digits == '0001');
    await show(t);
    expect(all(t), contains('3,333.33'), reason: 'it does show before');
    await t.runAsync(() => s.maskAccount(cbe.id, true));
    for (final MapEntry(:key, :value) in pages().entries) {
      await show(t, key == 'Home' ? null : value());
      clean(t, key);
      if (key == 'Accounts') expect(all(t), contains('60 birr'), reason: 'the other account still shows');
    }
    await show(t);
    await t.tap(find.text('Activity').last);
    await t.pumpAndSettle();
    clean(t, 'Activity');
    expect(all(t), contains('40'), reason: 'the other account still shows');
    await t.enterText(find.byType(TextField), '3333');
    await t.pumpAndSettle();
    expect(find.byType(TxRow), findsNothing, reason: 'searching must not confirm an amount');
    await t.enterText(find.byType(TextField), '');
    await t.pumpAndSettle();
    await t.tap(find.byType(TxRow).at(1));
    await t.pumpAndSettle();
    clean(t, 'Payment');
    expect(native.widget, ('', ''));
    await t.runAsync(() async {
      await sendDaily(s);
      await s.set('limit', '340000');
      await budgetAlert(s);
    });
    expect(native.told, hasLength(1), reason: 'the daily one. A message about the budget would tell how full it is');
    expect('${native.told}', isNot(contains(RegExp(r'\d'))));
    await end(t);
  });

  testWidgets('the switch for all covers everything and gives each choice back', (t) async {
    await start(t);
    final [cbe, tele, ...] = s.accounts;
    await t.runAsync(() => s.maskAccount(tele.id, true));
    (bool, bool) state() => (s.hidesAccount(cbe.id), s.hidesAccount(tele.id));
    expect(state(), (false, true));
    await t.runAsync(() => s.set('hide', '1'));
    expect(state(), (true, true));
    for (final MapEntry(:key, :value) in pages().entries) {
      await show(t, key == 'Home' ? null : value());
      clean(t, key);
      expect(all(t), isNot(matches(RegExp(r'\d+(\.\d+)? birr|[+−]\d'))), reason: key);
    }
    // One eye cannot open its account while all are hidden, and says so.
    await show(t, const AccountsPage());
    await t.tap(find.byType(Eye).first);
    await t.pumpAndSettle();
    expect(find.text('All accounts are hidden now.'), findsOneWidget);
    expect(state(), (true, true));
    await t.tap(find.text('Show'));
    await t.pumpAndSettle();
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await t.pumpAndSettle();
    expect(state(), (false, true), reason: 'the choices are as before');
    await end(t);
  });

  testWidgets('week and month hide on their own, and stay hidden after a restart', (t) async {
    await start(t);
    await show(t);
    Future<void> eye(String label) async {
      await t.runAsync(() async {
        await t.tap(find.bySemanticsLabel(label));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await t.pumpAndSettle();
    }

    await eye('Hide amounts: This week');
    expect((s.hidesWeek, s.hidesMonth, s.hidesToday), (true, false, false));
    await eye('Hide amounts: This month');
    await eye('Show amounts: This week');
    expect((s.hidesWeek, s.hidesMonth, s.hidesToday), (false, true, false));
    await show(t, Material(child: BudgetPage(onCat: (_) {})));
    expect(all(t), isNot(contains('3,373')), reason: 'the budget is the month');
    final again = Store(s.ledger, native, clock: () => now);
    await t.runAsync(again.load);
    expect((again.hidesWeek, again.hidesMonth), (false, true));
    again.dispose();
    await end(t);
  });

  testWidgets('a sum hides only while the hidden account is in it', (t) async {
    await start(t, messages: [inbox.last, RawSms('CBE', inbox[1].body, ms(2, 10))]);
    final cbe = s.accounts.firstWhere((a) => a.digits == '0001');
    await t.runAsync(() => s.maskAccount(cbe.id, true));
    expect((s.hidesToday, s.hidesWeek, s.hidesMonth), (false, false, true), reason: 'CBE paid on the 2nd only');
    expect(s.hidesPerDay, isTrue, reason: 'it uses the money held');
    await end(t);
  });

  testWidgets('an order, a filled box or the other half of a transfer tells nothing', (t) async {
    // The same amount leaves the hidden account and comes into the other one.
    await start(
      t,
      messages: [
        ...inbox,
        RawSms(
          '127',
          'Dear xyz You have received ETB 3,333.33 from Example Bank on 25/12/2026 10:05:00. Your transaction number is EXA0000002. Your current balance is ETB 3,393.33.',
          ms(25, 10) + 300000,
        ),
      ],
    );
    expect(s.pairs, hasLength(1));
    await t.runAsync(() async {
      await s.maskAccount(s.accounts.firstWhere((a) => a.digits == '0001').id, true);
      for (final (who, much) in [('B small', 100), ('A big', 900000), ('C middle', 5000)]) {
        await s.addDebt(who, much, null);
      }
      await s.setCap('food', 123400);
    });
    expect(s.pairs, isEmpty, reason: 'the visible half would tell the hidden one');
    await t.runAsync(() => s.set('hide', '1'));
    await show(t, const PeoplePage());
    final y = [
      for (final n in ['A big', 'B small', 'C middle']) t.getTopLeft(find.text(n)).dy,
    ];
    expect(y, [...y]..sort(), reason: 'by name, not by size');
    await show(t, Material(child: BudgetPage(onCat: (_) {})));
    await t.tap(find.byIcon(Icons.edit_rounded).first);
    await t.pumpAndSettle();
    expect(t.widget<EditableText>(find.byType(EditableText)).controller.text, isEmpty);
    await t.runAsync(() => s.set('hide', '0'));
    expect(native.cleared, greaterThan(0), reason: 'messages on the screen go when something is hidden');
    await end(t);
  });

  testWidgets('an eye is only about its own thing, and says what else hides it', (t) async {
    await start(t);
    await t.runAsync(() => s.set('cardSpan', 'month'));
    await t.runAsync(() => s.set('hideMonth', '1'));
    final cbe = s.accounts.firstWhere((a) => a.digits == '0001');
    await show(t);
    final cards = find.descendant(of: find.byType(BankCard), matching: find.byType(RichText));
    final words = [for (final w in t.widgetList<RichText>(cards)) w.text.toPlainText()].join('|');
    expect(words, allOf(contains('••••'), contains('This month, '), isNot(contains(RegExp(r'\d,\d')))));
    await t.drag(find.byType(BankCard).first, const Offset(-340, 0));
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel('Hide amounts: ${s.accountName(cbe)}'));
    await t.pumpAndSettle();
    expect((s.accountMasked(cbe.id), s.hideMonth), (true, true));
    // The total of everything covers the month as well while the month is hidden.
    await t.tap(find.text('Activity').last);
    await t.pumpAndSettle();
    await t.runAsync(() => s.maskAccount(cbe.id, false));
    await t.pumpAndSettle();
    await t.tap(find.text('All').last);
    await t.pumpAndSettle();
    final total = find.descendant(of: find.byKey(const ValueKey('total')), matching: find.byType(RichText));
    expect([for (final w in t.widgetList<RichText>(total)) w.text.toPlainText()].join(' '), isNot(contains(RegExp(r'\d,\d'))));
    expect(find.text('Includes a week or month you hid'), findsOneWidget);
    await end(t);
  });

  testWidgets('a hidden budget sends no message about how full it is', (t) async {
    await start(t);
    await t.runAsync(() async {
      await s.set('limit', '100');
      await s.set('hideMonth', '1');
      await budgetAlert(s);
      expect(native.told, isEmpty);
      await s.set('hideMonth', '0');
      await budgetAlert(s);
      expect(native.told, hasLength(1));
    });
    await end(t);
  });
}

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:santimmap/core/backup.dart';
import 'package:santimmap/core/calendar.dart';
import 'package:santimmap/core/ledger.dart';
import 'package:santimmap/core/money.dart';
import 'package:santimmap/core/version.dart';
import 'package:santimmap/core/sms_parser.dart';
import 'package:santimmap/core/store.dart';
import 'package:santimmap/main.dart';
import 'package:santimmap/ui/pages/where.dart';
import 'package:santimmap/ui/pages/people.dart';
import 'package:santimmap/ui/pages/accounts.dart';
import 'package:santimmap/ui/pages/check.dart';
import 'package:santimmap/ui/pages/sort.dart';
import 'package:santimmap/ui/shell.dart';
import 'package:santimmap/ui/bank_card.dart';
import 'package:santimmap/ui/kit.dart';
import 'package:santimmap/ui/notices.dart';
import 'package:santimmap/ui/tx_sheet.dart';

import 'fixtures.dart';
import 'support.dart';

/// Invented messages that follow the bank layouts, for a believable month.
List<RawSms> month() {
  String cbe(int n, String amt, String to, String bal, String total) => cbeTransfer
      .replaceFirst('ETB 150.00', 'ETB $amt')
      .replaceFirst('Example Person Two', to)
      .replaceFirst('ETB 640.15', 'ETB $bal')
      .replaceFirst('ETB 150.61', 'ETB $total')
      .replaceFirst('v2-exampleONLY000000001', 'v2-exampleONLY00000001$n');
  return [
    RawSms(
      'CBE',
      'Dear xyz your Account 1*****0001 has been Credited with ETB 24,500.00 from Example Employer, on 01/12/2026 at 09:12:00 with Ref No FTEXA0000001. Your Current Balance is ETB 27,420.00.',
      ms(1, 9, 12),
    ),
    RawSms('CBE', cbe(1, '7,500.00', 'Example Landlord', '19,919.39', '7,500.61'), ms(2, 18, 40)),
    RawSms('CBE', cbe(2, '1,850.00', 'Example Shoes', '18,068.78', '1,850.61'), ms(15, 16, 40)),
    RawSms('CBE', cbe(3, '1,430.00', 'Example Supermarket', '16,638.17', '1,430.61'), ms(18, 18, 5)),
    RawSms('127', telebirrPackage, ms(24, 12, 57)),
    RawSms('Awash Bank', awashTransfer, ms(25, 10, 5)),
    RawSms('Awash Bank', awashSurvey, ms(25, 10, 6)),
    RawSms('CBE', cbe(4, '150.00', 'Example Person Two', '16,487.56', '150.61'), ms(25, 12, 14)),
  ];
}

final shots = Platform.environment['SHOTS'];

void main() {
  late FakeNative native;
  late Store s;
  final boundary = GlobalKey();

  setUpAll(() async {
    for (final (f, weights) in [
      ('Instrument', [400, 500, 600, 700]),
      ('Ethiopic', [400, 700]),
    ]) {
      final l = FontLoader(f);
      for (final w in weights) {
        l.addFont(rootBundle.load('assets/fonts/$f-$w.ttf'));
      }
      await l.load();
    }
    final icons = File('${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf').readAsBytesSync();
    await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icons)))).load();
  });

  Future<void> start(WidgetTester t, {bool ready = true, Map<String, String> kv = const {}, List<RawSms>? inbox, Size size = const Size(390, 844), double text = 1}) async {
    t.view.physicalSize = size * 2;
    t.view.devicePixelRatio = 2;
    t.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    native = FakeNative()
      ..inbox = inbox ?? month()
      ..allowed = ready;
    await t.runAsync(() async {
      s = await openStore(native);
      if (ready) {
        await s.ledger.put('onboarded', '1');
        await s.ledger.put('askedNotify', '1');
        await s.ledger.put('sms', '1');
      }
      for (final e in kv.entries) {
        await s.ledger.put(e.key, e.value);
      }
      await s.load();
      if (ready) await s.sync();
    });
    await t.pumpWidget(RepaintBoundary(key: boundary, child: SantimMapApp(s)));
    await t.pumpAndSettle();
  }

  // Database work runs outside the fake clock, so give it real time.
  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 4; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
      await t.pumpAndSettle();
    }
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f.first);
    await t.pumpAndSettle();
    await t.tap(f.first);
    await settle(t);
  }

  Future<void> shot(WidgetTester t, String name) async {
    expect(t.takeException(), isNull, reason: name);
    if (shots == null) return;
    await t.runAsync(() async {
      final img = await (boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 1);
      File('$shots/$name.png').writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    });
  }

  Future<void> end(WidgetTester t) async {
    await t.pump(const Duration(seconds: 8));
    await t.pumpWidget(const SizedBox());
    await t.runAsync(() => s.ledger.db.close());
  }

  Finder nav(String x) => find.descendant(of: find.byType(Shell), matching: find.text(x)).last;

  testWidgets('first run: allow SMS and land on a filled Home', (t) async {
    await start(t, ready: false);
    await shot(t, '01-welcome');
    await tap(t, find.text('Read my bank messages'));
    expect(find.text('Choose your banks'), findsOneWidget);
    expect(find.textContaining('12 messages'), findsOneWidget);
    await shot(t, '01b-banks');
    await tap(t, find.text('Continue'));
    expect(find.text('Budget'), findsOneWidget);
    expect(s.lock, isTrue, reason: 'locked by default when the phone has a lock');
    expect(native.plan, (true, 21 * 60 + 30), reason: 'daily message on by default');
    expect(s.txs.length, 7);
    await shot(t, '02-home');
    await end(t);
  });

  testWidgets('first run: refusing SMS keeps the by-hand way open', (t) async {
    await start(t, ready: false);
    native.grant = false;
    await tap(t, find.text('Read my bank messages'));
    expect(find.text('Open phone settings'), findsOneWidget);
    await tap(t, find.text('Cancel'));
    expect(s.onboarded, isFalse);
    await tap(t, find.text('I will add payments by hand'));
    expect(find.text('No payments yet'), findsOneWidget);
    await shot(t, '03-home-empty');
    await end(t);
  });

  testWidgets('figures are right', (t) async {
    await start(t, kv: {'limit': '2000000'});
    expect(s.balance, 1648756 + 3550 + 41020);
    expect(s.month.income, 2450000);
    expect(s.month.spent, 750061 + 185061 + 143061 + 1000 + 9563 + 15061);
    expect(s.left, 2000000 - s.month.spent);
    expect(s.perDay, (2000000 - s.month.spent) ~/ 7 ~/ 100 * 100);
    expect(s.gaps, isEmpty);
    expect(s.issues, isEmpty);
    await s.setLimitForTest(t, 90000000);
    expect(s.perDay, s.balance ~/ 7 ~/ 100 * 100, reason: 'never more than the money held');
    await end(t);
  });

  testWidgets('sort a payment, undo it, then always', (t) async {
    await start(t);
    final n = s.unsorted.length;
    await tap(t, nav('Activity'));
    await tap(t, find.textContaining('to sort'));
    await shot(t, '04-sort');
    await tap(t, find.text('Family'));
    expect(s.unsorted.length, n - 1);
    await t.runAsync(() => s.undo!());
    expect(s.unsorted.length, n);
    await t.pumpAndSettle();
    final party = s.unsorted.first.party!;
    await tap(t, find.byType(Checkbox));
    await tap(t, find.text('Food'));
    expect(s.txs.where((x) => x.party == party).every((x) => x.cat == 'food'), isTrue);
    await end(t);
  });

  testWidgets('always works for a renamed person, and a shared reference can be corrected', (t) async {
    await start(t);
    final x = s.txs.firstWhere((x) => x.party == 'Example Landlord');
    await t.runAsync(() async {
      await s.rename(x, 'Abebe');
      await s.always(s.txs.firstWhere((y) => y.id == x.id), 'home');
      expect((await s.rules()).keys, containsAll(['abebe', 'example landlord']));
      // Money out and money in between own accounts, with one reference.
      native.inbox = [
        for (final (n, w) in [(1, 'debited'), (2, 'credited')])
          RawSms('Awash', 'Your account 1**000$n has been $w with ETB 10.00. Ref FTEXA0000077. Your balance is ETB 5$n.00.', ms(25, 13, n)),
      ];
      await s.sync();
      final out = s.txs.firstWhere((y) => y.ref == 'FTEXA0000077' && !y.isIn);
      await s.correct(out, isIn: true, total: 1000);
      expect(s.txs.firstWhere((y) => y.id == out.id).isIn, isTrue);
    });
    await end(t);
  });

  testWidgets('an update that learns banks reads their older messages', (t) async {
    await start(t);
    native.inbox = [...month(), RawSms('BOA', 'Your account 1****0009 was debited with ETB 500.00. Available Balance: ETB 1,200.50.', ms(3, 9))];
    await t.runAsync(() async {
      await s.sync();
      expect(s.txs.any((x) => s.account(x.accountId).bank == Bank.boa), isFalse, reason: 'older than the last read');
      await s.set('reader', '1');
      final n = s.txs.length;
      await s.sync();
      expect(s.txs.length, n + 1);
    });
    await end(t);
  });

  testWidgets('the card and the widget tell in and out, never the money held', (t) async {
    await start(t);
    final held = [fmt(s.balance), for (final b in s.balances.values) fmt(b)];
    Finder onCard(String x) => find.descendant(of: find.byType(BankCard).first, matching: find.textContaining(x, findRichText: true));
    expect(onCard('Nothing came in.'), findsOneWidget);
    expect(onCard('246.24 birr went out.'), findsOneWidget);
    for (final h in held.where((h) => h != '0')) {
      expect(find.textContaining(h, findRichText: true), findsNothing, reason: h);
    }
    expect(native.widget, ('0', '24624'));
    await t.runAsync(() => s.set('hide', '1'));
    await t.pumpAndSettle();
    expect(onCard('Nothing'), findsNothing, reason: 'hidden amounts do not give zero away');
    expect(native.widget, ('', ''));
    await t.runAsync(() => s.set('hide', '0'));
    await t.pumpAndSettle();
    await tap(t, find.byType(BankCard));
    expect(find.text('${fmtSigned(s.balances[s.accounts.first.id]!)} birr'), findsOneWidget, reason: 'the balance is one tap away');
    await shot(t, '02b-accounts');
    await end(t);
  });

  testWidgets('add money out and money in', (t) async {
    await start(t);
    final before = s.balance;
    await tap(t, nav('Add'));
    for (final k in ['1', '2', '0', '.', '5']) {
      await tap(t, find.text(k));
    }
    await tap(t, find.text('Food'));
    await shot(t, '05-add');
    await tap(t, find.text('Save'));
    expect(s.balance, before - 12050);
    await tap(t, nav('Add'));
    await tap(t, find.textContaining('Money in'));
    await tap(t, find.text('9'));
    await tap(t, find.text('Gift'));
    await tap(t, find.text('Save'));
    expect(s.balance, before - 12050 + 900);
    await end(t);
  });

  testWidgets('activity: filters, search and the payment sheet', (t) async {
    await start(t);
    await tap(t, nav('Activity'));
    await shot(t, '06-activity');
    expect(find.byKey(const ValueKey('total')), findsOneWidget);
    await tap(t, find.byType(Pill).at(1));
    expect(s.sumsOf(s.period).spent, greaterThan(0));
    expect(
      find.descendant(of: find.byKey(const ValueKey('total')), matching: find.text('0')),
      findsOneWidget,
      reason: 'only money out is left',
    );
    await tap(t, find.byType(Pill).at(1));
    await t.drag(find.byType(ListView), const Offset(0, 900));
    await t.pumpAndSettle();
    await tap(t, find.text('Today').first);
    expect(find.byType(Paper), findsNWidgets(2), reason: 'the total and one day');
    await t.enterText(find.byType(TextField), 'landlord');
    await settle(t);
    expect(find.byType(Paper), findsNWidgets(2), reason: 'a search looks at every day');
    await tap(t, find.text('Example Landlord'));
    expect(find.text('Service charge'), findsOneWidget);
    expect(find.text('Disaster recovery'), findsOneWidget);
    expect(find.text('7,500.61'), findsWidgets);
    await shot(t, '07-payment');
    await tap(t, find.text('Rent'));
    expect(s.month.byCat['home'], 750061);
    await tap(t, find.text('Delete'));
    await tap(t, find.text('Tap again to delete'));
    expect(s.txs.length, 6);
    await end(t);
  });

  testWidgets('budget: set, change and remove limits', (t) async {
    await start(t);
    await t.runAsync(() async {
      for (final (p, k) in [('Example Landlord', 'home'), ('Example Shoes', 'shopping'), ('Example Supermarket', 'food')]) {
        await s.ledger.learn(p, k);
      }
      await s.load();
    });
    await tap(t, nav('Budget'));
    await tap(t, find.text('Set a monthly limit'));
    await t.enterText(find.byType(TextField), '26000');
    await settle(t);
    await tap(t, find.text('Save'));
    expect(s.limit, 2600000);
    await t.runAsync(() => s.setCap('food', 100000));
    await t.pumpAndSettle();
    await shot(t, '08-budget');
    await t.drag(find.byType(ListView), const Offset(0, -500));
    await t.pumpAndSettle();
    expect(find.textContaining('Over 430'), findsOneWidget);
    await shot(t, '09-budget-limits');
    await t.drag(find.byType(ListView), const Offset(0, 900));
    await t.pumpAndSettle();
    await tap(t, find.byIcon(Icons.edit_rounded));
    await tap(t, find.text('Remove limit'));
    expect(s.limit, isNull);
    await end(t);
  });

  testWidgets('needs a check: unclear, new layout, gap and own transfer', (t) async {
    await start(
      t,
      inbox: [
        ...month(),
        RawSms('CBE', 'A transfer of ETB 50.00 took place. Your balance is ETB 16,437.56', ms(25, 12, 30)),
        RawSms('CBE', cbeTransfer.replaceFirst('640.15', '16,000.00').replaceFirst('000000001 ', '999999999 '), ms(25, 13)),
        RawSms(
          '127',
          'Dear xyz You have received ETB 150.00 from Example Person Two on 25/12/2026 13:01:00. Your transaction number is EXA0000009. Your current balance is ETB 185.50.',
          ms(25, 13, 1),
        ),
      ],
    );
    expect((s.issues.length, s.gaps.length, s.pairs.length), (1, 1, 1));
    final spent = s.month.spent;
    await tap(t, nav('Activity'));
    await tap(t, find.textContaining('to check'));
    await shot(t, '10-check');
    await tap(t, find.textContaining('Went out'));
    expect(s.issues, hasLength(1), reason: 'the amount is asked for, not guessed');
    await t.enterText(find.byType(TextField), '50');
    await settle(t);
    await tap(t, find.text('Save'));
    expect(s.issues, isEmpty);
    expect(s.month.spent, spent + 5000);
    final pair = s.pairs.single;
    await t.runAsync(() => s.joinPair(pair));
    expect(s.month.spent, spent + 5000 - pair.from.amount, reason: 'own transfers are not spending, but their charge is');
    expect(s.month.income, 2450000);
    await t.runAsync(() => s.fillGap(s.gaps.single));
    expect(s.gaps, isEmpty);
    final wrong = s.toCheck.first;
    await t.runAsync(() => s.correct(wrong, isIn: false, total: 999));
    expect(s.txs.firstWhere((x) => x.id == wrong.id).signed, -999);
    await end(t);
  });

  testWidgets('a message about a payment added by hand is asked about in plain words', (t) async {
    const card = 'Purchase of ETB 250.00 at EXAMPLE SHOP with your card 4***0001.';
    await start(t, inbox: [RawSms('CBE', cbeTransfer, ms(24, 9))]);
    await t.runAsync(() async {
      await s.add(accountId: s.accounts.firstWhere((a) => a.bank == Bank.cbe).id, isIn: false, amount: 25000, at: DateTime(2026, 12, 24, 12));
      native.inbox = [...native.inbox, RawSms('CBE', card, ms(24, 13))];
      await s.sync();
    });
    await settle(t);
    final spent = s.month.spent;
    await tap(t, nav('Activity'));
    await tap(t, find.textContaining('to check'));
    expect(find.textContaining('added this payment yourself'), findsOneWidget);
    await tap(t, find.text('I added it already'));
    expect((s.issues.length, s.month.spent), (0, spent));
    await end(t);
  });

  testWidgets('people, accounts, where it went and settings open', (t) async {
    await start(t, kv: {'limit': '2600000'});
    await tap(t, find.byTooltip('People'));
    await tap(t, find.text('Add a loan'));
    await t.enterText(find.byType(TextField).at(0), 'Example Friend');
    await t.enterText(find.byType(TextField).at(1), '300');
    await settle(t);
    await tap(t, find.text('Save'));
    expect(s.people, {'Example Friend': 30000});
    await shot(t, '11-people');
    await tap(t, find.text('Mark as settled'));
    expect(s.people, {'Example Friend': 0});
    await tap(t, find.byTooltip('Back'));
    await t.drag(find.byType(ListView).first, const Offset(0, -600));
    await t.pumpAndSettle();
    await tap(t, find.text('This month').last);
    await shot(t, '12-where');
    await tap(t, find.text('Week'));
    await shot(t, '12-where-week');
    await tap(t, find.byTooltip('Back'));
    await t.drag(find.byType(ListView).first, const Offset(0, 900));
    await t.pumpAndSettle();
    await tap(t, find.text('All accounts'));
    await shot(t, '13-accounts');
    await tap(t, find.byTooltip('Back'));
    await t.drag(find.byType(ListView).first, const Offset(0, 900));
    await settle(t);
    await tap(t, find.byTooltip('Settings'));
    await shot(t, '14-settings');
    for (var i = 1; i < 4; i++) {
      await t.drag(find.byType(ListView).last, const Offset(0, -640));
      await t.pumpAndSettle();
      await shot(t, '14-settings-$i');
    }
    await end(t);
  });

  testWidgets('the card shows today, Home shows week and month', (t) async {
    await start(t);
    // 25 December 2026 is a Friday, so the week began on Monday the 21st.
    expect((s.today.income, s.today.spent), (0, 9563 + 15061));
    expect(s.week.spent, 1000 + 9563 + 15061);
    expect(s.month.spent, greaterThan(s.week.spent));
    Finder card(String x) => find.descendant(of: find.byType(BankCard).first, matching: find.textContaining(x, findRichText: true));
    expect(card('Today'), findsOneWidget);
    expect(card('246.24 birr went out.'), findsOneWidget);
    expect(find.text('This week'), findsOneWidget);
    expect(find.textContaining('to sort'), findsNothing);
    await t.runAsync(() => s.set('cardSpan', 'month'));
    await t.pumpAndSettle();
    expect(card('24,500 birr came in.'), findsOneWidget);
    await end(t);
  });

  test('week bounds', () {
    final d = DateTime(2026, 12, 27, 23, 59); // A Sunday.
    expect(Period.week(d, sunday: false).start, DateTime(2026, 12, 21));
    expect(Period.week(d, sunday: true).start, DateTime(2026, 12, 27));
    expect(Period.week(DateTime(2027), sunday: false).start, DateTime(2026, 12, 28));
  });

  testWidgets('a bank that is off is not read or counted, and comes back whole', (t) async {
    await start(t);
    final all = (s.balance, s.txs.length, s.month.spent);
    await t.runAsync(() => s.setBank(Bank.cbe, false));
    expect(s.balance, 3550 + 41020);
    expect(s.txs.every((x) => s.account(x.accountId).bank != Bank.cbe), isTrue);
    expect(s.accounts.any((a) => a.bank == Bank.cbe), isFalse);
    native.inbox = [
      ...native.inbox,
      RawSms('CBE', cbeTransfer.replaceFirst('v2-exampleONLY000000001', 'v2-exampleONLY000000077').replaceFirst('640.15', '16,336.95'), ms(25, 13, 30)),
    ];
    await t.runAsync(() => s.sync());
    expect((await t.runAsync(() => s.ledger.txs()))!.length, all.$2, reason: 'not read while off');
    await t.runAsync(() => s.setBank(Bank.cbe, true));
    expect((s.balance, s.txs.length, s.month.spent), (all.$1 - 15061, all.$2 + 1, all.$3 + 15061));
    await tap(t, find.byTooltip('Settings'));
    await tap(t, find.text('Choose your banks'));
    await shot(t, '16-banks');
    await end(t);
  });

  testWidgets('daily message: words, hidden amounts and off', (t) async {
    await start(t, kv: {'limit': '2000000'});
    await t.runAsync(() => sendDaily(s));
    expect(native.told.single.$1, 'daily');
    expect((native.told.single.$2, native.told.single.$3), ("You've spent 246.24 ETB today.", ''), reason: 'no income, week, month or budget');
    native.told.clear();
    await t.runAsync(() async {
      await sendDaily(s);
      expect(native.told, isEmpty, reason: 'once a day');
      await s.set('dailyTold', '');
      await s.set('hide', '1');
      await sendDaily(s);
      expect(native.told, hasLength(1));
      expect('${native.told}', isNot(contains(RegExp(r'\d'))));
      native.told.clear();
      await s.set('dailyTold', '');
      await s.set('daily', '0');
      await sendDaily(s);
      expect(native.told, isEmpty);
    });
    await end(t);
  });

  testWidgets('daily message: not shown is not told, and midnight belongs to the next day', (t) async {
    await start(t);
    await t.runAsync(() async {
      native.shows = false;
      await sendDaily(s);
      expect(s.dailyTold, isEmpty, reason: 'Android did not show it, so it is still to come');
      native.shows = true;
      await sendDaily(s);
      expect(s.dailyTold, '2026-12-25');
      // It starts at 23:59 in Ethiopia and reading ends after midnight.
      var at = DateTime.utc(2026, 12, 26, 20, 59);
      final late = await openStore(native, clock: () => at, ledger: s.ledger);
      native
        ..told.clear()
        ..onRead = () => at = DateTime.utc(2026, 12, 26, 21, 0, 5);
      await sendDaily(late);
      expect(native.told, isEmpty);
      expect(late.dailyTold, '2026-12-25', reason: 'the 27th must keep its own message');
      native.onRead = null;
      late.dispose();
    });
    await end(t);
  });

  testWidgets('a day is picked in the chosen calendar and language', (t) async {
    await start(t, kv: {'lang': 'am', 'calendar': 'eth'}, size: const Size(320, 568), text: 2);
    DateTime? got;
    unawaited(pickDay(t.element(find.byType(Shell)), now, last: now).then((d) => got = d));
    await t.pumpAndSettle();
    expect(find.text('ታኅሣሥ 2019'), findsOneWidget);
    await shot(t, 'x-pick-day');
    await tap(t, find.byIcon(Icons.chevron_left_rounded));
    expect(find.text('ኅዳር 2019'), findsOneWidget);
    await tap(t, find.text('30'));
    expect(got, DateTime(2026, 12, 9));
    // The year is told by the chosen calendar: 2018 there, the same 2026 here.
    expect(s.day(DateTime(2026, 9, 1)), 'ነሐሴ 26 2018');
    expect(s.day(DateTime(2026, 10, 1)), 'መስከረም 21');
    await end(t);
  });

  for (final lang in ['en', 'am']) {
    testWidgets('every page fits a small phone with large text: $lang', (t) async {
      await start(t, kv: {'lang': lang, 'limit': '1000000'}, size: const Size(320, 568), text: 2);
      await t.runAsync(() => s.addDebt('Example Person With Long Name', 1234567, null));
      for (final (name, page) in <(String, Widget)>[
        ('where', const WherePage()),
        ('week', const WherePage(weekly: true)),
        ('people', const PeoplePage()),
        ('accounts', const AccountsPage()),
        ('check', const CheckPage()),
        ('sort', const SortPage()),
      ]) {
        go(t.element(find.byType(Shell, skipOffstage: false)), page);
        await t.pumpAndSettle();
        for (var i = 0; i < 6; i++) {
          await shot(t, 'z-$lang-$name-$i');
          if (find.byType(ListView).hitTestable().evaluate().isEmpty) break;
          await t.drag(find.byType(ListView).hitTestable().first, const Offset(0, -400));
          await t.pumpAndSettle();
        }
        Navigator.of(t.element(find.byType(SubPage).last)).pop();
        await t.pumpAndSettle();
      }
      await end(t);
    });
  }

  testWidgets('asks once a month to look for a new version, and never goes online itself', (t) async {
    String days(int n) => '$appVersion:${now.subtract(Duration(days: n)).millisecondsSinceEpoch}';
    await start(t, kv: {'update': days(29)});
    expect(find.text('Time to check for a new version'), findsNothing);
    await t.runAsync(() => s.set('update', days(30)));
    await t.pumpAndSettle();
    expect(find.text('Time to check for a new version'), findsOneWidget);
    await shot(t, '17-update');
    await t.runAsync(() => sendDaily(s));
    expect('${native.told}', isNot(contains('version')), reason: 'the daily message tells spending only');
    await tap(t, find.text('Check now'));
    expect(native.links.single, 'https://natnael-dev.github.io/SantimMap/update/#v=$appVersion&file=arm64&lang=en');
    await t.pumpAndSettle();
    expect(find.text('Time to check for a new version'), findsNothing);
    await t.runAsync(() => s.set('update', days(45)));
    await t.pumpAndSettle();
    await tap(t, find.text('Not now'));
    expect((s.updateDue, native.links.length), (false, 1));
    await t.runAsync(() async {
      await s.set('update', days(45));
      await s.set('updateRemind', '0');
      expect(s.updateDue, isFalse, reason: 'switched off');
      await s.set('updateRemind', '1');
      await s.set('update', '1.0.0:${now.subtract(const Duration(days: 45)).millisecondsSinceEpoch}');
      expect(s.updateDue, isTrue);
      await s.startUpdateClock();
      expect(s.updateDue, isFalse, reason: 'someone who just updated is not asked at once');
    });
    await end(t);
  });

  test('the version in the app is the one in pubspec.yaml', () {
    expect(File('pubspec.yaml').readAsStringSync(), contains('\nversion: $appVersion+'));
  });

  testWidgets('budget alert comes once at 80% and once at 100%', (t) async {
    await start(t);
    await t.runAsync(() async {
      await budgetAlert(s);
      expect(native.told, isEmpty, reason: 'no limit set');
      await s.set('limit', '${s.month.spent * 10 ~/ 9}');
      await budgetAlert(s);
      await budgetAlert(s);
      expect(native.told.single.$2, startsWith('80%'));
      await s.add(accountId: s.cash.id, isIn: false, amount: s.month.spent);
      await budgetAlert(s);
      await budgetAlert(s);
      expect(native.told.length, 2);
      expect(native.told.last.$2, contains('used up'));
    });
    await end(t);
  });

  testWidgets('hidden amounts stay hidden on every page', (t) async {
    await start(t, kv: {'hide': '1', 'limit': '2600000', 'caps': '{"food":100000}'});
    void none(String where) {
      for (final w in t.widgetList<Text>(find.byType(Text))) {
        final x = w.data ?? '';
        expect(x, isNot(matches(RegExp(r'\d,\d{3}|\d\.\d{2}|^[+−]\d'))), reason: '$where: $x');
      }
    }

    none('home');
    for (final n in ['Activity', 'Budget']) {
      await tap(t, nav(n));
      none(n);
    }
    await tap(t, nav('Home'));
    await tap(t, find.text('This month'));
    none('where');
    await tap(t, find.byTooltip('Back'));
    await tap(t, find.byType(TxRow));
    none('payment');
    await end(t);
  });

  testWidgets('leaving locks at once, but the app\'s own file picker does not', (t) async {
    await start(t, kv: {'lock': '1'});
    native.unlocks = false;
    Future<void> leave() async {
      for (final x in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        t.binding.handleAppLifecycleStateChanged(x);
      }
      await settle(t);
    }

    s.outside = true;
    await leave();
    expect(find.text('Unlock SantimMap'), findsNothing);
    s.outside = false;
    await leave();
    expect(find.text('Unlock SantimMap'), findsOneWidget);
    await end(t);
  });

  test('no lock on the phone leaves the app open; a choice is kept', () async {
    final n = FakeNative()..deviceLock = false;
    final st = await openStore(n);
    await st.secure();
    expect(st.lock, isFalse);
    n.deviceLock = true;
    await st.set('lock', '0');
    await st.secure();
    expect(st.lock, isFalse, reason: 'the person turned it off');
    st.dispose();
  });

  testWidgets('a message stored late is still found', (t) async {
    await t.runAsync(() async {
      final n = FakeNative()..allowed = true;
      final st = await openStore(n);
      await st.set('sms', '1');
      final found = <Tx>[];
      final job = st.syncAfterSms(found: (x) async => found.addAll(x), waits: [0, 300, 300]);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(found, isEmpty);
      n.inbox = [RawSms('CBE', cbeTransfer, ms(25, 14, 10))];
      await job;
      expect(found.map((x) => x.total), [15061], reason: 'found once, reported once');
      st.dispose();
    });
  });

  testWidgets('a message dated in the future does not hide later payments', (t) async {
    await t.runAsync(() async {
      final n = FakeNative()
        ..allowed = true
        ..inbox = [RawSms('CBE', cbeTransfer, DateTime(2027, 6, 1).millisecondsSinceEpoch)];
      final st = await openStore(n);
      await st.set('sms', '1');
      await st.sync();
      final before = st.txs.length;
      n.inbox = [...n.inbox, RawSms('CBE', cbeTransfer.replaceFirst('v2-exampleONLY000000001', 'v2-exampleONLY000000099'), ms(25, 14, 10))];
      await st.sync();
      expect(st.txs.length, before + 1);
      st.dispose();
    });
  });

  testWidgets('lock hides the app until the phone check passes', (t) async {
    await start(t, kv: {'lock': '1'});
    // The fake lock opened by itself; now make it refuse.
    native.unlocks = false;
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(RepaintBoundary(key: boundary, child: SantimMapApp(s)));
    await settle(t);
    expect(find.text('All accounts'), findsNothing);
    await shot(t, '15-locked');
    native.unlocks = true;
    await tap(t, find.text('Unlock SantimMap'));
    expect(find.text('All accounts'), findsOneWidget);
    await end(t);
  });

  for (final (name, kv, size, text) in [
    ('am', {'lang': 'am', 'calendar': 'eth', 'limit': '2600000'}, const Size(390, 844), 1.0),
    ('dark', {'theme': 'dark', 'limit': '2600000'}, const Size(390, 844), 1.0),
    ('small-large-text', {'limit': '1000000', 'lang': 'am'}, const Size(320, 568), 2.0),
    ('hidden', {'hide': '1', 'limit': '2600000'}, const Size(390, 844), 1.0),
  ]) {
    testWidgets('every tab lays out: $name', (t) async {
      await start(t, kv: kv, size: size, text: text);
      await shot(t, 'x-$name-home');
      final icons = [Icons.receipt_long_rounded, Icons.donut_large_rounded, Icons.add_circle_rounded];
      for (final (i, n) in ['activity', 'budget', 'add'].indexed) {
        await tap(t, find.byIcon(icons[i]).hitTestable());
        await shot(t, 'x-$name-$n');
      }
      await tap(t, find.byIcon(Icons.home_rounded).hitTestable().last);
      await tap(t, find.byIcon(Icons.settings_rounded));
      await shot(t, 'x-$name-settings');
      await end(t);
    });
  }

  testWidgets('the welcome page fits a small phone with large text', (t) async {
    await start(t, ready: false, size: const Size(320, 568), text: 2, kv: {'lang': 'am'});
    await shot(t, 'x-small-welcome');
    await end(t);
  });

  test('backup: right password, wrong password, damaged file', () async {
    final data = {'app': 'santimmap', 'n': 'ብር 1'};
    final f = await encryptBackup(data, 'correct horse');
    expect(String.fromCharCodes(f), isNot(contains('santimmap')));
    expect(await decryptBackup(f, 'correct horse'), data);
    await expectLater(decryptBackup(f, 'wrong horse'), throwsA(isA<WrongPassword>()));
    await expectLater(decryptBackup(Uint8List.fromList([...f]..[60] ^= 1), 'correct horse'), throwsA(isA<WrongPassword>()));
    await expectLater(decryptBackup(Uint8List(100), 'x'), throwsFormatException);
  });

  test('CSV cannot run formulas', () async {
    final st = await openStore(FakeNative());
    await st.add(accountId: st.cash.id, isIn: false, amount: 105, party: '=HYPERLINK("x")');
    expect(st.csv(), contains('1.05,0.00,1.05,"Cash","\'=HYPERLINK(""x"")"'));
    st.dispose();
  });
}

extension on Store {
  Future<void> setLimitForTest(WidgetTester t, int v) async {
    await t.runAsync(() => set('limit', '$v'));
  }
}

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:santimmap/core/backup.dart';
import 'package:santimmap/core/ledger.dart';
import 'package:santimmap/core/native.dart';
import 'package:santimmap/core/store.dart';
import 'package:santimmap/main.dart';
import 'package:santimmap/ui/kit.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fixtures.dart';

final now = DateTime(2026, 12, 25, 14, 20);

class FakeNative extends Native {
  List<RawSms> inbox = [];
  bool allowed = false, grant = true, unlocks = true, deviceLock = true;
  Uint8List? file;
  String? fileName;
  @override
  Future<bool> canReadSms() async => allowed;
  @override
  Future<bool> askSms() async => allowed = grant;
  @override
  Future<bool> askNotify() async => true;
  @override
  Future<void> openSettings() async {}
  @override
  Future<List<RawSms>> readInbox(List<String> senders, int since) async => [
    for (final m in inbox)
      if (m.at >= since) m,
  ];
  @override
  Future<List<String>> senderNames() async => ['CBE', 'CBE Alerts', 'Shop'];
  @override
  Future<bool> saveFile(String name, Uint8List bytes) async {
    file = bytes;
    fileName = name;
    return true;
  }

  @override
  Future<Uint8List?> openFile() async => file;
  @override
  Future<bool> hasDeviceLock() async => deviceLock;
  @override
  Future<bool> unlock(String title) async => unlocks;
  @override
  Future<void> setPrivate(bool on) async {}
  @override
  Future<void> openLink(String url) async {}
  @override
  Future<void> setWidget(String a, String b) async {}
}

int ms(int d, int h, [int m = 0]) => DateTime(2026, 12, d, h, m).millisecondsSinceEpoch;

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

Future<Store> openStore(FakeNative n) async {
  sqfliteFfiInit();
  final l = await Ledger.open('${Directory.systemTemp.createTempSync('santimmap').path}/t.db', factory: databaseFactoryFfiNoIsolate);
  final s = Store(l, n, clock: () => now);
  await s.load();
  return s;
}

final shots = Platform.environment['SHOTS'];

void main() {
  late FakeNative native;
  late Store s;
  final boundary = GlobalKey();

  setUpAll(() async {
    for (final (f, weights) in [
      ('Instrument', [400, 500, 600, 700]),
      ('Martian', [500, 700, 800]),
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
    expect(find.text('Budget'), findsOneWidget);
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
    await tap(t, find.textContaining('↓'));
    expect(find.byType(Paper), findsOneWidget);
    await tap(t, find.text('All'));
    await t.enterText(find.byType(TextField), 'landlord');
    await settle(t);
    expect(find.byType(Paper), findsOneWidget);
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
    await tap(t, find.byIcon(Icons.edit_outlined));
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
    await tap(t, find.textContaining('to check'));
    await shot(t, '10-check');
    await tap(t, find.textContaining('Money went out'));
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
    await tap(t, find.byIcon(Icons.chevron_right));
    await shot(t, '12-where');
    await tap(t, find.byTooltip('Back'));
    await t.drag(find.byType(ListView).first, const Offset(0, 900));
    await t.pumpAndSettle();
    await tap(t, find.text('All my money'));
    await shot(t, '13-accounts');
    await tap(t, find.byTooltip('Back'));
    await t.drag(find.byType(ListView).first, const Offset(0, 900));
    await settle(t);
    await tap(t, find.byTooltip('Settings'));
    await shot(t, '14-settings');
    await end(t);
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
    expect(find.text('All my money'), findsNothing);
    await shot(t, '15-locked');
    native.unlocks = true;
    await tap(t, find.text('Unlock SantimMap'));
    expect(find.text('All my money'), findsOneWidget);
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
      final icons = [Icons.list_alt, Icons.grid_view, Icons.add];
      for (final (i, n) in ['activity', 'budget', 'add'].indexed) {
        await tap(t, find.byIcon(icons[i]));
        await shot(t, 'x-$name-$n');
      }
      await tap(t, find.byIcon(Icons.receipt_long_outlined));
      await tap(t, find.byIcon(Icons.settings_outlined));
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

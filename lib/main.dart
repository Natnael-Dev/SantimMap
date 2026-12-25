import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' show join;
import 'package:sqflite/sqflite.dart';

import 'core/ledger.dart';
import 'core/money.dart';
import 'core/native.dart';
import 'core/store.dart';
import 'ui/activity.dart';
import 'ui/add.dart';
import 'ui/budget.dart';
import 'ui/home.dart';
import 'ui/kit.dart';
import 'ui/notices.dart';
import 'ui/onboarding.dart';

Future<Store> _open() async {
  final s = Store(await Ledger.open(join(await getDatabasesPath(), 'santimmap.db')), const Native());
  await s.load();
  return s;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['SantimMap'], await rootBundle.loadString('LICENSE.md'));
    yield LicenseEntryWithLineBreaks(['Fonts'], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  final store = await _open();
  if (store.onboarded) await store.secure();
  store.native.listen(sms: store.syncAfterSms, daily: () => sendDaily(store));
  runApp(SantimMapApp(store));
}

/// Runs without a screen when a message comes while the app is closed.
@pragma('vm:entry-point')
Future<void> backgroundSync() async {
  WidgetsFlutterBinding.ensureInitialized();
  const native = Native();
  try {
    final s = await _open();
    await s.syncAfterSms(
      found: (fresh) async {
        await budgetAlert(s);
        // Reading older messages must not announce last month's payments.
        final recent = DateTime.now().subtract(const Duration(days: 1)).millisecondsSinceEpoch;
        final late = [
          for (final t in fresh)
            if (t.seq > recent) t,
        ];
        if (!s.notifications || late.isEmpty) return;
        final t = late.first;
        await native.notify(
          '${s.t(t.isIn ? 'gotNew' : 'spentNew')}${s.hideMoney || !s.notifyAmounts ? '' : ': ${t.isIn ? '+' : '−'}${fmt(t.total)} ${s.t('birr')}'}',
          late.length > 1 ? '+${late.length - 1}' : s.title(t),
        );
      },
    );
  } finally {
    await native.backgroundDone();
  }
}

/// Runs without a screen once a day for the spending message.
@pragma('vm:entry-point')
Future<void> dailySummary() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await sendDaily(await _open());
  } finally {
    await const Native().backgroundDone();
  }
}

class SantimMapApp extends StatelessWidget {
  const SantimMapApp(this.store, {super.key});
  final Store store;
  @override
  Widget build(BuildContext c) => ListenableBuilder(
    listenable: store,
    builder: (_, _) => MaterialApp(
      title: 'SantimMap',
      debugShowCheckedModeBanner: false,
      theme: theme(Look(accents[store.accent] ?? accents['sun']!, dark: false, clear: store.glass)),
      darkTheme: theme(Look(accents[store.accent] ?? accents['sun']!, dark: true, clear: store.glass)),
      themeMode: switch (store.theme) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      },
      builder: (c, child) {
        final phone = MediaQuery.textScalerOf(c), dark = Theme.of(c).brightness == Brightness.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
            systemNavigationBarContrastEnforced: false,
          ),
          child: MediaQuery(
            data: MediaQuery.of(c).copyWith(textScaler: store.textSize == 1 ? phone : TextScaler.linear(phone.scale(16) / 16 * store.textSize)),
            child: StoreScope(
              store: store,
              child: LockGate(child: child!),
            ),
          ),
        );
      },
      home: store.onboarded ? const Shell() : const Onboarding(),
    ),
  );
}

/// Covers the app until the phone's own PIN or fingerprint check passes. It
/// closes again when the app has been away for longer than the chosen time.
class LockGate extends StatefulWidget {
  const LockGate({super.key, required this.child});
  final Widget child;
  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate> with WidgetsBindingObserver {
  late bool shut = StoreScope.read(context).lock;
  bool asking = false;
  DateTime? away;

  Store get s => StoreScope.read(context);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(begin());
    });
  }

  Future<void> begin() async {
    if (shut) await ask();
    await s.planDaily();
    await s.sync();
    // People who had the app before the daily message get asked once.
    if (!shut && s.onboarded && !s.askedNotify) {
      await s.set('askedNotify', '1');
      await s.native.askNotify();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && !s.outside) away ??= s.now();
    if (state == AppLifecycleState.resumed) {
      final gone = away == null ? -1 : s.now().difference(away!).inSeconds;
      away = null;
      if (s.lock && !asking && gone >= s.lockAfter) setState(() => shut = true);
      if (shut && !asking) ask();
      unawaited(s.sync());
    }
  }

  Future<void> ask() async {
    asking = true;
    var ok = false;
    try {
      ok = await s.native.unlock(s.t('unlock'));
    } finally {
      asking = false;
      away = null; // Time spent on the phone's unlock screen is not time away.
    }
    if (ok && mounted) setState(() => shut = false);
  }

  bool? private;
  @override
  Widget build(BuildContext c) {
    final st = StoreScope.of(c);
    if (private != st.lock) {
      private = st.lock;
      unawaited(st.native.setPrivate(st.lock));
    }
    return Stack(
      children: [
        Offstage(
          offstage: shut,
          child: TickerMode(
            enabled: !shut,
            child: ExcludeFocus(excluding: shut, child: widget.child),
          ),
        ),
        if (shut)
          Material(
            child: Ground(
              child: SafeArea(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(width: 96, height: 96, decoration: glassBox(Look.of(c), 48), child: const Icon(Icons.fingerprint_rounded, size: 52)),
                        const SizedBox(height: 28),
                        Big(st.t('unlock'), () => asking ? null : ask()),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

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

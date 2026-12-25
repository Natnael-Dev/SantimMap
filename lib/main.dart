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
  store.native.onSms(() async {
    await store.sync();
  });
  runApp(SantimMapApp(store));
}

/// Runs without a screen when a message comes while the app is closed.
@pragma('vm:entry-point')
Future<void> backgroundSync() async {
  WidgetsFlutterBinding.ensureInitialized();
  const native = Native();
  try {
    final s = await _open();
    final before = {for (final t in s.txs) t.id};
    await s.sync();
    final fresh = [
      for (final t in s.txs)
        if (t.sms && !before.contains(t.id)) t,
    ];
    if (s.notifications && fresh.isNotEmpty) {
      final t = fresh.first;
      await native.notify(
        '${s.t(t.isIn ? 'gotNew' : 'spentNew')}${s.hideMoney || s.lock ? '' : ': ${t.isIn ? '+' : '−'}${fmt(t.total)} ${s.t('birr')}'}',
        s.lock
            ? ''
            : fresh.length > 1
            ? '+${fresh.length - 1}'
            : s.title(t),
      );
    }
  } finally {
    await native.backgroundDone();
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
      theme: theme(Look.light, Brightness.light),
      darkTheme: theme(Look.dark, Brightness.dark),
      themeMode: switch (store.theme) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      },
      builder: (c, child) => StoreScope(
        store: store,
        child: LockGate(child: child!),
      ),
      home: store.onboarded ? const Shell() : const Onboarding(),
    ),
  );
}

/// Covers the app until the phone's own PIN or fingerprint check passes. It
/// closes again whenever the app has been away for more than half a minute.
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
      if (shut) ask();
      unawaited(s.sync());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) away ??= s.now();
    if (state == AppLifecycleState.resumed) {
      final gone = away == null ? 0 : s.now().difference(away!).inSeconds;
      away = null;
      if (s.lock && !asking && gone > 30) setState(() => shut = true);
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
    final st = StoreScope.of(c), g = Look.of(c).onGround;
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
            color: Look.of(c).ground,
            child: SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.lock_outline, size: 48, color: g),
                      const SizedBox(height: 24),
                      Big(st.t('unlock'), () => asking ? null : ask(), onGround: true),
                    ],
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
    final s = StoreScope.of(c), look = Look.of(c);
    const tabs = [('Home', Icons.receipt_long_outlined), ('Activity', Icons.list_alt), ('Budget', Icons.grid_view), ('Add', Icons.add)];
    return PopScope(
      canPop: at == 0,
      onPopInvokedWithResult: (done, _) => done ? null : to(0),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: (Theme.of(c).brightness == Brightness.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: ink,
          systemNavigationBarIconBrightness: Brightness.light,
        ),
        child: Scaffold(
          body: SafeArea(
            bottom: false,
            child: Stack(
              children: [
                switch (at) {
                  0 => HomePage(onBudget: () => to(2)),
                  1 => ActivityPage(cat: cat, onClearCat: () => to(1)),
                  2 => BudgetPage(onCat: (id) => to(1, c: id)),
                  _ => AddPage(onDone: () => to(0)),
                },
                if (s.undo != null && at != 3)
                  Positioned(
                    left: 14,
                    right: 14,
                    bottom: 12,
                    child: Material(
                      color: ink,
                      elevation: 6,
                      child: Padding(
                        padding: const EdgeInsets.only(left: 16, right: 4),
                        child: Row(
                          children: [
                            Expanded(
                              child: Semantics(
                                liveRegion: true,
                                child: Text(s.t('saved'), style: const TextStyle(color: Colors.white, fontSize: 16)),
                              ),
                            ),
                            TextButton(
                              onPressed: s.undo,
                              child: Text(
                                s.t('undo'),
                                style: const TextStyle(color: Color(0xFFFFCF24), fontSize: 16, fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          bottomNavigationBar: Material(
            color: ink,
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  for (final (i, (name, icon)) in tabs.indexed)
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: at == i,
                        child: Material(
                          color: at == i ? look.ground : ink,
                          child: InkWell(
                            onTap: () => to(i),
                            child: MediaQuery.withClampedTextScaling(
                              maxScaleFactor: 1.25,
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(minHeight: 62),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(icon, size: 22, color: at == i ? look.onGround : Colors.white),
                                    const SizedBox(height: 2),
                                    Text(
                                      s.t(name),
                                      maxLines: 1,
                                      style: TextStyle(color: at == i ? look.onGround : Colors.white, fontSize: 13, fontWeight: at == i ? FontWeight.w700 : FontWeight.w500),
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
        ),
      ),
    );
  }
}

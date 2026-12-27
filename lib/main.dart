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
import 'ui/kit.dart';
import 'ui/notices.dart';
import 'ui/lock.dart';
import 'ui/shell.dart';
import 'ui/pages/cannot_open.dart';
import 'ui/pages/onboarding.dart';

/// Only the visible app may repair a damaged ledger.
Future<Store> _open({bool repair = false}) async {
  const native = Native();
  final s = Store(await Ledger.open(join(await getDatabasesPath(), 'santimmap.db'), repair: repair, alone: await native.alone()), native);
  await s.load();
  return s;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['SantimMap'], await rootBundle.loadString('LICENSE.md'));
    yield LicenseEntryWithLineBreaks(['Fonts'], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  await _start();
}

Future<void> _start() async {
  final Store store;
  try {
    store = await _open(repair: true);
  } catch (e) {
    // Nothing was changed. Say so instead of showing an empty screen.
    return runApp(CannotOpen(newer: e is NewerData, onRetry: _start));
  }
  try {
    await store.startUpdateClock();
    if (store.onboarded) await store.secure();
  } catch (_) {
    // Neither is needed to see the payments.
  }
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
          '${s.t(t.isIn ? 'gotNew' : 'spentNew')}${s.hidesAccount(t.accountId) || !s.notifyAmounts ? '' : ': ${t.isIn ? '+' : '−'}${fmt(t.total)} ${s.t('birr')}'}',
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
    final s = await _open();
    await sendDaily(s);
    await s.settled();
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

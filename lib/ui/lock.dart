import 'dart:async';

import 'package:flutter/material.dart';

import '../core/store.dart';
import 'kit.dart';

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

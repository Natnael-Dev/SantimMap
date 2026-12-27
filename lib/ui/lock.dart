import 'dart:async';
import 'dart:math';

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
  // Setting the phone's clock back must not shorten the time away.
  final watch = Stopwatch();
  bool own = false; // True when the app itself opened what is on screen now.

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
    if (state == AppLifecycleState.paused && away == null) {
      away = s.now();
      watch
        ..reset()
        ..start();
      own = s.outside;
    }
    if (state == AppLifecycleState.resumed) {
      final gone = away == null ? 0 : max(s.now().difference(away!).inSeconds, watch.elapsed.inSeconds);
      final back = away != null && s.now().isBefore(away!);
      // The file picker gets five minutes. A clock that was set back counts as long gone.
      final late = away != null && (back || gone >= (own ? max(300, s.lockAfter) : s.lockAfter));
      away = null;
      if (s.lock && !asking && late) setState(() => shut = true);
      if (shut && !asking) ask();
      unawaited(s.sync());
    }
  }

  Future<void> ask() async {
    asking = true;
    var ok = false;
    try {
      ok = await s.native.unlock(s.t('unlock'));
    } catch (_) {
      // It stays locked. The button asks again.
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

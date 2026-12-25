import 'package:flutter/material.dart';

import '../../core/store.dart';
import '../kit.dart';
import 'banks.dart';

class Onboarding extends StatefulWidget {
  const Onboarding({super.key});
  @override
  State<Onboarding> createState() => _OnboardingState();
}

class _OnboardingState extends State<Onboarding> {
  bool picking = false, busy = false;

  Future<void> finish(Store s, {required bool sms}) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await s.native.askNotify();
      await s.set('askedNotify', '1');
      await s.secure();
      if (sms) {
        await s.set('sms', '1');
        await s.sync();
      }
      await s.set('onboarded', '1');
      await s.planDaily();
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c), l = Look.of(c);
    Widget point(IconData i, String t) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Icon(i, size: 22),
          const SizedBox(width: 14),
          Expanded(child: Text(t, style: const TextStyle(height: 1.35))),
        ],
      ),
    );
    return Scaffold(
      body: Ground(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (c, b) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: b.maxHeight),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 16, 20),
                      child: Row(
                        children: [
                          const Expanded(child: Heading('SantimMap', size: 22)),
                          Pill(s.am ? 'English' : 'አማርኛ', onTap: () => s.set('lang', s.am ? 'en' : 'am')),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
                          child: Text(
                            s.t(picking ? 'pickBanks' : 'welcome'),
                            textScaler: MediaQuery.textScalerOf(c).clamp(maxScaleFactor: 1.3),
                            style: TextStyle(fontSize: 34, height: s.am ? 1.35 : 1.12, fontWeight: FontWeight.w700, letterSpacing: s.am ? 0 : -.8),
                          ),
                        ),
                        if (picking)
                          const BankPicker()
                        else
                          Paper(children: [point(Icons.sms_rounded, s.t('reads')), point(Icons.wifi_off_rounded, s.t('private')), point(Icons.fingerprint_rounded, s.t('locks'))]),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                      child: picking
                          ? Big(s.t(busy ? 'reading' : 'continue'), busy ? null : () => finish(s, sms: true))
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Big(s.t('allow'), () async {
                                  // Move on only when it worked, or the person can pick the other way.
                                  if (await askSmsAccess(c) && mounted) setState(() => picking = true);
                                }),
                                const SizedBox(height: 10),
                                TextButton(
                                  style: TextButton.styleFrom(minimumSize: const Size(0, 50)),
                                  onPressed: busy ? null : () => finish(s, sms: false),
                                  child: Text(
                                    s.t('byHand'),
                                    style: TextStyle(color: l.ink, fontSize: 16, fontWeight: FontWeight.w600),
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

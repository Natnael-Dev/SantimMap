import 'package:flutter/material.dart';

import 'kit.dart';
import 'settings.dart';

class Onboarding extends StatelessWidget {
  const Onboarding({super.key});
  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c), g = Look.of(c).onGround;
    Widget ex(String n, int v, bool isIn) => Line(n, '', child: Money(v, isIn: isIn));
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (c, b) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: b.maxHeight),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () => s.set('lang', s.am ? 'en' : 'am'),
                          child: Text(
                            s.am ? 'English' : 'አማርኛ',
                            style: TextStyle(color: g, fontSize: 16, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                      Container(
                        height: 10,
                        margin: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(color: g, borderRadius: BorderRadius.circular(5)),
                      ),
                      Paper(
                        title: s.t('example'),
                        children: [
                          ex(s.t('salary'), 2450000, true),
                          ex(s.t('market'), 184000, false),
                          ex(s.t('ride'), 32000, false),
                          Line(s.t('left'), s.hideMoney ? '••••' : '22,340', strong: true),
                        ],
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          s.t('welcome'),
                          textScaler: MediaQuery.textScalerOf(c).clamp(maxScaleFactor: 1.3),
                          style: TextStyle(color: g, fontSize: 32, height: s.am ? 1.35 : 1.12, fontWeight: FontWeight.w700, letterSpacing: s.am ? 0 : -.8),
                        ),
                        const SizedBox(height: 12),
                        Text('${s.t('private')} ${s.t('reads')}', style: TextStyle(color: g, fontSize: 16, height: 1.45)),
                        const SizedBox(height: 20),
                        Big(s.t('allow'), () async {
                          await turnOnSms(c);
                          // Move on only when it worked, or the person can pick the other way.
                          if (s.useSms) await s.set('onboarded', '1');
                        }, onGround: true),
                        const SizedBox(height: 10),
                        Big(s.t('byHand'), () => s.set('onboarded', '1'), quiet: true, onGround: true),
                      ],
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

import 'package:flutter/material.dart';

import '../kit.dart';

/// The "Always for" choices, so a wrong one can be taken back.
class RulesPage extends StatelessWidget {
  const RulesPage({super.key});
  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c);
    return SubPage(
      title: s.t('rules'),
      children: [
        FutureBuilder(
          future: s.rules(),
          builder: (c, f) => Paper(
            children: [
              if (f.data?.isEmpty ?? true) Text(s.t('rulesNone')),
              for (final e in (f.data ?? const <String, String>{}).entries)
                Item(
                  null,
                  e.key,
                  lead: CatDot(e.value, size: 38),
                  help: s.cat(e.value),
                  value: s.t('del'),
                  onTap: () async => await confirmBox(c, s.t('del'), '${e.key}: ${s.cat(e.value)}', s.t('del')) ? s.removeRule(e.key) : null,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

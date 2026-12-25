import 'package:flutter/material.dart';

import '../../core/store.dart';
import '../kit.dart';

class CatsPage extends StatelessWidget {
  const CatsPage({super.key});
  @override
  Widget build(BuildContext c) {
    final s = StoreScope.of(c);
    Widget row(String id, [Widget? end]) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          CatDot(id, size: 38),
          const SizedBox(width: 14),
          Expanded(
            child: Text(s.cat(id), style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
          ?end,
        ],
      ),
    );
    return SubPage(
      title: s.t('Categories'),
      bottom: Big(s.t('addCat'), () async {
        final n = await askText(c, s.t('addCat'));
        if (n != null && n.trim().isNotEmpty) await s.addCat(n, customColors[s.customCats.length % customColors.length]);
      }),
      children: [
        Paper(
          children: [
            for (final k in s.customCats)
              row(
                k.id,
                IconButton(
                  tooltip: s.t('del'),
                  onPressed: () async => await confirmBox(c, s.t('del'), k.name, s.t('del')) ? s.removeCat(k.id) : null,
                  icon: const Icon(Icons.delete_rounded),
                ),
              ),
            for (final id in spendCats) row(id),
          ],
        ),
      ],
    );
  }
}

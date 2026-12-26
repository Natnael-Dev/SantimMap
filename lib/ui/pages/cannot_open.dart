import 'dart:ui';

import 'package:flutter/material.dart';

import '../kit.dart';
import '../l10n.dart';

/// Shown when the ledger cannot be opened. The settings are in the ledger too, so
/// the words follow the phone's language.
class CannotOpen extends StatelessWidget {
  const CannotOpen({super.key, required this.newer, required this.onRetry});
  final bool newer;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) {
    final am = PlatformDispatcher.instance.locale.languageCode == 'am';
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme(Look(accents['sun']!, dark: false)),
      darkTheme: theme(Look(accents['sun']!, dark: true)),
      home: Scaffold(
        body: Ground(
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(tr('cannotOpen', am), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 10),
                    Text(tr(newer ? 'cannotOpenNewer' : 'cannotOpenHelp', am), style: const TextStyle(fontSize: 16, height: 1.45)),
                    if (!newer) ...[const SizedBox(height: 24), Big(tr('tryAgain', am), onRetry)],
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

import 'package:flutter/services.dart';

import 'ledger.dart';

typedef Sender = ({String name, int count, int last});

/// Everything the app asks Android for. Tests replace it with a fake.
class Native {
  const Native();
  static const _c = MethodChannel('santimmap/native');

  Future<bool> canReadSms() async => await _c.invokeMethod<bool>('canReadSms') ?? false;
  Future<bool> askSms() async => await _c.invokeMethod<bool>('askSms') ?? false;
  Future<bool> askNotify() async => await _c.invokeMethod<bool>('askNotify') ?? false;
  Future<void> openSettings() => _c.invokeMethod('openSettings');

  /// Messages received at or after [since], only from [senders] (normalised names).
  Future<List<RawSms>> readInbox(List<String> senders, int since) async {
    final rows = await _c.invokeListMethod<Map<Object?, Object?>>('readInbox', {'senders': senders, 'since': since}) ?? const [];
    return [for (final r in rows) RawSms(r['sender'] as String, r['body'] as String, r['at'] as int)];
  }

  /// Business senders in the inbox, newest first. No message text is read.
  Future<List<Sender>> senders() async {
    final rows = await _c.invokeListMethod<Map<Object?, Object?>>('senders') ?? const [];
    return [for (final r in rows) (name: r['name'] as String, count: r['count'] as int, last: r['last'] as int)];
  }

  Future<bool> saveFile(String name, Uint8List bytes) async => await _c.invokeMethod<bool>('saveFile', {'name': name, 'bytes': bytes}) ?? false;
  Future<Uint8List?> openFile() => _c.invokeMethod<Uint8List>('openFile');
  Future<bool> hasDeviceLock() async => await _c.invokeMethod<bool>('hasDeviceLock') ?? false;
  Future<bool> unlock(String title) async => await _c.invokeMethod<bool>('unlock', {'title': title}) ?? false;
  Future<void> setPrivate(bool on) => _c.invokeMethod('setPrivate', {'on': on});
  Future<void> openLink(String url) => _c.invokeMethod('openLink', {'url': url});

  /// False when Android did not show it.
  Future<bool> notify(String title, String text, {String kind = 'payments'}) async => await _c.invokeMethod<bool>('notify', {'title': title, 'text': text, 'kind': kind}) ?? false;

  /// True when no other part of the app is running.
  Future<bool> alone() async => await _c.invokeMethod<bool>('alone') ?? false;

  /// 'exact', 'late' when Android may delay it, or 'blocked' when notifications are off.
  Future<String> dailyState() async => await _c.invokeMethod<String>('dailyState') ?? 'late';
  Future<void> clearNotices() async {
    try {
      await _c.invokeMethod('clearNotices');
    } on PlatformException {
      // The messages stay until they are swiped away.
    } on MissingPluginException {
      // The same.
    }
  }

  Future<void> openExactTime() => _c.invokeMethod('openExactTime');

  /// Wakes the app every day at [minutes] after midnight, Ethiopian time.
  Future<void> setDaily(bool on, int minutes) => _c.invokeMethod('setDaily', {'on': on, 'minutes': minutes});

  /// Today's in and out in santim. Empty means hidden.
  Future<void> setWidget(String income, String spent) => _c.invokeMethod('setWidget', {'in': income, 'out': spent});
  Future<void> backgroundDone() => _c.invokeMethod('backgroundDone');

  void listen({required Future<void> Function() sms, required Future<void> Function() daily}) => _c.setMethodCallHandler(
    (c) => switch (c.method) {
      'sms' => sms(),
      'daily' => daily(),
      _ => Future.value(),
    },
  );
}

import 'package:flutter/services.dart';

import 'ledger.dart';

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

  /// Names of business senders in the inbox. No message text is read.
  Future<List<String>> senderNames() async => await _c.invokeListMethod<String>('senderNames') ?? const [];

  Future<bool> saveFile(String name, Uint8List bytes) async => await _c.invokeMethod<bool>('saveFile', {'name': name, 'bytes': bytes}) ?? false;
  Future<Uint8List?> openFile() => _c.invokeMethod<Uint8List>('openFile');
  Future<bool> hasDeviceLock() async => await _c.invokeMethod<bool>('hasDeviceLock') ?? false;
  Future<bool> unlock(String title) async => await _c.invokeMethod<bool>('unlock', {'title': title}) ?? false;
  Future<void> setPrivate(bool on) => _c.invokeMethod('setPrivate', {'on': on});
  Future<void> openLink(String url) => _c.invokeMethod('openLink', {'url': url});
  Future<void> notify(String title, String text) => _c.invokeMethod('notify', {'title': title, 'text': text});
  Future<void> setWidget(String line1, String line2) => _c.invokeMethod('setWidget', {'a': line1, 'b': line2});
  Future<void> backgroundDone() => _c.invokeMethod('backgroundDone');

  void onSms(Future<void> Function() f) => _c.setMethodCallHandler((c) async {
        if (c.method == 'sms') await f();
      });
}

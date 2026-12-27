import 'dart:io';
import 'dart:typed_data';

import 'package:santimmap/core/ledger.dart';
import 'package:santimmap/core/native.dart';
import 'package:santimmap/core/sms_parser.dart';
import 'package:santimmap/core/store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

final now = DateTime(2026, 12, 25, 14, 20);

/// Stands in for Android.
class FakeNative extends Native {
  List<RawSms> inbox = [];
  bool allowed = false, grant = true, unlocks = true, deviceLock = true;
  Uint8List? file;
  String? fileName;
  int reads = 0;
  @override
  Future<bool> canReadSms() async => allowed;
  @override
  Future<bool> askSms() async => allowed = grant;
  @override
  Future<bool> askNotify() async => true;
  @override
  Future<void> openSettings() async {}
  @override
  Future<List<RawSms>> readInbox(List<String> senders, int since) async {
    reads++;
    onRead?.call();
    return [
      for (final m in inbox)
        if (m.at >= since && senders.contains(normalSender(m.sender))) m,
    ];
  }

  @override
  Future<List<Sender>> senders() async => [
    (name: 'CBE', count: 12, last: ms(25, 12)),
    (name: '127', count: 4, last: ms(24, 12)),
    (name: 'CBE Alerts', count: 1, last: ms(20, 12)),
    (name: 'Shop', count: 3, last: ms(20, 12)),
  ];
  final told = <(String, String, String)>[];
  @override
  Future<bool> notify(String title, String text, {String kind = 'payments'}) async {
    if (shows) told.add((kind, title, text));
    return shows;
  }

  /// Whether Android shows messages. [onRead] runs while the inbox is read.
  bool shows = true;
  void Function()? onRead;
  (bool, int)? plan;
  @override
  Future<void> setDaily(bool on, int minutes) async => plan = (on, minutes);
  String daily = 'exact';
  int exactAsked = 0, cleared = 0;
  @override
  Future<void> clearNotices() async => cleared++;
  @override
  Future<String> dailyState() async => daily;
  @override
  Future<void> openExactTime() async => exactAsked++;
  @override
  Future<bool> saveFile(String name, Uint8List bytes) async {
    file = bytes;
    fileName = name;
    return true;
  }

  @override
  Future<Uint8List?> openFile() async => file;
  @override
  Future<bool> hasDeviceLock() async => deviceLock;
  @override
  Future<bool> unlock(String title) async => unlocks;
  @override
  Future<void> setPrivate(bool on) async {}
  final links = <String>[];
  @override
  Future<void> openLink(String url) async => links.add(url);
  @override
  Future<void> setWidget(String income, String spent) async => widget = (income, spent);
  (String, String)? widget;
}

int ms(int d, int h, [int m = 0]) => DateTime(2026, 12, d, h, m).millisecondsSinceEpoch;

/// A time written in a message, which is always Ethiopian time.
DateTime eat(int y, int m, int d, int h, [int min = 0]) => DateTime.utc(y, m, d, h - 3, min).toLocal();

String tempDb() {
  sqfliteFfiInit();
  return '${Directory.systemTemp.createTempSync('santimmap').path}/t.db';
}

Future<Ledger> openLedger([String? path]) => Ledger.open(path ?? tempDb(), factory: databaseFactoryFfiNoIsolate);

Future<Store> openStore(FakeNative n, {DateTime Function()? clock, Ledger? ledger}) async {
  final s = Store(ledger ?? await openLedger(), n, clock: clock ?? () => now);
  await s.load();
  return s;
}

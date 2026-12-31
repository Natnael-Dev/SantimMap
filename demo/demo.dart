// ignore_for_file: implementation_imports
/// The real app, for the landing page. Only the phone around it is pretend: an
/// inbox of made-up messages, a clock that starts on 25 December 2026, and
/// records that live in memory and are gone when the page closes. See build.sh.
library;

import 'dart:js_interop';
import 'dart:typed_data';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:sqflite_common/sqlite_api.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';
import 'package:sqflite_common_ffi_web/src/database_factory_web.dart';
import 'package:sqflite_common_ffi_web/src/import.dart';
import 'package:sqflite_common_ffi_web/src/sqflite_ffi_impl_web.dart';
import 'package:sqflite_common_ffi_web/src/web/load_sqlite_web.dart';
import 'package:sqlite3/wasm.dart' show InMemoryFileSystem;

import 'core/ledger.dart';
import 'core/money.dart';
import 'core/native.dart';
import 'core/sms_parser.dart';
import 'core/store.dart';
import 'main.dart' show SantimMapApp;
import 'ui/notices.dart';

@JS('santimSay')
external void _say(String kind, String title, String text);
@JS('santimDatabase')
external String get _wasm;
@JS('santimApp')
external set _handle(JSObject o);

@JS()
@staticInterop
@anonymous
extension type _Handle._(JSObject _) implements JSObject {
  external factory _Handle({JSFunction message, JSFunction set, JSFunction evening});
}

int _at(int day, int h, [int m = 0]) => DateTime(2026, 12, day, h, m).millisecondsSinceEpoch;

/// Two decimals always, as banks write them.
String _etb(int v) => fmt(v).contains('.') ? fmt(v) : '${fmt(v)}.00';
String _two(int n) => '$n'.padLeft(2, '0');

/// The wording is the banks' own. Every name, number and amount is invented.
class Phone extends Native {
  Phone() {
    _cbeIn(2450000, 'Example Employer', _at(1, 9, 12));
    _cbeOut(750000, 'Example Landlord', _at(2, 18, 40));
    _cbeOut(185000, 'Example Shoes', _at(15, 16, 40));
    _cbeOut(143000, 'Example Supermarket', _at(18, 18, 5));
    _awash(9500, 'EXAMPLE PERSON ONE', _at(25, 10, 5));
    _telebirr(1000, 'Daily Birr 10', _at(25, 11, 20));
    _cbeOut(15000, 'Example Person Two', _at(25, 12, 14));
  }
  final inbox = <RawSms>[];
  final _opened = DateTime.now();
  int _cbe = 292000, _aw = 250583, _tele = 64550, _n = 0, _skip = 0;

  DateTime now() => DateTime(2026, 12, 25, 14, 20).add(DateTime.now().difference(_opened)).add(Duration(minutes: _skip));
  void evening() {
    final left = DateTime(2026, 12, 25, 18).difference(now()).inMinutes;
    if (left > 0) _skip += left + 1;
  }

  void _put(String from, String body, int at) => inbox.add(RawSms(from, body, at));
  void _cbeIn(int v, String who, int at) {
    final d = DateTime.fromMillisecondsSinceEpoch(at);
    _put(
      'CBE',
      'Dear xyz your Account 1*****0001 has been Credited with ETB ${_etb(v)} from $who, on ${_two(d.day)}/12/2026 at ${_two(d.hour)}:${_two(d.minute)}:00 with Ref No FTEXA${'${++_n}'.padLeft(7, '0')}. Your Current Balance is ETB ${_etb(_cbe += v)}.',
      at,
    );
  }

  void _cbeOut(int v, String who, int at) => _put(
    'CBE',
    'Dear xyz You have successfully transferred ETB ${_etb(v)} from account 1**0001 to account 1**0002 ($who). Service charge of ETB 0.50 and VAT(15%) of ETB 0.08 and Disaster Recovery(5%) of 0.03 with total of ETB ${_etb(v + 61)}. Your current balance is ETB ${_etb(_cbe -= v + 61)}. Thanks for Banking withCBE. https://mbreciept.cbe.com.et/v2-exampleONLY${'${++_n}'.padLeft(9, '0')} for feedback: https://forms.gle/exampleONLY0001',
    at,
  );
  void _awash(int v, String who, int at) => _put(
    'Awash Bank',
    'Dear Customer , You have transferred to other bank ETB  ${_etb(v)}  To 1000000000001 ($who) In Commercial Bank of Ethiopia with charge of 0.52 VAT: 0.08  EDRRF 0.03 ETB. Your available Balance is  ETB ${_etb(_aw -= v + 63)}. Receipt Link: https://awashpay.awashbank.com:8225/-0EXAMPLE${'${++_n}'.padLeft(2, '0')}-0AB000. Contact Center  8980.',
    at,
  );
  void _telebirr(int v, String what, int at) {
    final d = DateTime.fromMillisecondsSinceEpoch(at), no = 'EXA${'${++_n}'.padLeft(3, '0')}MPL1';
    _put(
      '127',
      'Dear xyz\n\nYou have paid ETB ${_etb(v)} for package $what purchase made for 251900000001 on ${_two(d.day)}/12/2026 ${_two(d.hour)}:${_two(d.minute)}:${_two(d.second)}. Your transaction number is $no. Your current balance is ETB ${_etb(_tele -= v)}.To download your payment information please click this link: https://transactioninfo.ethiotelecom.et/receipt/$no\n\nThank you for using telebirr\n\nEthio telecom',
      at,
    );
  }

  int _turn = 0;
  RawSms arrive(String bank) {
    final at = now().millisecondsSinceEpoch, i = _turn++ % 3;
    switch (bank) {
      case 'cbe':
        _cbeOut([32000, 8500, 121000][i], ['Example Cafe', 'Example Pharmacy', 'Example Supermarket'][i], at);
      case 'awash':
        _awash([25000, 6000, 41000][i], ['EXAMPLE PERSON THREE', 'EXAMPLE BAKERY', 'EXAMPLE TAILOR'][i], at);
      case 'in':
        _cbeIn([100000, 35000, 220000][i], ['Example Friend', 'Example Sister', 'Example Customer'][i], at);
      default:
        _telebirr([1000, 2500, 5000][i], ['Daily Birr 10', 'Daily Birr 25', 'Weekly Birr 50'][i], at);
    }
    return inbox.last;
  }

  @override
  Future<bool> canReadSms() async => true;
  @override
  Future<bool> askSms() async => true;
  @override
  Future<bool> askNotify() async => true;
  @override
  Future<void> openSettings() async {}
  @override
  Future<List<RawSms>> readInbox(List<String> senders, int since) async => [
    for (final m in inbox)
      if (m.at >= since && senders.contains(normalSender(m.sender))) m,
  ];
  @override
  Future<List<Sender>> senders() async => [
    (name: 'CBE', count: 12, last: _at(25, 12)),
    (name: '127', count: 4, last: _at(25, 11)),
    (name: 'Awash Bank', count: 2, last: _at(25, 10)),
  ];
  @override
  Future<void> notify(String title, String text, {String kind = 'payments'}) async => _say(kind, title, text);
  Future<bool> _phoneOnly() async {
    _say('phone', '', '');
    return false;
  }

  @override
  Future<bool> saveFile(String name, Uint8List bytes) => _phoneOnly();
  @override
  Future<Uint8List?> openFile() async {
    await _phoneOnly();
    return null;
  }

  @override
  Future<bool> hasDeviceLock() async => false;
  @override
  Future<bool> unlock(String title) async => true;
  @override
  Future<void> setPrivate(bool on) async {}
  @override
  Future<void> openLink(String url) => _phoneOnly();
  @override
  Future<void> setDaily(bool on, int minutes) async {}
  @override
  Future<void> setWidget(String income, String spent) async {}
}

Future<DatabaseFactory> _memory() async {
  final o = SqfliteFfiWebOptions(sqlite3WasmUri: Uri.parse(_wasm));
  final web = await sqfliteFfiWebLoadSqlite3Wasm(
    o,
    context: SqfliteFfiWebContextImpl(options: o, fs: InMemoryFileSystem()),
  );
  sqfliteFfiHandler = SqfliteFfiHandlerWeb(web);
  return buildDatabaseFactory(tag: 'memory', invokeMethod: (m, [a]) => ffiMethodCallHandleNoWebWorker(FfiMethodCall(m, a), web));
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final phone = Phone();
  final s = Store(await Ledger.open('/santimmap.db', factory: await _memory()), phone, clock: phone.now);
  for (final (k, v) in [('onboarded', '1'), ('askedNotify', '1'), ('sms', '1'), ('notify', '1'), ('theme', 'light'), ('limit', '2600000'), ('caps', '{"food":100000}')]) {
    await s.ledger.put(k, v);
  }
  await s.load();
  await s.sync();
  for (final (who, cat) in [('Example Landlord', 'home'), ('Example Shoes', 'shopping'), ('Example Supermarket', 'food')]) {
    await s.ledger.learn(who, cat);
  }
  await s.load();

  Future<void> message(String bank) async {
    final m = phone.arrive(bank);
    _say('sms', m.sender, m.body);
    await s.syncAfterSms(waits: const [0], found: (fresh) async => budgetAlert(s));
  }

  _handle = _Handle(
    message: ((String bank) => message(bank).toJS).toJS,
    set: ((String k, String v) => s.set(k, v).toJS).toJS,
    evening: (() {
      phone.evening();
      return sendDaily(s).toJS;
    }).toJS,
  );
  runApp(_Bars(child: SantimMapApp(s)));
  WidgetsBinding.instance.addPostFrameCallback((_) => _say('ready', '', ''));
}

/// Leaves room for the phone's own bars, which the page draws.
class _Bars extends StatelessWidget {
  const _Bars({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext c) {
    const bars = EdgeInsets.only(top: 34, bottom: 10);
    return MediaQuery(
      data: MediaQueryData.fromView(View.of(c)).copyWith(padding: bars, viewPadding: bars),
      child: child,
    );
  }
}

/// A mouse can drag the app like a finger.
class PhoneScroll extends MaterialScrollBehavior {
  const PhoneScroll();
  @override
  TargetPlatform getPlatform(BuildContext context) => TargetPlatform.android;
  @override
  Set<PointerDeviceKind> get dragDevices => PointerDeviceKind.values.toSet();
}

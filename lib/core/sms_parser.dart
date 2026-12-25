/// Turns one bank SMS into a payment, or says why it is not one.
///
/// Rules this file must keep:
/// * The message itself must state the direction. It is never guessed.
/// * The amount is the one tied to that statement, never a fee or a balance.
/// * Anything unclear is returned as [Unclear] so the person can decide.
library;

import 'money.dart';

enum Bank {
  cbe('CBE', ['CBE']),
  telebirr('Telebirr', ['127', 'telebirr']),
  awash('Awash', ['Awash Bank', 'AwashBank', 'Awash']);

  const Bank(this.label, this.senders);
  final String label;
  final List<String> senders;

  static Bank? byName(String? n) => values.where((b) => b.name == n).firstOrNull;
}

/// Compares whole sender names, ignoring case and spacing. "CBE-WIN" is not "CBE".
String normalSender(String s) => s.toLowerCase().replaceAll(RegExp(r'\s+'), '');

Bank? bankForSender(String sender, [Map<String, Bank> extra = const {}]) {
  final n = normalSender(sender);
  for (final b in Bank.values) {
    if (b.senders.any((s) => normalSender(s) == n)) return b;
  }
  return extra[n];
}

sealed class SmsResult {
  const SmsResult();
}

/// Not a payment: a survey, an advert, a one-time code or a failed payment.
class Ignored extends SmsResult {
  const Ignored(this.reason);
  final String reason;
}

/// Looks like a payment, but the app must not guess.
class Unclear extends SmsResult {
  const Unclear(this.reason, {this.amount, this.balance});
  final String reason;
  final int? amount, balance;
}

class Payment extends SmsResult {
  const Payment({
    required this.isIn,
    required this.amount,
    required this.fee,
    this.charge = 0,
    this.vat = 0,
    this.recovery = 0,
    this.balance,
    this.at,
    this.party,
    this.ref,
    this.link,
    this.account,
    this.category,
    this.warning,
    this.known = false,
  });
  final bool isIn;

  /// What was sent or received, without charges.
  final int amount;

  /// All charges together: service charge, VAT and disaster recovery.
  final int fee;
  final int charge, vat, recovery;
  final int? balance;
  final DateTime? at;
  final String? party, ref, link, account, category, warning;

  /// True when the text has a layout covered by a fixture from a real message.
  final bool known;

  int get total => isIn ? amount : amount + fee;
}

const _cur = r'(?:ETB|Birr|Br\.?)';
const _money = '(?:$_cur\\s*($amountPattern)|($amountPattern)\\s*$_cur\\b)';
const _loose = '(?:$_cur\\s*)?($amountPattern)';

RegExp _re(String s) => RegExp(s, caseSensitive: false);

final _out = [
  _re(r'\byou have (?:successfully )?(?:transferred|paid|sent|withdrawn|bought|purchased|recharged)\b'),
  _re(r'\b(?:has been|have been|was|is) (?:successfully )?debited\b'),
];
final _in = [_re(r'\byou have (?:successfully )?received\b'), _re(r'\b(?:has been|have been|was|is) (?:successfully )?credited\b')];
final _failed = _re(r'\b(?:failed|unsuccessful|declined|rejected|cancell?ed|insufficient|not (?:been )?(?:successful|completed|processed)|could not|unable to)\b');
final _reversed = _re(r'\b(?:revers(?:ed|al)|refund(?:ed)?)\b');
final _code = _re(r'\b(?:otp|one[- ]time (?:password|pin|code)|verification code|security code|activation code)\b');
final _moves = _re(r'debit|credit|transfer|paid|payment|received|withdraw|deposit|ተላል|ገቢ|ወጪ|ከፍለ|ተቀብለ');
final _evidence = _re(r'balance|transaction (?:number|id)|\bref|receipt|ቀሪ|ሂሳብ');
final _anyMoney = _re('$_money|$amountPattern\\s*ብር|ብር\\s*$amountPattern');

final _charge = _re('(?:service )?(?:charge|fee|commission)s?\\s*(?:of|is|:)?\\s*$_loose');
final _vat = _re('VAT\\s*(?:\\(\\d+(?:\\.\\d+)?%\\))?\\s*(?:on the (?:service )?(?:charge|fee))?\\s*(?:of|is|:)?\\s*$_loose');
final _recovery = _re('(?:disaster (?:risk )?recovery|EDRRF|DRRF)(?: fund)?\\s*(?:\\(\\d+(?:\\.\\d+)?%\\))?\\s*(?:of|is|:)?\\s*$_loose');
final _total = _re('\\btotal(?: amount)?\\s*(?:of|is|:)?\\s*$_loose');
final _balance = _re('\\bbalance\\s*(?:is|of|:)?\\s*(-)?\\s*$_loose');
final _dmy = _re(r'\b(\d{1,2})[/-](\d{1,2})[/-](\d{4})(?:,?\s+(?:at\s+)?(\d{1,2}):(\d{2})(?::(\d{2}))?(?:\s*([ap])m\b)?)?');
final _ymd = _re(r'\b(\d{4})-(\d{1,2})-(\d{1,2})(?:[T\s]+(\d{1,2}):(\d{2})(?::(\d{2}))?)?');
final _ref = _re(r'\b(?:transaction (?:number|id|ref(?:erence)?)|ref(?:erence)?(?: (?:no|number))?)\.?\s*(?:is|:)?\s*([A-Z0-9]{6,})\b');
final _url = _re(r'https://[^\s<>"]+');

// Layouts seen in real messages. See test/fixtures.dart.
final _known = {
  Bank.awash: _re(
    r'^Dear .*?You have transferred to other bank ETB [\d.,]+ To \d+ \(.+?\) In .+? with charge of [\d.]+ VAT: [\d.]+ EDRRF [\d.]+ ETB\. Your available Balance is ETB [\d.,]+\. Receipt Link: https://',
  ),
  Bank.cbe: _re(
    r'^Dear .*?You have successfully transferred ETB [\d.,]+ from account \S+ to account \S+ \(.+?\)\. Service charge of ETB [\d.]+ and VAT\(\d+%\) of ETB [\d.]+ and Disaster Recovery\(\d+%\) of [\d.]+ with total of ETB [\d.,]+\. Your current balance is ETB [\d.,]+\.',
  ),
  Bank.telebirr: _re(
    r'^Dear .*?You have paid ETB [\d.,]+ for package .+? purchase made for \d+ on \d+/\d+/\d+ \d+:\d+:\d+\. Your transaction number is \w+\. Your current balance is ETB [\d.,]+?\.\s*To download',
  ),
};

/// Only these sites are treated as receipts. Other links are never offered.
bool isReceiptHost(String host) {
  final h = host.toLowerCase();
  bool under(String d) => h == d || h.endsWith('.$d');
  return under('awashbank.com') || under('cbe.com.et') || under('ethiotelecom.et');
}

int? _find(RegExp r, String t, [int group = 1]) {
  final m = r.firstMatch(t);
  return m == null ? null : parseSantim(m[group]!);
}

SmsResult parseSms(Bank bank, String body, DateTime received) {
  final t = body.replaceAll(RegExp(r'[\s\u00a0\u200b]+'), ' ').trim();
  final hasMoney = _anyMoney.hasMatch(t);

  Match? first(List<RegExp> rs) => rs.map((r) => r.firstMatch(t)).nonNulls.firstOrNull;
  final o = first(_out), i = first(_in);

  if (o == null && i == null) {
    if (_code.hasMatch(t)) return const Ignored('code');
    if (_failed.hasMatch(t)) return const Ignored('failed');
    if (hasMoney && _moves.hasMatch(t) && _evidence.hasMatch(t)) {
      return Unclear('direction', balance: _find(_balance, t, 2));
    }
    return const Ignored('info');
  }

  final balMatch = _balance.firstMatch(t);
  var balance = balMatch == null ? null : parseSantim(balMatch[2]!);
  if (balance != null && balMatch![1] != null) balance = -balance;

  // Look for the amount only in the sentence that states the direction.
  final verb = o ?? i!;
  final rest = t.substring(verb.end);
  final stop = RegExp(r'(?<!\bBr)\.(?=\s|[A-Za-z]|$)').firstMatch(rest);
  final sentence = stop == null ? rest : rest.substring(0, stop.start);
  final am = _re(_money).firstMatch(sentence);
  final amount = am == null ? null : parseSantim((am[1] ?? am[2])!);

  if (o != null && i != null) return Unclear('direction', amount: amount, balance: balance);
  if (_reversed.hasMatch(t)) return Unclear('reversed', amount: amount, balance: balance);
  if (_failed.hasMatch(t)) return Unclear('failed', amount: amount, balance: balance);
  if (amount == null || amount == 0 || _re(r'charge|fee|VAT|balance').hasMatch(sentence.substring(0, am!.start))) {
    return Unclear('amount', balance: balance);
  }

  final isIn = i != null;
  final charge = _find(_charge, t) ?? 0, vat = _find(_vat, t) ?? 0, recovery = _find(_recovery, t) ?? 0;
  var fee = charge + vat + recovery;
  String? warning;
  final stated = _find(_total, t);
  if (stated != null && !isIn && stated != amount + fee) {
    // The bank's own total is what left the account.
    warning = 'total';
    if (stated >= amount) fee = stated - amount;
  }
  if (isIn && fee > 0) warning = 'fee';
  if (!isIn && fee == 0 && _re('(?:charge|fee|commission|VAT)\\b[^.]*?$_money').hasMatch(t)) warning = 'fee';
  if (balMatch == null && _re(r'\bbalance\b').hasMatch(t)) warning ??= 'balance';

  String? link;
  for (final m in _url.allMatches(t)) {
    final u = Uri.tryParse(m[0]!.replaceFirst(RegExp(r'[.,;)]+$'), ''));
    if (u != null && isReceiptHost(u.host)) {
      link = u.toString();
      break;
    }
  }
  var ref = _ref.firstMatch(t)?[1];
  if (ref != null && !ref.contains(RegExp(r'\d'))) ref = null;
  if (ref == null && link != null) {
    // CBE and Awash give no reference in words, but each receipt link is unique.
    final tail = Uri.parse(link).pathSegments.where((s) => s.isNotEmpty).lastOrNull;
    if (tail != null && tail.length >= 8 && tail.contains(RegExp(r'\d'))) ref = tail;
  }

  String? tail(String? acc) {
    final d = acc?.replaceAll(RegExp(r'[^\d*xX]'), '') ?? '';
    final end = RegExp(r'\d+$').firstMatch(d)?[0] ?? '';
    return end.length < 3 ? null : end.substring(end.length > 4 ? end.length - 4 : 0);
  }

  final own = isIn
      ? _re(r'\byour account (\S*\d)').firstMatch(t) ?? _re(r'\bto (?:your )?account (\S*\d)').firstMatch(t) ?? _re(r'\baccount (\S*\d) (?:has been|was|is) ').firstMatch(t)
      : _re(r'\bfrom (?:your )?account (\S*\d)').firstMatch(t) ?? _re(r'\byour account (\S*\d)').firstMatch(t) ?? _re(r'\baccount (\S*\d) (?:has been|was|is) ').firstMatch(t);

  String? party, category;
  final pack = _re(r'\bfor package (.+?) purchase made for ').firstMatch(t);
  if (pack != null) {
    party = pack[1];
    category = 'phone';
  } else {
    final named = _re(isIn ? r'\bfrom (?:account )?\S*\d \(([^)]+)\)' : r'\bto (?:account )?\S*\d \(([^)]+)\)').firstMatch(sentence);
    party =
        named?[1] ??
        _re(
          '\\b(?:${isIn ? 'from|by' : 'to|for'})\\b (?!(?:your )?account\\b|other bank\\b)(.+?)(?= on \\d| with | via | at \\d| using | from | by |[,(]|\$)',
        ).firstMatch(sentence.substring(am.end))?[1];
  }
  party = party?.trim();
  if (party != null && (party.isEmpty || party.length > 80 || !party.contains(RegExp(r'[^\d\s*+]')))) party = null;

  return Payment(
    isIn: isIn,
    amount: amount,
    fee: isIn ? 0 : fee,
    charge: charge,
    vat: vat,
    recovery: recovery,
    balance: balance,
    at: _when(t, received),
    party: party,
    ref: ref,
    link: link,
    account: tail(own?[1]),
    category: category,
    warning: warning,
    known: _known[bank]!.hasMatch(t),
  );
}

/// The time written in the message, if it agrees with when the message came.
DateTime? _when(String t, DateTime received) {
  int n(String? s) => s == null ? 0 : int.parse(s);
  DateTime? d;
  final a = _dmy.firstMatch(t), b = _ymd.firstMatch(t);
  DateTime? make(int y, int mo, int da, int h, int mi, int s) {
    final r = DateTime(y, mo, da, h, mi, s);
    return r.month == mo && r.day == da && h < 24 && mi < 60 ? r : null;
  }

  if (a != null) {
    if (a[4] == null) return null; // A date without a time adds nothing.
    var h = n(a[4]);
    if (a[7] != null) h = h % 12 + (a[7]!.toLowerCase() == 'p' ? 12 : 0);
    d = make(n(a[3]), n(a[2]), n(a[1]), h, n(a[5]), n(a[6]));
  } else if (b != null && b[4] != null) {
    d = make(n(b[1]), n(b[2]), n(b[3]), n(b[4]), n(b[5]), n(b[6]));
  }
  if (d == null) return null;
  final gap = received.difference(d);
  return gap.inHours > 72 || gap.inHours < -2 ? null : d;
}

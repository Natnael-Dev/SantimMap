/// Turns one bank SMS into a payment, or says why it is not one.
///
/// Rules this file must keep:
/// * The message itself must state the direction. It is never guessed.
/// * The amount is the one tied to that statement, never a fee or a balance.
/// * Anything unclear is returned as [Unclear] so the person can decide.
library;

import 'calendar.dart' show ethiopia;
import 'money.dart';

/// The names are stored in the ledger, so a bank may be added but never renamed.
///
/// Only the first three banks have been checked against real messages here. For
/// nine more, others published real wordings; see docs/BANKS.md.
enum Bank {
  cbe('CBE', ['CBE']),
  telebirr('Telebirr', ['127', 'telebirr']),
  awash('Awash', ['Awash Bank', 'AwashBank', 'Awash']),
  boa('Abyssinia', ['BOA']),
  dashen('Dashen', ['Dashen Bank', 'Dashen']),
  cbeBirr('CBE Birr', ['CBE Birr']),
  mpesa('M-PESA', ['MPESA', 'M-PESA']),
  zemen('Zemen', ['Zemen Bank', 'Zemen']),
  nib('Nib', ['NIB']),
  hibret('Hibret', ['Hibret Bank', 'Hibret', 'Hibir Mobile']),
  amhara('Amhara', ['Amhara Bank', 'Amhara']),
  ahadu('Ahadu', ['Ahadu Bank', 'Ahadu']),
  berhan('Berhan', ['Berhan Bank', 'Berhan']),
  apollo('Apollo', ['Apollo']),
  abay('Abay', ['Abay Bank', 'Abay']),
  addis('Addis', ['Addis']),
  bunna('Bunna', ['Bunna Bank', 'Bunna']),
  coop('Coopbank', ['CBO', 'Coop', 'COOPayEBIRR']),
  enat('Enat', ['Enat']),
  gadaa('Gadaa', ['Gadaa']),
  global('Global', ['GBE', 'Global']),
  goh('Goh Betoch', ['Goh']),
  hijra('Hijra', ['Hijra']),
  lion('Anbesa', ['Lion']),
  oromia('Oromia', ['Oromia Bank', 'Oromia', 'OIB']),
  rammis('Rammis', ['Rammis']),
  sidama('Sidama', ['Sidama']),
  siinqee('Siinqee', ['Siinqee']),
  tsedey('Tsedey', ['Tsedey Bank', 'Tsedey']),
  tsehay('Tsehay', ['Tsehay']),
  wegagen('Wegagen', ['Wegagen Bank', 'Wegagen']),
  zamzam('ZamZam', ['ZamZam Bank', 'Zamzam']);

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

// The end of "telebirr 251900000001" is not a currency.
const _cur = r'(?:ETB|(?<!\btele[- ]?)Birr|Br\.?)';
// A phone or account number before the currency is not the amount.
const _money = '(?:(?:$_cur|ብር)\\s*-?\\s*($amountPattern|\\.\\d{2}\\b)|(?<![\\d.,*])(?!\\d{9})($amountPattern)\\s*(?:$_cur\\b|ብር))';
const _loose = '(?:$_cur\\s*)?($amountPattern)';

RegExp _re(String s) => RegExp(s, caseSensitive: false);

// Words up to the end of the sentence. A point inside an amount does not end it.
const _run = r'(?:[^.።]|\.(?=\d))*?';
const _you = r'(?<!\b(?:if|when|once|after|until|before) )\byou (?:have )?(?:successfully )?';

final _out = [
  _re(r'\byou have (?:just |successfully )?(?:transfer+ed|paid|sent|withdrawn?|bought|purchased|recharged|donated|repaid)\b'),
  _re('$_you(?:transfer+ed|paid|sent|withdrew|bought) (?=$_cur|\\d)'),
  _re(r'(?<!\b(?:will|to|not) be )(?<!\bnot )\b(?:debited|withdrawn) (?:successfully )?(?=(?:with|by|for|from)\b|ETB|Birr)'),
  _re(r'\b(?:has been|have been|was|is) (?:successfully )?(?:debited|withdrawn)\b'),
  _re('\\b(?:debit(?: transaction)?|withdrawal|merchant payment|telebirr transfer) of (?=$_cur|\\d)'),
  _re(r'\bwithdrawal(?: has been| was| is) made\b'),
  _re('\\bmade from (?:your )?(?:account|a/?c)\\b'),
  _re('\\byou have made (?=$_money\\.? transfer\\b)'),
  _re('\\bmobile top-?up transaction of (?=$_cur|\\d)'),
  // "Your payment of ETB 5 to a school is due" is only a reminder.
  _re('\\b(?:your|fees) payment of (?=(?:$_cur|\\d)$_run\\bto (?!your\\b))(?=.*?\\b(?:been successful|successfully|completed|receipt link)\\b)'),
  _re('\\brequest to withdraw (?=$_run\\bfrom your\\b.*?\\b(?:success|complet))'),
  _re(r'ከፍለዋል|አስተላልፈዋል|ልከዋል|ገዝተዋል|ወጪ ተደርጓል|ወጪ ሆኗል'),
  _re(r'\bbaastaniirtu\b'), // Afaan Oromo: you have withdrawn
];
final _in = [
  _re(r'\byou have (?:successfully )?received\b'),
  _re('${_you}received (?=$_cur|\\d)'),
  _re(r'(?<!\b(?:will|to|not) be )(?<!\bnot )\bcredited (?:successfully )?(?=(?:with|by|to your)\b)'),
  _re(r'\b(?:has been|have been|was|is) (?:successfully )?credited\b'),
  _re('\\b(?:credit|deposit) of (?=(?:$_cur|\\d)$_run\\bto your\\b)'),
  _re(r'\bdeposit(?: has been| was| is) made\b'),
  _re(r'\bmade to (?:your )?(?:account|a/?c)\b'),
  _re(r'\b(?:has been|was|is) deposited (?:in)?to (?:your )?(?:account|a/?c)\b'),
  _re(r'\binward (?:\w+ )?transfer\b'),
  _re('(?<!\\byou )\\bhas (?:deposited|transferred|sent) (?=$_run\\bto your\\b)'),
  _re(r'ተቀብለዋል|ገቢ ተደርጓል|ገቢ ተደርጎልዎታል|ገቢ ሆኗል'),
  _re(r'\btti galeera\b'), // Afaan Oromo: has entered the account
];

/// A card payment often names no direction, only a purchase. An advert can use the
/// same words, so this counts only beside proof that something happened.
final _card = [
  _re(
    '(?<!\\b(?:every|each|any|next|first|minimum|(?:on|off|with) your) (?:\\w+ )?)\\b(?:purchase|(?:POS|card) (?:purchase |payment )?(?:transaction|purchase|payment)) (?:of |for )?(?=$_cur|\\d|$_foreign)',
  ),
  _re('\\bcard (?:(?:ending|number|no\\.?)(?: in| with)? )?(?:[\\d*x]+ )?(?:has been|was|is) (?:successfully )?(?:charged|used)\\b(?=$_run(?:$_cur|$_foreign))'),
  _re('\\byou have (?:just |successfully )?spent (?=$_money (?:at|using|with)\\b)'),
];
const _foreign = r'(?:USD|EUR|GBP|AED|SAR|CNY|KES)\b|[$€£]';

/// The day of a purchase. Adverts name the day something ends: "until 31/01/2027".
final _dated = _re(r'(?<!\b(?:until|till|before|by|to) )\b\d{1,2}[/-]\d{1,2}[/-]\d{2,4}\b');
final _shop = _re(r'\bat (?!\d)(.+?)(?= on \d| at \d| using | with | was | has | is |[,(;]|$)');

final _approved = _re(r'\b(?:was|is|has been) (?:successful|successfully|approved|completed)\b');
final _advert = _re(r'\b(?:win|get|gets|gift|free|offer|discount|cash ?back|bonus|reward|prize|chance|lucky|enjoy|earn|save)\b|[%!]');

/// The message says nothing but that there was a purchase: "Card purchase of ETB 5 at X."
final _bareCard = _re('^(?:dear [^,:]+[,:] ?)?(?:an? |your )?(?:\\w+ )?(?:purchase|transaction|payment) (?:of |for )?$_money at\\b');

/// A one-time code stands beside its name or after "is", or the message says to use it.
const _secret =
    r'\b(?:otp|one[- ]time (?:password|pin|code)|(?:verification|secret|security|activation|confirmation) code|password|pin|(?<!\b(?:approval|authori[sz]ation|auth) )code)\b';
const _digits = r'(?<![\d*.,])\d{3}[- ]?\d{1,5}\b(?![.,]?\d)';
final _codeGiven = _re('$_secret\\s*(?:is|:|=|-|#)?\\s*$_digits|\\b(?:use|enter) (?:the code )?$_digits|$_digits (?:is|as) (?:your|the|an?)\\b$_run$_secret');
final _codeLater = _re('$_secret$_run(?:\\bis|:)\\s*$_digits');

/// "Never share your OTP, call 8397" gives no code.
final _secrecy = _re('\\b(?:(?:never|not|don.t)\\b$_run\\b(?:share|ask|give|tell|disclose|reveal)|keep\\b$_run\\b(?:secret|safe|private|confidential))\\b(?:[^.።]|\\.(?=\\d))*');

/// The wallet got the money, so the bank's own account did not.
final _toTelebirr = _re(
  r'\b(?:credited|deposited|transferred|sent) (?:successfully )?(?:in)?to (?:your |the |a )?(?:(?:account|wallet|number) )?(?:tele-? ?birr\b|\+?\d+ \(tele-? ?birr\b)'
  r'|\btele-? ?birr (?:(?:account|wallet|number|no\.?) ){0,2}(?:\+?[\d*x]+ )?(?:\([^)]*\) )?(?:has been|have been|was|is) (?:successfully )?(?:credited|deposited)\b',
);
final _toPhone = _re(r'(?<!\byour (?:[\w-]+ ){0,3})(?<![\d*])(?:\+?251|0)[79]\d{8} (?:\([^)]*\) )?(?:has been|was|is) (?:successfully )?credited\b');
final _fromYour = _re(r'''\bfrom your (?:bank )?(?:account|acct|a/?c)\b''');
const _phoneWallets = {Bank.telebirr, Bank.mpesa, Bank.cbeBirr, Bank.coop};

/// "If you are unable to open the link, call us" says nothing about this payment.
final _advice = _re(r'\b(?:if|in case|should you)\b(?:[^.,።]|[.,](?=\d))*');

/// Cash given to an M-PESA agent raises the balance, but it is most likely the
/// person's own cash. It is not counted as income, and the person is asked.
final _agent = _re('\\byou have (?:successfully )?deposited\\b(?=$_run\\bagent\\b)');
final _asked = _re(r'\breceived an? (?:\w+ ){0,2}request\b');
final _airtime = _re('\\breceived (?:your )?$_money (?:\\w+ ){0,2}(?:airtime|bonus|data)\\b|\\bhave recharged your prepaid mobile\\b');
final _overdue = _re(r'\boverdue\b');
final _loanGiven = _re(r'\bloan\b.*?\bdisbursed\b');
final _ownSaving = _re('\\bwithdraw\\w*\\b(?=$_run\\bfrom your savings?\\b)');
final _toYour = _re(r'\bto your ((?:\w+ ){1,4}?)account\b');
final _held = _re(r'\b(?:is|was|been) (?:locked|blocked|held)\b');
final _loan = _re(r'\b(?:loan|overdraft)\b');
final _failed = _re(
  r'\b(?:failed|unsuccessful|declined|rejected|cancell?ed|insufficient|not (?:been )?(?:successful|completed|processed)|could not|unable to|(?:is|are) (?:still )?pending)\b|አልተሳካም|በቂ (?:ሒሳብ|ሂሳብ) የለ',
);
final _reversed = _re(r'\b(?:revers(?:ed|al)|refund(?:ed)?)\b|ተመላሽ');
final _code = _re(r'\b(?:otp|one[- ]time (?:password|pin|code)|verification code|secret code|security code|activation code)\b');
final _moves = _re(r'debit|credit|transfer|paid|payment|purchase|\bspent\b|\bcharged\b|received|withdraw|deposit|ተላል|ገቢ|ወጪ|ከፍለ|ተቀብለ|herreega');
// A masked account number, such as 1****0001, is evidence too.
final _masked = _re(r'\d*[*x]{2,}\d{3,}');
final _evidence = _re(r'\d*[*x]{2,}\d{3,}|balance|\bbal\b|(?:transaction|txn) (?:number|id)|\bref|receipt|loan id|outstanding credit|hafteen herreega|ቀሪ|ሂሳብ|ሒሳብ');
final _anyMoney = _re('$_money|$amountPattern\\s*ብር|ብር\\s*$amountPattern');

// "Coffee 250" is a shop and not a fee of 250.
final _charge = _re('(?<![a-z])(?:service ?)?(?:charge|fee|commission)s?\\s*(?:\\([^)]*\\)\\s*)?(?:of|is|:|-)?\\s*$_loose');
final _vat = _re('(?:(?<![a-z])VAT|\\bTax(?= [\\d.,]+\\s*Br))\\s*(?:\\(\\d+(?:\\.\\d+)?%\\))?\\s*(?:on the (?:service )?(?:charge|fee))?\\s*(?:of|is|:|-)?\\s*$_loose');
final _recovery = _re('(?:disaster (?:risk )?(?:recovery|response|fund)|EDRRF|DRRF)(?: fund)?\\s*(?:\\(\\d+(?:\\.\\d+)?%\\))?\\s*(?:of|is|:)?\\s*$_loose');
final _recoveryBefore = _re('\\bpaid $_loose\\s*$_cur?\\s*for \\d+% disaster\\b');
final _total = _re('\\btotal(?: amount)?\\s*(?:of|is|:)?\\s*$_loose');
final _balance = _re(
  '(?<!\\b(?:loan|debt|savings?|outstanding|unpaid|credit|bonus|overdraft|airtime|procoin) (?:account )?)(?:\\b(?:balance|bal)\\b\\.?|(?<!የ)ቀሪ (?:ሂሳብዎ?|ሒሳብዎ?)|\\bhafteen herreega (?:CBE Birr )?keessanii)'
  '\\s*(?:in the account )?(?:now is|is now|now|is|was|of)?\\s*:?\\s*(-)?\\s*(?:$_cur\\s*)?(?:ብር\\s*)?(-)?\\s*($amountPattern)',
);
final _dmy = _re(r'\b(\d{1,2})[/-](\d{1,2})[/-](\d{4}|\d{2})(?:,?\s+(?:at\s+)?(\d{1,2}):(\d{2})(?::(\d{2}))?(?:\s*([ap])m\b)?)?');
final _dMony = _re(r'\b(\d{1,2})[ -](jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*[ -](\d{4}),?\s+(?:at\s+)?(\d{1,2}):(\d{2})(?::(\d{2}))?(?:\s*([ap])m\b)?');
final _ymd = _re(r'\b(\d{4})-(\d{1,2})-(\d{1,2})(?:[T\s]+(\d{1,2}):(\d{2})(?::(\d{2}))?)?');
// A transaction number comes before any other reference in the message.
final _refs = [
  _re(r'\b(?:transaction|txn) (?:number|id)\.?\s*(?:is|:)?\s*([A-Z0-9]{6,})\b'),
  _re(r'መለያ ቁጥር\s*:?\s*([A-Z0-9]{6,})'),
  _re(r'\blakkoofsa nagahee\s*([A-Z0-9]{6,}?)(?=\s?tiin\b)'),
  _re(r'\b(?:(?:transaction|txn) (?:number|id|ref(?:erence)?)|ref(?:erence)?(?: (?:no|number))?)\.?\s*(?:is|:)?\s*([A-Z0-9]{6,})\b'),
];
// An amount without a currency, only right after the verb: "debited 2000 on 2026-05-02".
final _bare = _re('^\\s*(?:($amountPattern)(?= on \\d)|(\\d[\\d,]*\\.\\d{2})(?= from\\b))');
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
  return under('awashbank.com') || under('cbe.com.et') || under('ethiotelecom.et') || under('bankofabyssinia.com') || under('zemenbank.com');
}

int? _find(RegExp r, String t, [int group = 1]) {
  final m = r.firstMatch(t);
  return m == null ? null : parseSantim(m[group]!);
}

SmsResult parseSms(Bank bank, String body, DateTime received) {
  final t = body.replaceAll(RegExp(r'[\s\u00a0\u200b]+'), ' ').trim();
  final hasMoney = _anyMoney.hasMatch(t);

  Match? first(List<RegExp> rs) => rs.map((r) => r.firstMatch(t)).nonNulls.firstOrNull;
  final agent = bank == Bank.mpesa ? _agent.firstMatch(t) : null;
  var o = first(_out), i = first(_in) ?? agent;
  final said = t.replaceAll(_advice, '');
  final failed = _failed.hasMatch(said), reversed = _reversed.hasMatch(said);
  final open = t.replaceAll(_secrecy, ''), code = _codeGiven.hasMatch(t) || _codeLater.hasMatch(open);
  Match? card;
  if (o == null && i == null && !failed && !reversed) {
    final bought = first(_card), done = _bal(t) != null || _approved.hasMatch(t), hint = _evidence.hasMatch(t), advert = _advert.hasMatch(t);
    if (code) {
      // A code comes before a payment. One that is over is never passed over.
      if (bought != null && (done || _re(r'\bcharged\b').hasMatch(t))) return Unclear('direction', balance: _bal(t));
    } else if (bought != null && (done || _masked.hasMatch(t) || (hint && !advert))) {
      o = card = bought;
    } else if ((bought != null && _dated.hasMatch(t)) || ((hint || !advert) && _bareCard.hasMatch(t))) {
      // A date alone is not proof, but it is never passed over: a shop can be
      // called "Save More", and a receipt can end with "Enjoy!".
      return const Unclear('direction');
    }
  }
  if (i != null && o == null && bank != Bank.telebirr && (_toTelebirr.hasMatch(t) || (!_phoneWallets.contains(bank) && _toPhone.hasMatch(t)))) {
    if (!_fromYour.hasMatch(t)) return Unclear('direction', balance: _bal(t));
    o = i;
    i = null;
  }
  // Beside a payment, a gift of airtime makes the message unclear, not worthless.
  if (o == null && _airtime.hasMatch(t)) return const Ignored('airtime');
  if (o == null && _asked.hasMatch(t)) return Unclear('direction', balance: _bal(t));

  if (o == null && i == null) {
    if (code || _code.hasMatch(open)) return const Ignored('code');
    if (_held.hasMatch(t)) return const Ignored('held');
    if (hasMoney && reversed && _evidence.hasMatch(t)) return Unclear('reversed', balance: _bal(t));
    if (failed) return const Ignored('failed');
    if (_overdue.hasMatch(t)) return const Ignored('info');
    if (hasMoney && _loanGiven.hasMatch(t)) return const Unclear('loan');
    if (hasMoney && _moves.hasMatch(t) && _evidence.hasMatch(t)) {
      return Unclear('direction', balance: _bal(t));
    }
    return const Ignored('info');
  }

  final balance = _bal(t);

  // Look for the amount only in the sentence that states the direction: first
  // after the verb, then before it ("ETB 50 has been debited").
  final verb = o ?? i!;
  var start = 0, end = t.length;
  for (final m in _stop.allMatches(t)) {
    if (m.end <= verb.start) start = m.end;
    if (m.start >= verb.end) {
      end = m.start;
      break;
    }
  }
  final sentence = t.substring(verb.end, end), lead = t.substring(start, verb.start);
  final money = _re(_money), notAmount = _re(r'\b(?:charge|fee|VAT|balance|bal|commission|total)\b[^\d]*$');
  var am = money.firstMatch(sentence);
  if (am != null && notAmount.hasMatch(sentence.substring(0, am.start))) am = null;
  am ??= _bare.firstMatch(sentence);
  final after = am != null;
  if (am == null) {
    for (final m in money.allMatches(lead)) {
      if (!notAmount.hasMatch(lead.substring(0, m.start))) am = m;
    }
  }
  final digits = am?[1] ?? am?[2];
  // Dashen writes 90 santim as "ETB .90".
  var amount = digits == null ? null : parseSantim(digits.startsWith('.') ? '0$digits' : digits);

  if (o != null && i != null) return Unclear('direction', amount: amount, balance: balance);
  // Out of the saving is into the wallet, and money sent to the person's account
  // at another bank is reported by that bank too.
  if ((bank == Bank.telebirr && _ownSaving.hasMatch(t)) || (i != null && _elsewhere(bank, t))) {
    return Unclear('direction', amount: amount, balance: balance);
  }
  if (reversed) return Unclear('reversed', amount: amount, balance: balance);
  if (failed) return Unclear('failed', amount: amount, balance: balance);
  if (amount == null || amount == 0) return Unclear('amount', balance: balance);
  if (i != null && _loan.hasMatch(t)) return Unclear('loan', amount: amount, balance: balance);

  final isIn = i != null;
  final charge = _find(_charge, t) ?? 0, vat = _find(_vat, t) ?? 0, recovery = _find(_recovery, t) ?? _find(_recoveryBefore, t) ?? 0;
  var fee = charge + vat + recovery;
  String? warning;
  final stated = _find(_total, t);
  if (!isIn && fee > 0 && fee < amount && (stated == null || stated == amount) && _re(r'\bincluding (?:the )?(?:s\.? ?charge|service charge|charge|fee)').hasMatch(t)) {
    amount -= fee; // "debited with ETB 505.75 including S.charge ETB 5"
  }
  if (stated != null && !isIn && stated != amount + fee) {
    // The bank's own total is what left the account.
    warning = 'total';
    if (stated >= amount) fee = stated - amount;
  }
  if (isIn && fee > 0) warning = 'fee';
  if (!isIn && fee == 0 && _re('(?<![a-z])(?:charge|fee|commission|VAT)\\b[^.]*?$_money').hasMatch(t)) warning = 'fee';
  if (balance == null && _re(r'\bbalance\b').hasMatch(t)) warning ??= 'balance';

  String? link;
  for (final m in _url.allMatches(t)) {
    final u = Uri.tryParse(m[0]!.replaceFirst(RegExp(r'[.,;)]+$'), ''));
    if (u != null && isReceiptHost(u.host)) {
      link = u.toString();
      break;
    }
  }
  var ref = _refs.map((r) => r.firstMatch(t)?[1]).nonNulls.where((r) => r.contains(RegExp(r'\d'))).firstOrNull;
  if (ref == null && link != null) {
    // CBE and Awash give no reference in words, but each receipt link is unique.
    final u = Uri.parse(link);
    final tail = u.queryParameters['trx'] ?? u.pathSegments.where((s) => s.isNotEmpty && s != 'pdf').lastOrNull;
    if (tail != null && tail.length >= 8 && tail.contains(RegExp(r'\d'))) ref = tail;
  }

  String? party, category;
  final pack = _re(r'\bfor package (.+?) purchase made for ').firstMatch(t);
  if (pack != null) {
    party = pack[1];
    category = 'phone';
  } else if (_re(r'\bfor a transfer made by\b').hasMatch(t)) {
    party = _re(r'\bfor a transfer made by (?!through\b)(.+?) through\b').firstMatch(t)?[1];
  } else {
    final words = after ? sentence : '$lead ${verb[0]} $sentence';
    final shop = card == null ? null : _shop.firstMatch(sentence);
    final named = _re(isIn ? r'\bfrom (?:account )?\S*\d \(([^)]+)\)' : r'\bto (?:account )?\S*\d \(([^)]+)\)').firstMatch(words);
    // "Example Person has sent ETB 50 to your account"
    final giver = !isIn || !_re('^has (?!been)').hasMatch(verb[0]!) ? null : _re(r'^(?:dear [^,]+, ?)?(.+?) ?$').firstMatch(lead);
    party =
        named?[1] ??
        _re(r'\bpurchased from (.+?)(?= on \d| for plate|[,(]|$)').firstMatch(words)?[1] ??
        giver?[1] ??
        shop?[1] ??
        _re(
          '\\b(?:${isIn ? 'from|by' : 'to|for'})\\b (?!your\\b|(?:\\w+ )?(?:account|a/?c)\\b|IPS\\b|other bank\\b|transaction\\b|pay\\b)(.+?)(?= on \\d| with | via | at \\d| using | from | by | to | for \\d| for any | ref\\b|[,(;]|\$)',
        ).firstMatch(after ? sentence.substring(am!.end) : sentence)?[1];
  }
  if (isIn && bank == Bank.mpesa && _re(r'\bagent\b').hasMatch('$lead $sentence')) {
    category = 'transfer';
    warning ??= 'agent';
  }
  // "1000000000001-Example Person" and "Example Person - 251900000001"
  party = party?.trim().replaceAll(RegExp(r'^\(?\d{10,}\)?\s*-\s*|\s*-\s*\d{10,}$'), '');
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
    account: ownAccount(t, isIn: isIn),
    category: category,
    warning: warning,
    known: _known[bank]?.hasMatch(t) ?? false,
  );
}

final _stop = RegExp(r'(?<!\b(?:Br|No|Ref|Mr|Mrs|Ms|Dr|A/C|Acc|S)|\dBr)\.(?=\s|[A-Za-z]|$)|[።\u1362]', caseSensitive: false);

/// True when the message says the money went to the person's account at another bank.
bool _elsewhere(Bank bank, String t) {
  for (final m in _toYour.allMatches(t)) {
    final name = normalSender(m[1]!).replaceAll(RegExp(r'bank$'), '');
    if (Bank.values.any((b) => b != bank && [b.label, ...b.senders].any((s) => normalSender(s) == name))) return true;
  }
  return false;
}

/// The balance of the account itself, never of a loan, a saving or a bonus.
int? _bal(String t) {
  final m = _balance.firstMatch(t), v = m == null ? null : parseSantim(m[3]!);
  return v == null
      ? null
      : (m![1] ?? m[2]) == null
      ? v
      : -v;
}

/// The time written in the message, if it agrees with when the message came.
/// Banks write Ethiopian time (UTC+3), wherever the phone is.
DateTime? _when(String t, DateTime received) {
  int n(String? s) => s == null ? 0 : int.parse(s);
  DateTime? d;
  final a = _dmy.firstMatch(t), b = _ymd.firstMatch(t), w = _dMony.firstMatch(t);
  DateTime? make(int y, int mo, int da, int h, int mi, int s) {
    final r = DateTime.utc(y, mo, da, h, mi, s);
    return r.month == mo && r.day == da && h < 24 && mi < 60 ? r.subtract(ethiopia).toLocal() : null;
  }

  int hour(Match m) => m[7] == null ? n(m[4]) : n(m[4]) % 12 + (m[7]!.toLowerCase() == 'p' ? 12 : 0);
  if (a != null) {
    if (a[4] == null) return null; // A date without a time adds nothing.
    d = make(n(a[3]) + (a[3]!.length == 2 ? 2000 : 0), n(a[2]), n(a[1]), hour(a), n(a[5]), n(a[6]));
  } else if (w != null) {
    d = make(n(w[3]), 'janfebmaraprmayjunjulaugsepoctnovdec'.indexOf(w[2]!.toLowerCase()) ~/ 3 + 1, n(w[1]), hour(w), n(w[5]), n(w[6]));
  } else if (b != null && b[4] != null) {
    d = make(n(b[1]), n(b[2]), n(b[3]), n(b[4]), n(b[5]), n(b[6]));
  }
  if (d == null) return null;
  final gap = received.difference(d);
  return gap.inHours > 72 || gap.inHours < -2 ? null : d;
}

/// The last digits of the person's own account, when the message names it.
String? ownAccount(String t, {required bool isIn}) {
  const acc = r'''(?:account|acct|acc|a/?c)\b\.?(?: ?(?:no|number|num)\b\.?)?\s*:?\s*[('"]?([\d*xX\\.-]*\d)''';
  final own =
      _re('\\b${isIn ? 'to' : 'from'} (?:your )?(?:bank )?$acc').firstMatch(t) ??
      _re('\\byour (?:bank )?$acc').firstMatch(t) ??
      _re('\\b$acc[)\'"]*,? (?:has been|was|is|(?:debit|credit)ed) ').firstMatch(t);
  final d = own?[1]!.replaceAll(RegExp(r'[^\d*xX]'), '') ?? '';
  final end = RegExp(r'\d+$').firstMatch(d)?[0] ?? '';
  return end.length < 3 ? null : end.substring(end.length > 4 ? end.length - 4 : 0);
}

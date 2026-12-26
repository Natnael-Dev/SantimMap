/// Money is a whole number of santim everywhere. 1 birr = 100 santim.
library;

/// Matches one written amount. It never swallows a full stop that ends a
/// sentence, so "9.43.To" gives 9.43. It takes wrong groups such as "1,00.00"
/// whole, so that [parseSantim] refuses them instead of reading 1 birr.
const amountPattern = r'\d+(?:,\d+)*(?:\.\d+)?';

/// Returns null when the text is not an exact amount of santim.
int? parseSantim(String text) {
  final m = RegExp(r'^(\d+|\d{1,3}(?:,\d{3})+)(?:\.(\d+))?$').firstMatch(text.trim());
  if (m == null) return null;
  final whole = int.tryParse(m[1]!.replaceAll(',', ''));
  if (whole == null || whole > 90000000000000) return null;
  var part = m[2] ?? '';
  if (part.length > 2) {
    if (part.substring(2).replaceAll('0', '').isNotEmpty) return null;
    part = part.substring(0, 2);
  }
  return whole * 100 + (part.isEmpty ? 0 : int.parse(part.padRight(2, '0')));
}

String _group(int n) => n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ',');

/// Exact amount without a sign: 1,265.50 or 80.
String fmt(int santim) {
  final a = santim.abs(), c = a % 100;
  return c == 0 ? _group(a ~/ 100) : '${_group(a ~/ 100)}.${c.toString().padLeft(2, '0')}';
}

/// Exact amount with a minus when it is below zero.
String fmtSigned(int santim) => '${santim < 0 ? '−' : ''}${fmt(santim)}';

/// Whole birr, rounded towards zero.
String whole(int santim) => _group(santim.abs() ~/ 100);

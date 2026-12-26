/// Gregorian and Ethiopian dates. A budget month follows the chosen calendar.
library;

/// Ethiopia is three hours ahead of UTC all year.
const ethiopia = Duration(hours: 3);

/// The date in Ethiopia at the moment [d], as 2026-12-25.
String ethiopianDate(DateTime d) => d.toUtc().add(ethiopia).toIso8601String().substring(0, 10);

typedef EthDate = ({int year, int month, int day});

int _jdn(DateTime d) => DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/ 86400000 + 2440588;
const _epoch = 1723856;

EthDate toEthiopian(DateTime d) {
  final j = _jdn(d) - _epoch, r = j % 1461, n = r % 365 + 365 * (r ~/ 1460);
  return (year: 4 * (j ~/ 1461) + r ~/ 365 - r ~/ 1460, month: n ~/ 30 + 1, day: n % 30 + 1);
}

DateTime fromEthiopian(int y, int m, int d) {
  final j = _epoch + 365 + 365 * (y - 1) + y ~/ 4 + 30 * m + d - 31;
  final u = DateTime.fromMillisecondsSinceEpoch((j - 2440588) * 86400000, isUtc: true);
  return DateTime(u.year, u.month, u.day);
}

/// One budget month: [start] is included, [end] is not.
class Period {
  const Period(this.start, this.end);
  final DateTime start, end;

  factory Period.of(DateTime d, {required bool ethiopian}) {
    if (!ethiopian) return Period(DateTime(d.year, d.month), DateTime(d.year, d.month + 1));
    final e = toEthiopian(d);
    // The short 13th month is joined to Nehase so nobody budgets for five days.
    final m = e.month == 13 ? 12 : e.month;
    return Period(fromEthiopian(e.year, m, 1), m == 12 ? fromEthiopian(e.year + 1, 1, 1) : fromEthiopian(e.year, m + 1, 1));
  }

  /// The seven days that hold [d].
  factory Period.week(DateTime d, {required bool sunday}) {
    final back = sunday ? d.weekday % 7 : d.weekday - 1;
    return Period(DateTime(d.year, d.month, d.day - back), DateTime(d.year, d.month, d.day - back + 7));
  }

  factory Period.day(DateTime d) => Period(DateTime(d.year, d.month, d.day), DateTime(d.year, d.month, d.day + 1));

  /// The day in Ethiopia that holds [d], wherever the phone is.
  factory Period.dayInEthiopia(DateTime d) {
    final e = d.toUtc().add(ethiopia), start = DateTime.utc(e.year, e.month, e.day).subtract(ethiopia);
    return Period(start.toLocal(), start.add(const Duration(days: 1)).toLocal());
  }

  Period stepWeek(int by) => Period(DateTime(start.year, start.month, start.day + 7 * by), DateTime(end.year, end.month, end.day + 7 * by));

  Period step(int by, {required bool ethiopian}) => Period.of(by < 0 ? start.subtract(const Duration(days: 1)) : end, ethiopian: ethiopian);

  bool contains(DateTime d) => !d.isBefore(start) && d.isBefore(end);

  /// Days left, with today counted.
  int daysLeft(DateTime now) => DateTime.utc(end.year, end.month, end.day).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
}

const _enM = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _enLong = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
const _amG = ['ጃንዋሪ', 'ፌብሩዋሪ', 'ማርች', 'ኤፕሪል', 'ሜይ', 'ጁን', 'ጁላይ', 'ኦገስት', 'ሴፕቴምበር', 'ኦክቶበር', 'ኖቬምበር', 'ዲሴምበር'];
const _ethAm = ['መስከረም', 'ጥቅምት', 'ኅዳር', 'ታኅሣሥ', 'ጥር', 'የካቲት', 'መጋቢት', 'ሚያዝያ', 'ግንቦት', 'ሰኔ', 'ሐምሌ', 'ነሐሴ', 'ጳጉሜ'];
const _ethEn = ['Meskerem', 'Tikimt', 'Hidar', 'Tahsas', 'Tir', 'Yekatit', 'Megabit', 'Miyazya', 'Ginbot', 'Sene', 'Hamle', 'Nehase', 'Pagume'];

String dayLabel(DateTime d, {required bool am, required bool ethiopian}) {
  if (ethiopian) {
    final e = toEthiopian(d);
    return am ? '${_ethAm[e.month - 1]} ${e.day}' : '${_ethEn[e.month - 1]} ${e.day}';
  }
  return am ? '${_amG[d.month - 1]} ${d.day}' : '${d.day} ${_enM[d.month - 1]}';
}

String monthLabel(Period p, {required bool am, required bool ethiopian}) {
  if (ethiopian) {
    final e = toEthiopian(p.start);
    return '${(am ? _ethAm : _ethEn)[e.month - 1]} ${e.year}';
  }
  return '${(am ? _amG : _enLong)[p.start.month - 1]} ${p.start.year}';
}

String clock(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

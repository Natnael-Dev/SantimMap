import '../core/calendar.dart';
import '../core/money.dart';
import '../core/store.dart';
import 'kit.dart';

/// The words of the daily message: what was spent today, and nothing else.
String dailyWords(Store s) {
  final today = s.todayInEthiopia;
  if (!s.notifyAmounts || s.hidesSum(today)) return s.t('dailyReady');
  if (today.spent == 0) return s.t('spentNone');
  return s.t('spentToday').replaceFirst('%', fmt(today.spent));
}

/// Sends the daily message, at most once for a day in Ethiopia.
Future<void> sendDaily(Store s) async {
  final day = ethiopianDate(s.now());
  // Say what is known rather than nothing when reading takes too long.
  await s.sync().timeout(const Duration(seconds: 20), onTimeout: () {});
  // Reading can take until after midnight. The new day has its own message.
  if (!s.daily || !s.onboarded || s.dailyTold == day || ethiopianDate(s.now()) != day) return;
  // Android keeps its own mark of the day too, so ending in between cannot tell it twice.
  if (await s.native.notify(dailyWords(s), '', kind: 'daily')) await s.set('dailyTold', day);
}

/// Says once per month and limit when 80% and then all of the limit is used.
Future<void> budgetAlert(Store s) async {
  // Only that a message comes would tell how full a hidden budget is.
  if (s.hidesMonth) return;
  final limit = s.limit;
  if (!s.budgetAlerts || limit == null || limit <= 0) return;
  final level = s.month.spent >= limit ? 100 : (s.month.spent * 100 >= limit * 80 ? 80 : 0);
  final key = '${s.period.start.millisecondsSinceEpoch}:$limit:', old = s.alerted;
  if (level == 0 || (old.startsWith(key) && (int.tryParse(old.substring(key.length)) ?? 0) >= level)) return;
  await s.set('alerted', '$key$level');
  await s.native.notify(s.t('budget$level'), s.notifyAmounts ? '${s.t(s.left! < 0 ? 'over' : 'left')}: ${fmt(s.left!.abs())} ${s.t('birr')}' : s.t('openToSee'), kind: 'budget');
}

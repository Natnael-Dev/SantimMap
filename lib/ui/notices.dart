import '../core/money.dart';
import '../core/store.dart';
import 'kit.dart';

/// The words of the daily spending message.
(String, String) dailyWords(Store s) {
  if (s.hideMoney || !s.notifyAmounts) return (s.t('dailyReady'), s.t('openToSee'));
  String m(int v) => '${fmt(v)} ${s.t('birr')}';
  final d = s.today, left = s.left;
  return (
    d.spent == 0 ? s.t('spentNone') : '${s.t('spentToday')}: ${m(d.spent)}',
    [
      if (d.income > 0) '${s.t('in')}: ${m(d.income)}',
      '${s.t('thisWeek')}: ${m(s.week.spent)}',
      if (left != null) left < 0 ? '${s.t('over')}: ${m(-left)}' : '${s.t('perDay')}: ${m(s.perDay!)}',
    ].join('\n'),
  );
}

Future<void> sendDaily(Store s) async {
  await s.sync();
  if (!s.daily || !s.onboarded) return;
  final (title, text) = dailyWords(s);
  // Said once a month here; Home keeps showing it until the person answers.
  final due = s.updateDue && s.updateTold != s.updateMark;
  if (due) await s.set('updateTold', s.updateMark);
  await s.native.notify(title, due ? '$text\n${s.t('updateDue')}' : text, kind: 'daily');
}

/// Says once per month and limit when 80% and then all of the limit is used.
Future<void> budgetAlert(Store s) async {
  final limit = s.limit;
  if (!s.budgetAlerts || limit == null || limit <= 0) return;
  final level = s.month.spent >= limit ? 100 : (s.month.spent * 100 >= limit * 80 ? 80 : 0);
  final key = '${s.period.start.millisecondsSinceEpoch}:$limit:', old = s.alerted;
  if (level == 0 || (old.startsWith(key) && int.parse(old.substring(key.length)) >= level)) return;
  await s.set('alerted', '$key$level');
  final show = !s.hideMoney && s.notifyAmounts;
  await s.native.notify(s.t('budget$level'), show ? '${s.t(s.left! < 0 ? 'over' : 'left')}: ${fmt(s.left!.abs())} ${s.t('birr')}' : s.t('openToSee'), kind: 'budget');
}

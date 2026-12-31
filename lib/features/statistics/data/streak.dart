import 'worship_activity.dart';

/// The state of one day in a streak.
enum StreakDay { done, excused, open, missed, future }

/// The user's streak as shown in the app, on share cards and on widgets.
class Streak {
  const Streak({
    required this.length,
    required this.longest,
    required this.today,
    required this.todayDone,
    required this.aliveUntil,
  });

  factory Streak.read([DateTime? now]) {
    final today = WorshipLog.day(now ?? DateTime.now());
    final length = WorshipLog.currentStreak(date: today);
    final longest = WorshipLog.longestStreak();
    return Streak(
      length: length,
      longest: longest > length ? longest : length,
      today: today,
      todayDone: WorshipLog.hasActivity(today),
      aliveUntil: _aliveUntil(today),
    );
  }

  /// The last day the streak survives without any new worship.
  static DateTime _aliveUntil(DateTime today) {
    var day = today;
    if (WorshipLog.hasActivity(day)) day = _after(day);
    while (WorshipLog.isExcused(day)) {
      day = _after(day);
    }
    return day;
  }

  static DateTime _after(DateTime date) =>
      DateTime(date.year, date.month, date.day + 1);

  static const milestones = [3, 7, 14, 21, 30, 40, 60, 100, 150, 200, 300, 365];

  final int length;
  final int longest;
  final DateTime today;
  final bool todayDone;
  final DateTime aliveUntil;

  /// The next length worth aiming for. After a year, every further hundred.
  int get nextMilestone => milestones.firstWhere(
    (goal) => goal > length,
    orElse: () => (length ~/ 100 + 1) * 100,
  );

  /// The milestone behind [nextMilestone], where its progress starts.
  int get previousMilestone =>
      length > milestones.last
          ? length ~/ 100 * 100
          : milestones.lastWhere((goal) => goal <= length, orElse: () => 0);

  /// Whether today's worship completed a milestone.
  bool get atMilestone => todayDone && previousMilestone == length;

  double get progress {
    final from = previousMilestone;
    return ((length - from) / (nextMilestone - from)).clamp(0, 1).toDouble();
  }

  StreakDay stateOf(DateTime date) {
    final day = WorshipLog.day(date);
    if (day.isAfter(today)) return StreakDay.future;
    if (WorshipLog.hasActivity(day)) return StreakDay.done;
    if (WorshipLog.isExcused(day)) return StreakDay.excused;
    return day == today ? StreakDay.open : StreakDay.missed;
  }

  /// The seven days of this week, from the locale's [firstDayOfWeek], where
  /// Sunday is 0.
  List<DateTime> week(int firstDayOfWeek) {
    final back = (today.weekday - firstDayOfWeek) % 7;
    return [
      for (var i = 0; i < 7; i++)
        DateTime(today.year, today.month, today.day - back + i),
    ];
  }
}

/// "يوم" in the form Arabic uses after [count], without the number.
String arabicDayUnit(int count) {
  if (count == 1) return 'يوم';
  if (count == 2) return 'يومان';
  final rest = count % 100;
  return rest >= 3 && rest <= 10
      ? 'أيام'
      : rest >= 11
      ? 'يومًا'
      : 'يوم';
}

/// A number of days in words, such as "٣ أيام" or "3 days".
String daysLabel(int count, String number, {required bool arabic}) => !arabic
    ? '$number ${count == 1 ? 'day' : 'days'}'
    : switch (count) {
        1 => 'يوم واحد',
        2 => 'يومان',
        _ => '$number ${arabicDayUnit(count)}',
      };

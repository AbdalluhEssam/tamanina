import '../../statistics/data/worship_activity.dart';
import 'ramadan_period.dart';

/// What the user logged for a day of fasting.
enum FastStatus {
  fasted,

  /// Not fasted in Ramadan, so it is to be made up.
  toMakeUp,
}

/// The days fasted, and the days still owed.
abstract final class FastingLog {
  static const _missedPrefix = 'fast_owed_';
  static const _previousKey = 'qada_previous';
  static const _madeUpKey = 'qada_made_up';

  static String _date(DateTime date) =>
      WorshipLog.day(date).toIso8601String().split('T').first;

  static FastStatus? status(DateTime date) {
    if (!WorshipLog.isAvailable) return null;
    if (WorshipLog.hasActivity(date, activity: WorshipActivity.fasting)) {
      return FastStatus.fasted;
    }
    return WorshipLog.box.get('$_missedPrefix${_date(date)}') == true
        ? FastStatus.toMakeUp
        : null;
  }

  static Future<void> setStatus(DateTime date, FastStatus? status) async {
    if (!WorshipLog.isAvailable) return;
    await WorshipLog.mark(
      WorshipActivity.fasting,
      date,
      done: status == FastStatus.fasted,
    );
    final key = '$_missedPrefix${_date(date)}';
    await (status == FastStatus.toMakeUp
        ? WorshipLog.box.put(key, true)
        : WorshipLog.box.delete(key));
  }

  static int count(Iterable<DateTime> dates, FastStatus wanted) =>
      dates.where((date) => status(date) == wanted).length;

  /// Days owed from before the app kept count.
  static int get previous => !WorshipLog.isAvailable
      ? 0
      : WorshipLog.box.get(_previousKey, defaultValue: 0) as int;

  static Future<void> setPrevious(int days) =>
      WorshipLog.box.put(_previousKey, days.clamp(0, 999));

  static List<String> get _madeUp => !WorshipLog.isAvailable
      ? const []
      : List<String>.from(
          WorshipLog.box.get(_madeUpKey, defaultValue: const <String>[])
              as List,
        );

  /// How many owed days the user has made up.
  static int get madeUp => _madeUp.length;

  static int get _missed => !WorshipLog.isAvailable
      ? 0
      : WorshipLog.box.keys
            .whereType<String>()
            .where((key) => key.startsWith(_missedPrefix))
            .length;

  /// Days still to be made up.
  static int get owed {
    final days = previous + _missed - madeUp;
    return days < 0 ? 0 : days;
  }

  static bool madeUpOn(DateTime date) => _madeUp.contains(_date(date));

  /// Logs a fast that makes up for one owed day, or takes it back.
  static Future<void> setMadeUp(DateTime date, bool done) async {
    if (!WorshipLog.isAvailable) return;
    final day = _date(date);
    final days = {..._madeUp};
    if (!(done ? days.add(day) : days.remove(day))) return;
    await WorshipLog.box.put(_madeUpKey, days.toList());
    await WorshipLog.mark(WorshipActivity.fasting, date, done: done);
  }

  static const shawwalGoal = 6;

  /// Voluntary fasts in the month after [ramadan]. The day of Eid is never
  /// one of them, nor are the days that made up for Ramadan.
  static int shawwalFasts(RamadanMonth ramadan) {
    final made = _madeUp.toSet();
    final dates = shawwalDates(ramadan);
    final fasts = dates.where(
      (date) =>
          status(date) == FastStatus.fasted && !made.contains(_date(date)),
    );
    return fasts.length.clamp(0, shawwalGoal);
  }

  /// The days of Shawwal on which fasting is allowed.
  static Iterable<DateTime> shawwalDates(RamadanMonth ramadan) sync* {
    final eid = ramadan.dateOf(ramadan.length + 1);
    // A month is never shorter than 29 days, and the day of Eid is skipped.
    for (var day = 1; day < 29; day++) {
      yield DateTime(eid.year, eid.month, eid.day + day);
    }
  }
}

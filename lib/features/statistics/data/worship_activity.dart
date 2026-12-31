import 'package:flutter/material.dart' show DateUtils;
import 'package:hive_flutter/hive_flutter.dart';

enum WorshipActivity { tasbeeh, adhkar, quran, prayer, hifz, fasting }

/// How a prayer was prayed. A prayer logged without saying how has no status.
enum PrayerStatus { congregation, alone }

class WorshipLog {
  static bool get isAvailable => Hive.isBoxOpen('statistics');
  static Box get box => Hive.box('statistics');

  static DateTime day(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  static String _dateKey(DateTime date) =>
      day(date).toIso8601String().split('T').first;

  static String _key(WorshipActivity activity, DateTime date) =>
      'activity_${activity.name}_${_dateKey(date)}';

  static int count(WorshipActivity activity, DateTime date) {
    if (!isAvailable) return 0;
    return box.get(_key(activity, date), defaultValue: 0) as int;
  }

  static int total(WorshipActivity activity) {
    if (!isAvailable) return 0;
    final legacyKey = switch (activity) {
      WorshipActivity.tasbeeh => 'total_tasbeeh',
      WorshipActivity.adhkar => 'total_azkar',
      WorshipActivity.quran => 'total_quran_pages',
      WorshipActivity.prayer => 'prayers_on_time',
      WorshipActivity.hifz || WorshipActivity.fasting => null,
    };
    var total = legacyKey == null
        ? 0
        : (box.get(legacyKey, defaultValue: 0) as num).toInt();
    for (final key in box.keys.whereType<String>()) {
      if (key.startsWith('activity_${activity.name}_')) {
        total += (box.get(key) as num).toInt();
      }
    }
    return total;
  }

  static Future<void> record(WorshipActivity activity) async {
    if (!isAvailable) return;
    final today = DateTime.now();
    await box.put(_key(activity, today), count(activity, today) + 1);
  }

  /// Logs an activity done once a day, or takes it back.
  static Future<void> mark(
    WorshipActivity activity,
    DateTime date, {
    required bool done,
  }) async {
    if (!isAvailable) return;
    final key = _key(activity, date);
    await (done ? box.put(key, 1) : box.delete(key));
  }

  static Future<void> openQuranPage(int page) async {
    if (!isAvailable) return;
    final today = DateTime.now();
    final key = 'opened_quran_${_dateKey(today)}';
    final pages = List<int>.from(box.get(key, defaultValue: <int>[]) as List);
    if (pages.contains(page)) return;
    await box.putAll({
      key: [...pages, page],
      _key(WorshipActivity.quran, today): pages.length + 1,
    });
  }

  static bool prayerCompleted(String prayer, DateTime date) {
    if (!isAvailable) return false;
    return (box.get(
              'completed_prayer_${_dateKey(date)}',
              defaultValue: <String>[],
            )
            as List)
        .contains(prayer);
  }

  static Future<void> setPrayerCompleted(
    String prayer,
    DateTime date,
    bool completed,
  ) async {
    if (!isAvailable) return;
    final key = 'completed_prayer_${_dateKey(date)}';
    final prayers = List<String>.from(
      box.get(key, defaultValue: <String>[]) as List,
    );
    if (completed && !prayers.contains(prayer)) prayers.add(prayer);
    if (!completed) prayers.remove(prayer);
    await box.putAll({
      key: prayers,
      _key(WorshipActivity.prayer, date): prayers.length,
      if (!completed)
        _statusKey(date): _statuses(date)..remove(prayer),
    });
  }

  static String _statusKey(DateTime date) => 'prayer_status_${_dateKey(date)}';

  static Map<String, String> _statuses(DateTime date) =>
      Map<String, String>.from(
        box.get(_statusKey(date), defaultValue: const <String, String>{})
            as Map,
      );

  static PrayerStatus? prayerStatus(String prayer, DateTime date) {
    if (!isAvailable) return null;
    return PrayerStatus.values.asNameMap()[_statuses(date)[prayer]];
  }

  static int congregationCount(DateTime date) => !isAvailable
      ? 0
      : _statuses(
          date,
        ).values.where((name) => name == PrayerStatus.congregation.name).length;

  /// Logs [prayer] as prayed, in [status].
  static Future<void> setPrayerStatus(
    String prayer,
    DateTime date,
    PrayerStatus status,
  ) async {
    if (!isAvailable) return;
    await box.put(_statusKey(date), {
      ..._statuses(date),
      prayer: status.name,
    });
    await setPrayerCompleted(prayer, date, true);
  }

  static String _excusedKey(DateTime date) => 'excused_${_dateKey(date)}';

  /// A day on which the user is excused from prayer or fasting. It neither
  /// extends a streak nor breaks it.
  static bool isExcused(DateTime date) =>
      isAvailable && box.get(_excusedKey(date)) == true;

  static Future<void> setExcused(DateTime date, bool excused) async {
    if (!isAvailable) return;
    await (excused
        ? box.put(_excusedKey(date), true)
        : box.delete(_excusedKey(date)));
  }

  /// حساب نقاط اليوم من مختلف الأنشطة التعبدية
  static int dailyScore([DateTime? date]) {
    if (!isAvailable) return 0;
    final target = date ?? DateTime.now();
    final prayers = count(WorshipActivity.prayer, target);
    final adhkar = count(WorshipActivity.adhkar, target);
    final quran = count(WorshipActivity.quran, target);
    final tasbeeh = count(WorshipActivity.tasbeeh, target);
    return (prayers * 25) + (adhkar * 20) + (quran * 10) + (tasbeeh ~/ 5);
  }

  /// حساب إجمالي النقاط لكل الأوقات
  static int totalScore() {
    if (!isAvailable) return 0;
    final prayers = total(WorshipActivity.prayer);
    final adhkar = total(WorshipActivity.adhkar);
    final quran = total(WorshipActivity.quran);
    final tasbeeh = total(WorshipActivity.tasbeeh);
    return (prayers * 25) + (adhkar * 20) + (quran * 10) + (tasbeeh ~/ 5);
  }

  static bool hasActivity(DateTime date, {WorshipActivity? activity}) =>
      activity == null
      ? WorshipActivity.values.any((kind) => count(kind, date) > 0)
      : count(activity, date) > 0;

  /// An unfinished current day leaves yesterday's streak available to extend,
  /// and an excused day is passed over.
  static int currentStreak({DateTime? date, WorshipActivity? activity}) {
    var cursor = day(date ?? DateTime.now());
    if (!hasActivity(cursor, activity: activity)) cursor = _previous(cursor);
    var streak = 0;
    while (true) {
      if (hasActivity(cursor, activity: activity)) {
        streak++;
      } else if (!isExcused(cursor)) {
        return streak;
      }
      cursor = _previous(cursor);
    }
  }

  static DateTime _previous(DateTime date) =>
      DateTime(date.year, date.month, date.day - 1);

  /// Every day with at least one act of worship, oldest first.
  static List<DateTime> activeDays() {
    if (!isAvailable) return const [];
    final days = <String>{
      for (final key in box.keys.whereType<String>())
        if (key.startsWith('activity_') && (box.get(key) as num) > 0)
          key.substring(key.length - 10),
    };
    return days.map(DateTime.tryParse).nonNulls.toList()..sort();
  }

  /// The longest streak so far, including the current one.
  static int longestStreak() {
    var longest = 0;
    var run = 0;
    DateTime? last;
    for (final date in activeDays()) {
      if (last != null) {
        var cursor = _previous(date);
        while (cursor.isAfter(last) && isExcused(cursor)) {
          cursor = _previous(cursor);
        }
        if (!DateUtils.isSameDay(cursor, last)) run = 0;
      }
      run++;
      if (run > longest) longest = run;
      last = date;
    }
    return longest;
  }

  /// شارة المستخدم بناءً على إجمالي النقاط
  static String userBadgeName(int score, {required bool arabic}) {
    if (score >= 600) {
      return arabic ? 'سابق بالخيرات' : 'Pioneer';
    } else if (score >= 300) {
      return arabic ? 'نور الطمأنينة' : 'Radiant';
    } else if (score >= 100) {
      return arabic ? 'الذاكر المثابر' : 'Devoted';
    } else {
      return arabic ? 'مبتدئ الطمأنينة' : 'Seeker';
    }
  }
}

import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/services/prayer_service_enhanced.dart';
import 'worship_activity.dart';

/// The prayer the app asks about when it opens: the latest one whose time has
/// come and that is not logged yet.
class PrayerCheckIn {
  const PrayerCheckIn({required this.prayer, required this.date, this.endsAt});

  final PrayerTimeData prayer;

  /// The day the prayer belongs to. After midnight Isha is still yesterday's.
  final DateTime date;

  /// When its time runs out. Null for Isha, which is only asked about before
  /// the next Fajr.
  final DateTime? endsAt;

  bool inTime(DateTime now) => endsAt?.isAfter(now) ?? true;

  static const enabledKey = 'prayer_check_in';
  static const _askedKey = 'prayer_check_in_asked';
  static const _againKey = 'prayer_check_in_again';

  /// Time to pray before the question is worth asking.
  static const grace = Duration(minutes: 15);

  /// How long "not yet" keeps the question away.
  static const snooze = Duration(minutes: 30);

  String get _token =>
      '${prayer.name}_${date.toIso8601String().split('T').first}';

  /// The question to ask now, or null.
  static PrayerCheckIn? find({
    required DateTime now,
    required DailyPrayerTimes today,
    DailyPrayerTimes? yesterday,
  }) {
    for (final schedule in [today, ?yesterday]) {
      for (final prayer in schedule.obligatoryPrayers.reversed) {
        if (prayer.time.isAfter(now)) continue;
        final date = WorshipLog.day(schedule.date);
        return now.difference(prayer.time) < grace ||
                WorshipLog.prayerCompleted(prayer.name, date) ||
                WorshipLog.isExcused(date)
            ? null
            : PrayerCheckIn(
                prayer: prayer,
                date: date,
                endsAt: switch (prayer.name) {
                  'Fajr' => schedule.sunrise.time,
                  'Dhuhr' => schedule.asr.time,
                  'Asr' => schedule.maghrib.time,
                  'Maghrib' => schedule.isha.time,
                  _ => null,
                },
              );
      }
    }
    return null;
  }

  /// [find] for the current time, unless the user answered or turned it off.
  static Future<PrayerCheckIn?> due(
    PrayerServiceEnhanced service, {
    DateTime? now,
  }) async {
    if (!WorshipLog.isAvailable) return null;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(enabledKey) == false) return null;
    final time = now ?? DateTime.now();
    final today = await service.getTodayPrayerTimes();
    if (today == null) return null;
    final checkIn = find(
      now: time,
      today: today,
      yesterday: time.isBefore(today.fajr.time)
          ? await service.getPrayerTimes(
              DateTime(today.date.year, today.date.month, today.date.day - 1),
            )
          : null,
    );
    if (checkIn == null || prefs.getString(_askedKey) != checkIn._token) {
      return checkIn;
    }
    final again = prefs.getInt(_againKey);
    return again != null && time.millisecondsSinceEpoch >= again
        ? checkIn
        : null;
  }

  /// Remembers that the question was shown, so closing it is respected.
  /// With [askAgain], it returns after [snooze].
  Future<void> markAsked({bool askAgain = false, DateTime? now}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_askedKey, _token);
    await (askAgain
        ? prefs.setInt(
            _againKey,
            (now ?? DateTime.now()).add(snooze).millisecondsSinceEpoch,
          )
        : prefs.remove(_againKey));
  }
}

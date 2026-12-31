import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/calendar/hijri_day.dart';
import '../../../core/services/prayer_service_enhanced.dart';

/// The two reminders of a fasting day. Both are off until the user asks.
enum RamadanReminder {
  /// Before Fajr, to eat.
  suhoor([30, 45, 60, 90]),

  /// Before Maghrib, for dua.
  iftar([5, 10, 15, 30]);

  const RamadanReminder(this.choices);

  /// Minutes before the prayer.
  final List<int> choices;

  String get _key => 'ramadan_${name}_minutes';

  /// Zero when it is off.
  int minutes(SharedPreferences preferences) {
    final saved = preferences.getInt(_key) ?? 0;
    return choices.contains(saved) ? saved : 0;
  }

  Future<void> save(SharedPreferences preferences, int minutes) =>
      preferences.setInt(_key, minutes);

  /// When it is due on the day of [times], or null outside Ramadan.
  DateTime? at(DailyPrayerTimes times, int minutes) {
    if (minutes == 0) return null;
    if (HijriDay.of(times.date).month != HijriDay.ramadan) return null;
    final prayer = switch (this) {
      suhoor => times.fajr,
      iftar => times.maghrib,
    };
    return prayer.time.subtract(Duration(minutes: minutes));
  }

  String title({required bool arabic}) => switch (this) {
    suhoor => arabic ? 'حان وقت السحور' : 'Time for suhoor',
    iftar => arabic ? 'اقترب الإفطار' : 'Iftar is close',
  };

  String body(int minutes, {required bool arabic}) => switch (this) {
    suhoor =>
      arabic
          ? 'باقي $minutes دقيقة على الفجر. في السحور بركة.'
          : '$minutes minutes to Fajr. There is blessing in suhoor.',
    iftar =>
      arabic
          ? 'باقي $minutes ${minutes <= 10 ? 'دقائق' : 'دقيقة'} على المغرب. أكثر من الدعاء.'
          : '$minutes minutes to Maghrib. Make plenty of dua.',
  };
}

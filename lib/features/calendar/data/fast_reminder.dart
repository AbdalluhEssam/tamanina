import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/calendar/hijri_day.dart';
import 'occasion.dart';

/// Voluntary fasts the user can be reminded of on the evening before. All are
/// off until they ask.
enum FastReminder {
  week({Occasion.monday, Occasion.thursday}),
  whiteDays({Occasion.whiteDay}),
  greatDays({Occasion.arafah, Occasion.tasua, Occasion.ashura});

  const FastReminder(this.occasions);

  final Set<Occasion> occasions;

  String get _key => 'fast_reminder_$name';
  static const _minuteKey = 'fast_reminder_minute_of_day';
  static const _defaultMinute = 20 * 60;

  bool isOn(SharedPreferences preferences) =>
      preferences.getBool(_key) ?? false;

  Future<void> save(SharedPreferences preferences, {required bool on}) =>
      preferences.setBool(_key, on);

  /// When to remind, in minutes after midnight.
  static int minuteOfDay(SharedPreferences preferences) =>
      preferences.getInt(_minuteKey) ?? _defaultMinute;

  static Future<void> saveMinuteOfDay(
    SharedPreferences preferences,
    int minute,
  ) => preferences.setInt(_minuteKey, minute);

  /// What the user wants to be told about [date] the evening before it.
  static List<Occasion> wanted(SharedPreferences preferences, DateTime date) {
    final chosen = {
      for (final reminder in values)
        if (reminder.isOn(preferences)) ...reminder.occasions,
    };
    return chosen.isEmpty
        ? const []
        : Occasion.on(date).where(chosen.contains).toList();
  }

  static String title({required bool arabic}) =>
      arabic ? 'صيام الغد' : 'Tomorrow’s fast';

  static String body(
    DateTime date,
    List<Occasion> occasions, {
    required bool arabic,
  }) {
    final names = occasions.map((occasion) => occasion.name(arabic: arabic));
    final hijri = HijriDay.of(date);
    final day = '${hijri.day} ${hijri.monthName(arabic: arabic)}';
    return arabic
        ? 'غدًا $day: ${names.join('، ')}. انوِ صيامه وتسحّر.'
        : 'Tomorrow is $day: ${names.join(', ')}. Make your intention and eat suhoor.';
  }
}

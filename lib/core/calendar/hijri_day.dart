import 'package:flutter/foundation.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A date in the Umm al-Qura calendar, moved by the user's own correction.
///
/// Months start when the new moon is sighted, so a country can be a day or two
/// away from any calculated calendar. [shift] holds that difference, and every
/// Hijri date in the app comes from here so that they all agree.
@immutable
class HijriDay {
  const HijriDay(this.year, this.month, this.day);

  factory HijriDay.of(DateTime date) {
    final calendar = HijriCalendar.fromDate(
      DateTime(date.year, date.month, date.day + shift.value),
    );
    return HijriDay(calendar.hYear, calendar.hMonth, calendar.hDay);
  }

  static const muharram = 1;
  static const shaban = 8;
  static const ramadan = 9;
  static const shawwal = 10;
  static const dhulHijjah = 12;

  /// The whole years the calculated calendar covers.
  static const firstYear = 1357;
  static const lastYear = 1499;

  static const maxShift = 2;
  static const _shiftKey = 'hijri_day_shift';

  /// How many days the user's country is ahead of the calculated calendar.
  static final shift = ValueNotifier<int>(0);

  static void restore(SharedPreferences preferences) => shift.value =
      (preferences.getInt(_shiftKey) ?? 0).clamp(-maxShift, maxShift);

  static Future<void> saveShift(int days) async {
    shift.value = days.clamp(-maxShift, maxShift);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setInt(_shiftKey, shift.value);
  }

  static final _calendar = HijriCalendar();

  /// The day in our calendar on which a Hijri month starts.
  static DateTime startOf(int year, int month) {
    final start = _calendar.hijriToGregorian(year, month, 1);
    return DateTime(start.year, start.month, start.day - shift.value);
  }

  static int daysIn(int year, int month) =>
      _calendar.getDaysInMonth(year, month);

  static const _namesAr = [
    'محرم',
    'صفر',
    'ربيع الأول',
    'ربيع الثاني',
    'جمادى الأولى',
    'جمادى الآخرة',
    'رجب',
    'شعبان',
    'رمضان',
    'شوال',
    'ذو القعدة',
    'ذو الحجة',
  ];
  static const _namesEn = [
    'Muharram',
    'Safar',
    'Rabi al-Awwal',
    'Rabi al-Thani',
    'Jumada al-Ula',
    'Jumada al-Akhirah',
    'Rajab',
    'Shaban',
    'Ramadan',
    'Shawwal',
    'Dhul Qadah',
    'Dhul Hijjah',
  ];

  final int year;
  final int month;
  final int day;

  String monthName({required bool arabic}) =>
      nameOfMonth(month, arabic: arabic);

  static String nameOfMonth(int month, {required bool arabic}) =>
      (arabic ? _namesAr : _namesEn)[month - 1];

  String label({required bool arabic}) =>
      '$day ${monthName(arabic: arabic)} $year';

  @override
  bool operator ==(Object other) =>
      other is HijriDay &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);
}

/// One month of the Hijri calendar, as the user's country counts it.
class HijriMonth {
  HijriMonth(this.year, this.month)
    : start = HijriDay.startOf(year, month),
      length = HijriDay.daysIn(year, month);

  final int year;
  final int month;
  final DateTime start;
  final int length;

  String name({required bool arabic}) =>
      HijriDay.nameOfMonth(month, arabic: arabic);

  /// The calendar date of a day of the month, counted from one.
  DateTime dateOf(int day) =>
      DateTime(start.year, start.month, start.day + day - 1);

  late final List<DateTime> dates = [
    for (var day = 1; day <= length; day++) dateOf(day),
  ];
}

import '../../../core/calendar/hijri_day.dart';
import '../../statistics/data/worship_activity.dart';

/// The month of Ramadan in one Hijri [year].
class RamadanMonth extends HijriMonth {
  RamadanMonth(int year) : super(year, HijriDay.ramadan);
}

/// Where a date stands in relation to Ramadan.
class RamadanPeriod {
  RamadanPeriod(DateTime date)
    : date = WorshipLog.day(date),
      hijri = HijriDay.of(date);

  final DateTime date;
  final HijriDay hijri;

  bool get isRamadan => hijri.month == HijriDay.ramadan;
  bool get isShawwal => hijri.month == HijriDay.shawwal;

  /// This month of Ramadan, or the next one.
  late final RamadanMonth month = RamadanMonth(
    hijri.year + (hijri.month > HijriDay.ramadan ? 1 : 0),
  );

  /// This month of Ramadan, or the last one.
  late final RamadanMonth latest = RamadanMonth(
    hijri.year - (hijri.month < HijriDay.ramadan ? 1 : 0),
  );

  int get year => month.year;
  DateTime get start => month.start;
  int get daysInMonth => month.length;
  int get daysUntilStart => _utcDay(start).difference(_utcDay(date)).inDays;

  /// Days of this Ramadan so far with any worship logged.
  int get activeDays => !isRamadan
      ? 0
      : month.dates.take(hijri.day).where(WorshipLog.hasActivity).length;

  static DateTime _utcDay(DateTime date) =>
      DateTime.utc(date.year, date.month, date.day);
}

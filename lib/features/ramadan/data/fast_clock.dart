import '../../../core/services/prayer_service_enhanced.dart';

/// The fasting day at one moment: what is being waited for, and how far along
/// the wait is.
class FastClock {
  const FastClock._({
    required this.fasting,
    required this.from,
    required this.until,
    required this.now,
  });

  /// [today] and [tomorrow] are the prayer times around [now].
  factory FastClock.at(
    DateTime now, {
    required DailyPrayerTimes yesterday,
    required DailyPrayerTimes today,
    required DailyPrayerTimes tomorrow,
  }) {
    final fajr = today.fajr.time;
    final maghrib = today.maghrib.time;
    final (fasting, from, until) = now.isBefore(fajr)
        ? (false, yesterday.maghrib.time, fajr)
        : now.isBefore(maghrib)
        ? (true, fajr, maghrib)
        : (false, maghrib, tomorrow.fajr.time);
    return FastClock._(fasting: fasting, from: from, until: until, now: now);
  }

  /// Printed timetables stop eating a little before Fajr as a precaution. The
  /// fast itself starts at Fajr.
  static const precaution = Duration(minutes: 10);

  static DateTime imsak(DailyPrayerTimes day) =>
      day.fajr.time.subtract(precaution);

  /// Between Fajr and Maghrib.
  final bool fasting;
  final DateTime from;
  final DateTime until;
  final DateTime now;

  /// When the last third of the night starts, if it is night.
  DateTime? get lastThird =>
      fasting ? null : until.subtract(until.difference(from) ~/ 3);

  Duration get left => until.difference(now);

  double get progress =>
      (now.difference(from).inSeconds / until.difference(from).inSeconds).clamp(
        0,
        1,
      );
}

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tamanina/core/services/prayer_service_enhanced.dart';
import 'package:tamanina/features/statistics/data/prayer_check_in.dart';
import 'package:tamanina/features/statistics/data/streak.dart';
import 'package:tamanina/features/statistics/data/worship_activity.dart';

DailyPrayerTimes _day(DateTime date) {
  PrayerTimeData at(String name, int hour, [int minute = 0]) => PrayerTimeData(
    name: name,
    nameArabic: name,
    time: DateTime(date.year, date.month, date.day, hour, minute),
  );
  return DailyPrayerTimes(
    fajr: at('Fajr', 5),
    sunrise: at('Sunrise', 6, 30),
    dhuhr: at('Dhuhr', 12),
    asr: at('Asr', 15),
    maghrib: at('Maghrib', 17),
    isha: at('Isha', 18, 30),
    date: date,
    hijriDate: '',
    gregorianDate: '',
    cityName: '',
    countryName: '',
    latitude: 0,
    longitude: 0,
  );
}

class _Prayers extends Fake implements PrayerServiceEnhanced {
  _Prayers(this.today);

  final DateTime today;

  @override
  Future<DailyPrayerTimes?> getTodayPrayerTimes() async => _day(today);

  @override
  Future<DailyPrayerTimes?> getPrayerTimes(DateTime date) async => _day(date);
}

void main() {
  late Directory storage;
  final today = DateTime(2026, 12, 11);
  DateTime back(int days) => DateTime(2026, 12, 11 - days);
  Future<void> active(Iterable<int> days) => WorshipLog.box.putAll({
    for (final day in days)
      'activity_quran_${back(day).toIso8601String().split('T').first}': 1,
  });

  setUpAll(() async {
    storage = await Directory.systemTemp.createTemp('tamanina-streak');
    Hive.init(storage.path);
    await Hive.openBox('statistics');
  });
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await WorshipLog.box.clear();
  });
  tearDownAll(() async {
    await Hive.close();
    await storage.delete(recursive: true);
  });

  test('an excused day neither breaks a streak nor lengthens it', () async {
    await active([0, 3, 4]);
    expect(Streak.read(today).length, 1);
    await WorshipLog.setExcused(back(1), true);
    await WorshipLog.setExcused(back(2), true);
    final streak = Streak.read(today);
    expect(streak.length, 3);
    expect(streak.longest, 3);
    expect(streak.stateOf(back(1)), StreakDay.excused);
    await WorshipLog.setExcused(back(1), false);
    expect(Streak.read(today).length, 1);
  });

  test('a streak knows its record and its last safe day', () async {
    await active([1, 2, 20, 21, 22, 23, 24]);
    var streak = Streak.read(today);
    expect((streak.length, streak.longest, streak.todayDone), (2, 5, false));
    expect(streak.aliveUntil, today);
    expect((streak.previousMilestone, streak.nextMilestone), (0, 3));

    await active([0]);
    await WorshipLog.setExcused(back(-1), true);
    streak = Streak.read(today);
    expect(streak.atMilestone, isTrue);
    expect(streak.nextMilestone, 7);
    expect(streak.aliveUntil, back(-2));
  });

  test('milestones continue after the first year', () async {
    await active([for (var day = 0; day < 412; day++) day]);
    final streak = Streak.read(today);
    expect(streak.length, 412);
    expect((streak.previousMilestone, streak.nextMilestone), (400, 500));
    expect(streak.progress, closeTo(.12, .001));
  });

  test('the week starts on the first day of the locale', () {
    final streak = Streak.read(today); // a Friday
    expect(streak.week(6).first, back(6));
    expect(streak.week(0).first, back(5));
    expect(streak.stateOf(streak.week(0).last), StreakDay.future);
  });

  test('Arabic counts days in the right form', () {
    expect([1, 2, 3, 10, 11, 99, 100, 103, 111].map(arabicDayUnit), [
      'يوم', 'يومان', 'أيام', 'أيام', 'يومًا', 'يومًا', 'يوم', 'أيام', 'يومًا',
    ]);
    expect(daysLabel(2, '2', arabic: true), 'يومان');
    expect(daysLabel(1, '1', arabic: false), '1 day');
  });

  test('how a prayer was prayed is kept beside the completed list', () async {
    await WorshipLog.setPrayerStatus('Fajr', today, PrayerStatus.congregation);
    await WorshipLog.setPrayerStatus('Asr', today, PrayerStatus.alone);
    expect(WorshipLog.prayerCompleted('Fajr', today), isTrue);
    expect(WorshipLog.count(WorshipActivity.prayer, today), 2);
    expect(WorshipLog.congregationCount(today), 1);
    await WorshipLog.setPrayerStatus('Fajr', today, PrayerStatus.alone);
    expect(WorshipLog.count(WorshipActivity.prayer, today), 2);
    await WorshipLog.setPrayerCompleted('Fajr', today, false);
    expect(WorshipLog.prayerStatus('Fajr', today), isNull);
    expect(WorshipLog.prayerStatus('Asr', today), PrayerStatus.alone);
  });

  test('the question follows the latest prayer, once it can be prayed', () {
    PrayerCheckIn? at(int hour, [int minute = 0]) => PrayerCheckIn.find(
      now: DateTime(2026, 12, 11, hour, minute),
      today: _day(today),
      yesterday: _day(back(1)),
    );
    expect(at(12, 10), isNull);
    expect(at(12, 20)!.prayer.name, 'Dhuhr');
    final fajr = at(9)!;
    expect((fajr.prayer.name, fajr.inTime(DateTime(2026, 12, 11, 9))), (
      'Fajr',
      false,
    ));
    // After midnight, Isha belongs to the day before.
    final isha = at(1)!;
    expect((isha.prayer.name, isha.date), ('Isha', back(1)));
    expect(isha.inTime(DateTime(2026, 12, 11, 1)), isTrue);
  });

  test('an answered, excused or closed question does not return', () async {
    final service = _Prayers(today);
    final now = DateTime(2026, 12, 11, 13);
    Future<PrayerCheckIn?> due(DateTime now) =>
        PrayerCheckIn.due(service, now: now);

    final first = (await due(now))!;
    await first.markAsked();
    expect(await due(now), isNull);

    await first.markAsked(askAgain: true, now: now);
    expect(await due(now.add(const Duration(minutes: 20))), isNull);
    expect(await due(now.add(const Duration(minutes: 31))), isNotNull);

    await WorshipLog.setPrayerStatus('Dhuhr', today, PrayerStatus.alone);
    expect(await due(now.add(const Duration(minutes: 31))), isNull);
    expect((await due(DateTime(2026, 12, 11, 16)))!.prayer.name, 'Asr');

    await WorshipLog.setExcused(today, true);
    expect(await due(DateTime(2026, 12, 11, 16)), isNull);
    await WorshipLog.setExcused(today, false);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(PrayerCheckIn.enabledKey, false);
    expect(await due(DateTime(2026, 12, 11, 16)), isNull);
  });
}

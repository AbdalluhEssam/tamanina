import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tamanina/core/calendar/hijri_day.dart';
import 'package:tamanina/core/services/prayer_service_enhanced.dart';
import 'package:tamanina/features/khatma/data/khatma_plan.dart';
import 'package:tamanina/features/ramadan/data/fast_clock.dart';
import 'package:tamanina/features/ramadan/data/fasting_log.dart';
import 'package:tamanina/features/ramadan/data/ramadan_deeds.dart';
import 'package:tamanina/features/ramadan/data/ramadan_period.dart';
import 'package:tamanina/features/ramadan/data/ramadan_reminders.dart';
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

void main() {
  late Directory storage;
  final ramadan = RamadanMonth(1448);

  setUpAll(() async {
    storage = await Directory.systemTemp.createTemp('tamanina-ramadan');
    Hive.init(storage.path);
    await Hive.openBox('statistics');
  });
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    HijriDay.shift.value = 0;
    await WorshipLog.box.clear();
  });
  tearDownAll(() async {
    await Hive.close();
    await storage.delete(recursive: true);
  });

  group('the Hijri calendar', () {
    test('matches known Umm al-Qura dates', () {
      expect(HijriDay.of(DateTime(2026, 2, 18)), const HijriDay(1447, 9, 1));
      expect(HijriDay.of(DateTime(2025, 3, 1)), const HijriDay(1446, 9, 1));
      expect(HijriDay.startOf(1448, 9), DateTime(2027, 2, 8));
      expect(
        HijriDay.of(DateTime(2026, 2, 18)).label(arabic: true),
        '1 رمضان 1447',
      );
    });

    test('a correction moves every date and the start of the month', () async {
      final start = HijriDay.startOf(1448, 9);
      await HijriDay.saveShift(-1);
      expect(
        HijriDay.startOf(1448, 9),
        DateTime(start.year, start.month, start.day + 1),
      );
      expect(HijriDay.of(start).month, 8);
      expect(
        HijriDay.of(DateTime(start.year, start.month, start.day + 1)),
        const HijriDay(1448, 9, 1),
      );
      final preferences = await SharedPreferences.getInstance();
      HijriDay.shift.value = 0;
      HijriDay.restore(preferences);
      expect(HijriDay.shift.value, -1);
    });
  });

  test('the period knows the month it is in, before it and after it', () {
    final before = RamadanPeriod(ramadan.dateOf(0));
    expect((before.isRamadan, before.daysUntilStart), (false, 1));
    expect(before.latest.year, 1447);
    final last = RamadanPeriod(ramadan.dateOf(ramadan.length));
    expect((last.isRamadan, last.hijri.day), (true, ramadan.length));
    final eid = RamadanPeriod(ramadan.dateOf(ramadan.length + 1));
    expect(
      (eid.isShawwal, eid.latest.year, eid.month.year),
      (true, 1448, 1449),
    );
  });

  group('the fasting clock', () {
    FastClock at(int day, int hour, [int minute = 0]) => FastClock.at(
      DateTime(2027, 2, day, hour, minute),
      yesterday: _day(DateTime(2027, 2, day - 1)),
      today: _day(DateTime(2027, 2, day)),
      tomorrow: _day(DateTime(2027, 2, day + 1)),
    );

    test('waits for Maghrib by day and for Fajr by night', () {
      final noon = at(10, 11);
      expect((noon.fasting, noon.left), (true, const Duration(hours: 6)));
      expect(noon.progress, .5);
      expect(noon.lastThird, isNull);

      final evening = at(10, 17);
      expect(evening.fasting, isFalse);
      expect(evening.until, DateTime(2027, 2, 11, 5));

      final late = at(11, 2);
      expect((late.fasting, late.left), (false, const Duration(hours: 3)));
      expect(late.from, DateTime(2027, 2, 10, 17));
      // Twelve hours of night, so the last third starts at one.
      expect(late.lastThird, DateTime(2027, 2, 11, 1));
      expect(at(10, 5).fasting, isTrue);
    });

    test('imsak is ten minutes before Fajr', () {
      expect(
        FastClock.imsak(_day(DateTime(2027, 2, 10))),
        DateTime(2027, 2, 10, 4, 50),
      );
    });
  });

  group('fasts', () {
    test('missed days are owed until they are made up', () async {
      await FastingLog.setPrevious(2);
      await FastingLog.setStatus(ramadan.dateOf(1), FastStatus.fasted);
      await FastingLog.setStatus(ramadan.dateOf(2), FastStatus.toMakeUp);
      expect(FastingLog.owed, 3);
      expect(WorshipLog.hasActivity(ramadan.dateOf(1)), isTrue);
      expect(WorshipLog.hasActivity(ramadan.dateOf(2)), isFalse);

      final later = DateTime(2027, 5, 3);
      await FastingLog.setMadeUp(later, true);
      await FastingLog.setMadeUp(later, true);
      expect(FastingLog.owed, 2);
      await FastingLog.setMadeUp(later, false);
      expect(FastingLog.owed, 3);

      await FastingLog.setStatus(ramadan.dateOf(2), FastStatus.fasted);
      expect(FastingLog.owed, 2);
      expect(FastingLog.count(ramadan.dates, FastStatus.fasted), 2);
    });

    test('Eid and days made up are not among the six of Shawwal', () async {
      final eid = ramadan.dateOf(ramadan.length + 1);
      DateTime day(int offset) =>
          DateTime(eid.year, eid.month, eid.day + offset);
      await FastingLog.setPrevious(1);
      await FastingLog.setStatus(eid, FastStatus.fasted);
      await FastingLog.setMadeUp(day(1), true);
      for (var i = 2; i <= 9; i++) {
        await FastingLog.setStatus(day(i), FastStatus.fasted);
      }
      expect(FastingLog.shawwalFasts(ramadan), 6);
      await FastingLog.setStatus(day(9), null);
      await FastingLog.setStatus(day(8), null);
      await FastingLog.setStatus(day(7), null);
      expect(FastingLog.shawwalFasts(ramadan), 5);
    });
  });

  test(
    'the checklist follows the logs and keeps what the user ticks',
    () async {
      final date = ramadan.dateOf(4);
      expect(RamadanDeed.values.any((deed) => deed.isDone(date)), isFalse);
      await FastingLog.setStatus(date, FastStatus.fasted);
      for (final prayer in ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha']) {
        expect(RamadanDeed.prayers.isDone(date), isFalse);
        await WorshipLog.setPrayerCompleted(prayer, date, true);
      }
      await RamadanDeed.charity.tick(date, done: true);
      expect(RamadanDeed.values.where((deed) => deed.isDone(date)), [
        RamadanDeed.fasting,
        RamadanDeed.prayers,
        RamadanDeed.charity,
      ]);
      await RamadanDeed.charity.tick(date, done: false);
      expect(RamadanDeed.charity.isDone(date), isFalse);
    },
  );

  group('the khatma', () {
    final start = DateTime(2027, 2, 8);
    DateTime day(int number) => DateTime(2027, 2, 7 + number);
    KhatmaPlan plan({int days = 30, int times = 1}) =>
        KhatmaPlan(start: start, days: days, times: times);

    test('a reader who keeps up finishes on the last day', () {
      for (final (days, times) in [(30, 1), (29, 2), (60, 1), (7, 3)]) {
        var current = plan(days: days, times: times);
        for (var number = 1; number <= days; number++) {
          expect(current.isFinished, isFalse, reason: '$days days, $number');
          current = current.reach(current.portion(day(number)).to, day(number));
        }
        expect(current.isFinished, isTrue);
        expect(current.done, 604 * times);
      }
    });

    test('missed days are spread over the days left', () {
      final first = plan().portion(day(1));
      expect((first.from, first.to), (1, 21));
      final read = plan().reach(21, day(1));
      // Days two to ten were missed, so 583 pages are left for 20 days.
      final eleventh = read.portion(day(11));
      expect((eleventh.from, eleventh.to), (22, 51));
      // After the last day everything left is due.
      expect(read.portion(day(40)).to, 604);
    });

    test('reading during a day does not move its goal', () {
      final read = plan().reach(5, day(1));
      expect(read.portion(day(1)), (from: 1, to: 21));
      expect(read.isPortionDone(day(1)), isFalse);
      expect(read.readOn(day(1)), 5);
      expect(read.reach(21, day(1)).isPortionDone(day(1)), isTrue);
    });

    test('a second reading starts again at the first page', () {
      final read = plan(times: 2).reach(604, day(3));
      expect((read.round, read.nextPage), (2, 1));
      expect(read.reach(700, day(4)).nextPage, 97);
    });

    test('correcting the place backwards also corrects earlier days', () {
      final read = plan().reach(80, day(3)).reach(40, day(4));
      expect(read.done, 40);
      expect(read.portion(day(5)).from, 41);
    });

    test('only the next page read in the Mushaf moves it on', () async {
      await plan().save();
      await KhatmaPlan.pageRead(5, day(1));
      expect(KhatmaPlan.saved()!.done, 0);
      await KhatmaPlan.pageRead(1, day(1));
      await KhatmaPlan.pageRead(2, day(1));
      await KhatmaPlan.pageRead(2, day(1));
      expect(KhatmaPlan.saved()!.done, 2);
      expect(RamadanDeed.quran.isDone(day(1)), isFalse);
      await KhatmaPlan.saved()!.reach(21, day(1)).save();
      expect(RamadanDeed.quran.isDone(day(1)), isTrue);
      await KhatmaPlan.discard();
      expect(KhatmaPlan.saved(), isNull);
    });
  });

  test('reminders are off by default and only fall in Ramadan', () async {
    final preferences = await SharedPreferences.getInstance();
    expect(RamadanReminder.suhoor.minutes(preferences), 0);
    await RamadanReminder.suhoor.save(preferences, 45);
    final minutes = RamadanReminder.suhoor.minutes(preferences);
    final first = _day(ramadan.dateOf(1));
    expect(
      RamadanReminder.suhoor.at(first, minutes),
      first.fajr.time.subtract(const Duration(minutes: 45)),
    );
    expect(RamadanReminder.iftar.at(first, 0), isNull);
    expect(RamadanReminder.suhoor.at(_day(ramadan.dateOf(0)), 45), isNull);
    expect(
      RamadanReminder.suhoor.at(_day(ramadan.dateOf(ramadan.length + 1)), 45),
      isNull,
    );
  });
}

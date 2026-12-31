import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:tamanina/features/ramadan/data/ramadan_period.dart';
import 'package:tamanina/features/statistics/data/worship_activity.dart';

void main() {
  late Directory storage;

  setUpAll(() async {
    storage = await Directory.systemTemp.createTemp('tamanina-worship');
    Hive.init(storage.path);
    await Hive.openBox('statistics');
  });
  setUp(() => WorshipLog.box.clear());
  tearDownAll(() async {
    await Hive.close();
    await storage.delete(recursive: true);
  });

  test(
    'streaks count consecutive activity dates without inventing a day',
    () async {
      final today = DateTime(2026, 12, 11);
      expect(WorshipLog.currentStreak(date: today), 0);
      await WorshipLog.box.putAll({
        'activity_hifz_2026-12-10': 2,
        'activity_adhkar_2026-12-09': 1,
        'activity_hifz_2026-12-08': 1,
      });
      expect(WorshipLog.currentStreak(date: today), 3);
      expect(
        WorshipLog.currentStreak(date: today, activity: WorshipActivity.hifz),
        1,
      );
      expect(WorshipLog.currentStreak(date: DateTime(2026, 12, 12)), 0);
      expect(WorshipLog.total(WorshipActivity.hifz), 3);
    },
  );

  test(
    'Ramadan rolls over each Hijri year and counts distinct active days',
    () async {
      final calendar = HijriCalendar.fromDate(DateTime(2026, 12, 11));
      final start = calendar.hijriToGregorian(1448, 9, 1);
      DateTime day(int offset) =>
          DateTime(start.year, start.month, start.day + offset);
      String key(DateTime date) => date.toIso8601String().split('T').first;

      final before = RamadanPeriod(day(-2));
      expect(before.isRamadan, isFalse);
      expect(before.daysUntilStart, 2);

      await WorshipLog.box.putAll({
        'activity_quran_${key(day(-1))}': 1,
        'activity_hifz_${key(day(0))}': 1,
        'activity_adhkar_${key(day(0))}': 2,
        'activity_prayer_${key(day(2))}': 1,
        'activity_hifz_${key(day(4))}': 1,
      });
      final third = RamadanPeriod(day(2));
      expect(third.isRamadan, isTrue);
      expect(third.activeDays, 2);
      expect(RamadanPeriod(day(third.daysInMonth)).year, 1449);
    },
  );
}

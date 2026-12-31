import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tamanina/core/content/hadith_library.dart';
import 'package:tamanina/core/services/prayer_service_enhanced.dart';
import 'package:tamanina/features/khatma/data/khatma_plan.dart';
import 'package:tamanina/features/khatma/ui/screens/khatma_screen.dart';
import 'package:tamanina/features/ramadan/data/fasting_log.dart';
import 'package:tamanina/features/ramadan/data/ramadan_deeds.dart';
import 'package:tamanina/features/ramadan/data/ramadan_period.dart';
import 'package:tamanina/features/ramadan/ui/screens/imsakiya_screen.dart';
import 'package:tamanina/features/ramadan/ui/screens/ramadan_reading_screen.dart';
import 'package:tamanina/features/ramadan/ui/screens/ramadan_screen.dart';
import 'package:tamanina/features/ramadan/ui/widgets/ramadan_settings_sheet.dart';
import 'package:tamanina/features/statistics/data/worship_activity.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'preview.dart';

void main() {
  final month = RamadanMonth(1448);
  late Directory storage;

  setUpAll(() async {
    await loadAppFonts();
    SharedPreferences.setMockInitialValues({});
    tz_data.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
    DateFormat.useNativeDigitsByDefaultFor('ar', false);
    storage = await Directory.systemTemp.createTemp('ramadan-preview');
    Hive.init(storage.path);
    await Hive.openBox('statistics');
    await HadithLibrary.load();
  });
  tearDownAll(() async {
    await Hive.close();
    await storage.delete(recursive: true);
  });

  Future<void> fill(WidgetTester tester, int day) => tester.runAsync(() async {
    await WorshipLog.box.clear();
    for (var d = 1; d < day; d++) {
      await FastingLog.setStatus(
        month.dateOf(d),
        d == 6 ? FastStatus.toMakeUp : FastStatus.fasted,
      );
    }
    await FastingLog.setPrevious(2);
    if (day > 0) {
      await RamadanDeed.taraweeh.tick(month.dateOf(day), done: true);
      await RamadanDeed.taraweeh.tick(month.dateOf(20), done: true);
      await KhatmaPlan(
        start: month.start,
        days: month.length,
      ).reach(day * 20 - 9, month.dateOf(day)).save();
    }
  });

  DateTime at(int day, int hour, [int minute = 0]) {
    final date = month.dateOf(day);
    return DateTime(date.year, date.month, date.day, hour, minute);
  }

  for (final (name, now, language, dark, height) in [
    ('during_ar_dark', at(12, 15, 20), 'ar', true, 2300.0),
    ('lastten_ar_light', at(22, 21, 5), 'ar', false, 2900.0),
    ('during_en_light', at(12, 3, 20), 'en', false, 2300.0),
    ('before_ar_dark', DateTime(2026, 12, 31, 12), 'ar', true, 1300.0),
    ('shawwal_ar_light', at(33, 12), 'ar', false, 1300.0),
  ]) {
    testWidgets('ramadan $name', (tester) async {
      final period = RamadanPeriod(now);
      await fill(tester, period.isRamadan ? period.hijri.day : 0);
      await capture(
        tester,
        'ramadan_$name',
        language: language,
        dark: dark,
        size: Size(390, height),
        RamadanScreen(now: () => now, prayers: PrayerServiceEnhanced()),
      );
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('imsakiya', (tester) async {
    await capture(
      tester,
      'imsakiya',
      dark: false,
      size: const Size(390, 1150),
      ImsakiyaScreen(
        month: month,
        today: month.dateOf(12),
        prayers: PrayerServiceEnhanced(),
      ),
    );
  });

  testWidgets('khatma setup', (tester) async {
    await fill(tester, 0);
    await capture(
      tester,
      'khatma_setup',
      KhatmaScreen(now: () => DateTime(2026, 12, 31)),
    );
  });

  testWidgets('khatma progress', (tester) async {
    await fill(tester, 12);
    await capture(
      tester,
      'khatma_progress',
      dark: false,
      KhatmaScreen(now: () => at(12, 12)),
    );
  });

  testWidgets('reading', (tester) async {
    await capture(tester, 'ramadan_reading', const RamadanReadingScreen());
  });

  testWidgets('settings', (tester) async {
    await capture(
      tester,
      'ramadan_settings',
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => showRamadanSettings(context),
            child: const Text('open'),
          ),
        ),
      ),
      before: () => tester.tap(find.text('open')),
    );
  });
}

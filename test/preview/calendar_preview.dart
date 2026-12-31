import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tamanina/core/calendar/hijri_day.dart';
import 'package:tamanina/core/content/hadith_library.dart';
import 'package:tamanina/features/calendar/ui/screens/hijri_calendar_screen.dart';
import 'package:tamanina/features/ramadan/data/fasting_log.dart';

import 'preview.dart';

void main() {
  late Directory storage;

  setUpAll(() async {
    await loadAppFonts();
    SharedPreferences.setMockInitialValues({'fast_reminder_week': true});
    DateFormat.useNativeDigitsByDefaultFor('ar', false);
    storage = await Directory.systemTemp.createTemp('calendar-preview');
    Hive.init(storage.path);
    await Hive.openBox('statistics');
    await HadithLibrary.load();
    for (final day in [3, 7, 13]) {
      await FastingLog.setStatus(
        HijriMonth(1448, 7).dateOf(day),
        FastStatus.fasted,
      );
    }
  });
  tearDownAll(() async {
    await Hive.close();
    await storage.delete(recursive: true);
  });

  DateTime hijri(int month, int day) => HijriMonth(1448, month).dateOf(day);
  for (final (name, today, language, dark) in [
    ('today_ar_dark', DateTime(2026, 12, 31), 'ar', true),
    ('white_ar_light', hijri(7, 14), 'ar', false),
    ('shaban_en_light', hijri(8, 4), 'en', false),
    ('arafah_ar_dark', hijri(12, 9), 'ar', true),
    ('eid_en_dark', hijri(12, 10), 'en', true),
  ]) {
    testWidgets(name, (tester) async {
      await capture(
        tester,
        'calendar_$name',
        language: language,
        dark: dark,
        size: const Size(390, 1750),
        HijriCalendarScreen(now: () => today),
      );
    });
  }
}

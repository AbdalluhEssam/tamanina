import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tamanina/core/services/prayer_service_enhanced.dart';
import 'package:tamanina/features/statistics/data/prayer_check_in.dart';
import 'package:tamanina/features/statistics/data/streak.dart';
import 'package:tamanina/features/statistics/data/worship_activity.dart';
import 'package:tamanina/features/statistics/ui/screens/streak_screen.dart';
import 'package:tamanina/features/statistics/ui/widgets/prayer_check_in_sheet.dart';
import 'package:tamanina/features/statistics/ui/widgets/streak_share.dart';

import 'preview.dart';

void main() {
  setUpAll(() async {
    await loadAppFonts();
    SharedPreferences.setMockInitialValues({});
    Hive.init((await Directory.systemTemp.createTemp('streak')).path);
    await Hive.openBox('statistics');
    final now = DateTime.now();
    for (var i = 0; i < 96; i++) {
      final key = DateTime(now.year, now.month, now.day - i)
          .toIso8601String()
          .split('T')
          .first;
      if (i != 0) await WorshipLog.box.put('activity_adhkar_$key', 1);
    }
  });

  final checkIn = PrayerCheckIn(
    prayer: PrayerTimeData(
      name: 'Fajr',
      nameArabic: 'الفجر',
      time: DateTime.now().subtract(const Duration(hours: 1)),
    ),
    date: WorshipLog.day(DateTime.now()),
  );
  Widget opener(void Function(BuildContext) open) => Builder(
    builder: (context) => Scaffold(
      body: Center(
        child: TextButton(
          onPressed: () => open(context),
          child: const Text('open'),
        ),
      ),
    ),
  );

  for (final (language, dark) in [('ar', true), ('ar', false), ('en', true)]) {
    final suffix = '${language}_${dark ? 'dark' : 'light'}';
    testWidgets('screen $suffix', (tester) async {
      await capture(
        tester,
        'streak_$suffix',
        language: language,
        dark: dark,
        size: const Size(390, 1500),
        const StreakScreen(),
      );
    });
    testWidgets('ask $suffix', (tester) async {
      await capture(
        tester,
        'checkin_$suffix',
        language: language,
        dark: dark,
        opener((context) => showPrayerCheckIn(context, checkIn)),
        before: () => tester.tap(find.text('open')),
      );
    });
  }
  testWidgets('answered', (tester) async {
    await capture(
      tester,
      'checkin_done',
      opener((context) => showPrayerCheckIn(context, checkIn)),
      before: () async {
        await tester.tap(find.text('open'));
        for (var i = 0; i < 6; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 60)),
          );
          await tester.pump(const Duration(milliseconds: 200));
        }
        await tester.runAsync(() async {
          await tester.tap(find.text('في جماعة'));
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await tester.pump();
      },
    );
  });
  testWidgets('share', (tester) async {
    await capture(
      tester,
      'streak_share',
      opener((context) => shareStreak(context, Streak.read())),
      before: () => tester.tap(find.text('open')),
    );
  });
}

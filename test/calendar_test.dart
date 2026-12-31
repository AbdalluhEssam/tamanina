import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tamanina/core/calendar/hijri_day.dart';
import 'package:tamanina/core/content/hadith_library.dart';
import 'package:tamanina/features/calendar/data/fast_reminder.dart';
import 'package:tamanina/features/calendar/data/occasion.dart';
import 'package:tamanina/features/calendar/ui/screens/hijri_calendar_screen.dart';
import 'package:tamanina/features/ramadan/data/fasting_log.dart';
import 'package:tamanina/features/statistics/data/worship_activity.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory storage;

  setUpAll(() async {
    await initializeDateFormatting();
    storage = await Directory.systemTemp.createTemp('tamanina-calendar');
    Hive.init(storage.path);
    await Hive.openBox('statistics');
  });
  setUp(() async {
    rootBundle.clear();
    SharedPreferences.setMockInitialValues({});
    HijriDay.shift.value = 0;
    await WorshipLog.box.clear();
  });
  tearDownAll(() async {
    await Hive.close();
    await storage.delete(recursive: true);
  });

  DateTime hijri(int month, int day) => HijriMonth(1448, month).dateOf(day);
  List<Occasion> season(int month, int day) => [
    for (final occasion in Occasion.on(hijri(month, day)))
      if (occasion != Occasion.monday && occasion != Occasion.thursday)
        occasion,
  ];

  group('occasions', () {
    test('fall on their days', () {
      expect(season(1, 9), [Occasion.tasua]);
      expect(season(1, 10), [Occasion.ashura]);
      expect(season(1, 11), isEmpty);
      expect(season(9, 20), [Occasion.ramadan]);
      expect(season(9, 21), [Occasion.lastTen]);
      expect(season(10, 1), [Occasion.eidFitr]);
      expect(season(12, 8), [Occasion.tenDays]);
      expect(season(12, 9), [Occasion.arafah]);
      expect(season(12, 10), [Occasion.eidAdha]);
      expect(season(7, 12), isEmpty);
      for (final day in [13, 14, 15]) {
        expect(season(7, day), [Occasion.whiteDay]);
      }
      expect(season(7, 16), isEmpty);
    });

    test('no day is both recommended and forbidden or owed', () {
      for (var month = 1; month <= 12; month++) {
        for (final date in HijriMonth(1448, month).dates) {
          final rulings = {for (final it in Occasion.on(date)) it.ruling};
          expect(rulings.length, lessThanOrEqualTo(1), reason: '$date');
        }
      }
      // The thirteenth of Dhul Hijjah is a day of Tashreeq, not a white day.
      expect(Occasion.on(hijri(12, 13)), [Occasion.tashreeq]);
      expect(season(12, 14), [Occasion.whiteDay]);
    });

    test('follow the correction the user made', () {
      final ashura = hijri(1, 10);
      HijriDay.shift.value = -1;
      expect(Occasion.on(ashura).first, Occasion.tasua);
    });

    test('are listed for the coming year, nearest first', () {
      for (final from in [hijri(1, 11), hijri(9, 1), hijri(12, 10)]) {
        final list = Occasion.upcoming(from);
        expect(list, hasLength(6));
        expect(list.first.$2.isBefore(from), isFalse);
        for (var i = 1; i < list.length; i++) {
          expect(list[i].$2.isBefore(list[i - 1].$2), isFalse);
        }
        for (final (occasion, date) in list) {
          expect(Occasion.on(date), contains(occasion));
        }
      }
      expect(Occasion.upcoming(hijri(9, 1)).first.$1, Occasion.ramadan);
    });

    test('name a bundled narration that is not weak', () async {
      final library = await HadithLibrary.load();
      for (final id in {
        for (final occasion in Occasion.values) ...occasion.hadith,
        for (var month = 1; month <= 12; month++) ?Occasion.monthHadith(month),
      }) {
        final reference = library[id]?.reference(arabic: true);
        expect(reference, isNotNull, reason: id);
        expect(reference, isNot(contains('ضعيف')), reason: id);
      }
    });
  });

  group('fast reminders', () {
    test('are off until asked for, and name only what was chosen', () async {
      final preferences = await SharedPreferences.getInstance();
      final white = hijri(7, 13);
      expect(FastReminder.wanted(preferences, white), isEmpty);
      await FastReminder.whiteDays.save(preferences, on: true);
      expect(FastReminder.wanted(preferences, white), [Occasion.whiteDay]);
      expect(FastReminder.wanted(preferences, hijri(1, 10)), isEmpty);
      await FastReminder.greatDays.save(preferences, on: true);
      expect(FastReminder.wanted(preferences, hijri(1, 10)), [Occasion.ashura]);
    });

    test('never ask for a fast in Ramadan or on a day of Eid', () async {
      final preferences = await SharedPreferences.getInstance();
      for (final reminder in FastReminder.values) {
        await reminder.save(preferences, on: true);
      }
      for (final date in [
        ...HijriMonth(1448, 9).dates,
        hijri(10, 1),
        for (var day = 10; day <= 13; day++) hijri(12, day),
      ]) {
        expect(FastReminder.wanted(preferences, date), isEmpty);
      }
    });

    test('say which day it is', () {
      expect(
        FastReminder.body(hijri(7, 13), const [
          Occasion.whiteDay,
          Occasion.monday,
        ], arabic: true),
        'غدًا 13 رجب: الأيام البيض، الإثنين. انوِ صيامه وتسحّر.',
      );
    });
  });

  group('screen', () {
    Future<void> open(WidgetTester tester, DateTime today) async {
      tester.view
        ..physicalSize = const Size(400, 2600)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.runAsync(HadithLibrary.load);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: HijriCalendarScreen(now: () => today),
        ),
      );
      await tester.pump();
    }

    testWidgets('logs a fast and takes it back', (tester) async {
      final today = hijri(7, 14);
      await open(tester, today);
      expect(find.text('الأيام البيض'), findsOneWidget);
      await tester.runAsync(() async {
        await tester.tap(find.text('سجّل صيام هذا اليوم'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();
      expect(FastingLog.status(today), FastStatus.fasted);
      await tester.runAsync(() async {
        await tester.tap(find.text('سُجّل صيام هذا اليوم'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();
      expect(FastingLog.status(today), isNull);
    });

    testWidgets('leafs through months and opens an occasion', (tester) async {
      await open(tester, hijri(7, 1));
      await tester.tap(find.byTooltip('الشهر التالي'));
      await tester.pump();
      expect(find.text('شعبان 1448'), findsOneWidget);
      expect(find.text('في شهر شعبان'), findsOneWidget);
      await tester.tap(find.byTooltip('الشهر السابق'));
      await tester.tap(find.byTooltip('الشهر السابق'));
      await tester.pump();
      expect(find.text('جمادى الآخرة 1448'), findsOneWidget);

      await tester.tap(find.text('عيد الأضحى'));
      await tester.pumpAndSettle();
      expect(find.text('ذو الحجة 1448'), findsOneWidget);
      expect(find.text('لا صيام فيه.'), findsOneWidget);
      expect(find.text('سجّل صيام هذا اليوم'), findsNothing);
    });

    testWidgets('a day that has not come cannot be logged', (tester) async {
      await open(tester, hijri(7, 1));
      await tester.tap(find.bySemanticsLabel(RegExp('^28 رجب')));
      await tester.pump();
      expect(find.text('سجّل صيام هذا اليوم'), findsNothing);
    });
  });
}

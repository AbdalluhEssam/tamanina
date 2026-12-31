import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tamanina/core/content/hadith_library.dart';
import 'package:tamanina/core/services/service_locator.dart';
import 'package:tamanina/features/adhkar/adhkar.dart';

final _library = HadithLibrary.parse(
  File(HadithLibrary.asset).readAsStringSync(),
);

List<AdhkarModel> _read(AdhkarCategory category) => [
  for (final json
      in jsonDecode(File(category.asset).readAsStringSync()) as List)
    AdhkarModel.fromJson(json as Map<String, dynamic>),
];

/// The letters of a text on their own: no vowels, punctuation or blessings,
/// and the hamza spellings that differ between editions made one.
String _letters(String text) => text
    .replaceAll(RegExp('[\u0610-\u061a\u064b-\u065f\u0670\u06d6-\u06ed]'), '')
    .replaceAll(RegExp('[ـ\u200c-\u200f\ufeff]'), '')
    .replaceAll(RegExp('[أإآٱ]'), 'ا')
    .replaceAll('ى', 'ي')
    .replaceAll(RegExp('[^\u0621-\u064a]+'), ' ')
    .replaceAll('السموات', 'السماوات')
    .replaceAll('نحيي', 'نحيا')
    .replaceAll(RegExp(' صلي الله عليه وسلم(?= )'), '')
    .trim();

void main() {
  group('collections', () {
    for (final category in AdhkarCategory.values) {
      test('${category.name} is complete', () {
        final entries = _read(category);
        expect(entries, isNotEmpty);
        expect({
          for (final entry in entries) entry.id,
        }, hasLength(entries.length));
        for (final entry in entries) {
          final where = '${category.name} ${entry.id}';
          expect(entry.arabicText.trim(), isNotEmpty, reason: where);
          expect(entry.count, greaterThan(0), reason: where);
          expect(
            entry.hadith.isNotEmpty || entry.verses != null,
            isTrue,
            reason: '$where has no source',
          );
          for (final id in entry.hadith) {
            final narration = _library[id];
            expect(narration, isNotNull, reason: '$where: narration $id');
            expect(narration!.sourceAr, isNotEmpty, reason: '$where: $id');
            expect(narration.gradeAr, isNotEmpty, reason: '$where: $id');
            expect(narration.gradeAr, isNot(contains('ضعيف')), reason: where);
          }
          expect(
            entry.translation.isNotEmpty || entry.verses != null,
            isTrue,
            reason: '$where has no English',
          );
        }
      });

      test('${category.name} says what its sources say', () {
        for (final entry in _read(category)) {
          final where = '${category.name} ${entry.id}';
          if (entry.verses case final verses?) {
            // A phrase cut from a verse loses the doubling of its first
            // letter, which joined it to the word before.
            const shadda = '\u0651';
            final text = entry.arabicText;
            expect(
              [
                text,
                for (final at in [1, 2]) text.replaceRange(at, at, shadda),
              ].any(verses.text.contains),
              isTrue,
              reason: '$where: $text',
            );
            continue;
          }
          var sources = [
            for (final id in entry.hadith) _letters(_library[id]!.textAr),
            // Narrations that say how often to glorify, praise and magnify
            // Allah do not repeat the words, which this one lists.
            if (entry.count >= 33 && entry.hadith.first != '5475')
              _letters(_library['5475']!.textAr),
          ].join(' | ');
          if (category == AdhkarCategory.morning && entry.id == 1) {
            // Given in full for the evening, "and in the morning likewise".
            sources += sources
                .replaceAll('هذه الليلة', 'هذا اليوم')
                .replaceAll('بعدها', 'بعده');
          }
          for (final clause in entry.arabicText.split(RegExp('[،.:\n]'))) {
            final letters = _letters(clause);
            expect(sources, contains(letters), reason: '$where: $clause');
          }
        }
      });
    }

    test('ids of earlier releases are kept, with their favourites', () {
      Set<int> ids(AdhkarCategory category) => {
        for (final entry in _read(category)) entry.id,
      };
      Iterable<int> range(int first, int last) =>
          Iterable.generate(last - first + 1, (i) => first + i);
      expect(ids(AdhkarCategory.morning), containsAll(range(1, 8)));
      expect(ids(AdhkarCategory.evening), containsAll(range(11, 18)));
      expect(ids(AdhkarCategory.sleep), containsAll(range(21, 27)));
      expect(ids(AdhkarCategory.postPrayer), containsAll(range(31, 38)));
      expect(ids(AdhkarCategory.misc), containsAll(range(1, 20)));
    });

    test('after prayer adds up to one hundred', () {
      final entries = _read(AdhkarCategory.postPrayer);
      int count(int id) => entries.singleWhere((e) => e.id == id).count;
      expect(count(32) + count(33) + count(31) + count(34), 100);
    });
  });

  group('screen', () {
    setUp(() {
      // A cached asset belongs to the clock of the test that loaded it.
      rootBundle.clear();
      SharedPreferences.setMockInitialValues({
        'favorite_adhkar_morning': ['3'],
      });
    });
    tearDown(sl.reset);

    Future<void> open(
      WidgetTester tester,
      AdhkarCategory category, {
      String language = 'ar',
    }) async {
      final prefs = await SharedPreferences.getInstance();
      sl
        ..registerSingleton(prefs)
        ..registerFactory(() => AdhkarCubit(prefs));
      await tester.runAsync(HadithLibrary.load);
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(language),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: AdhkarDetailScreen(category: category),
        ),
      );
      for (
        var i = 0;
        i < 20 && find.byType(AdhkarCard).evaluate().isEmpty;
        i++
      ) {
        await tester.runAsync(() => Future<void>.delayed(Durations.short2));
        await tester.pump();
      }
    }

    testWidgets('a favourite from an earlier release is still one', (
      tester,
    ) async {
      await open(tester, AdhkarCategory.morning);
      await tester.tap(find.byTooltip('عرض المفضلة'));
      await tester.pumpAndSettle();
      expect(find.byType(AdhkarCard), findsOneWidget);
      expect(find.text('سيد الاستغفار'), findsOneWidget);
      expect(find.textContaining('رواه البخاري'), findsOneWidget);
    });

    testWidgets('a dua is found by its occasion', (tester) async {
      await open(tester, AdhkarCategory.situations);
      await tester.enterText(find.byType(TextField), 'السفر');
      await tester.pumpAndSettle();
      expect(find.text('عند السفر'), findsOneWidget);
      expect(find.text('عند الاستيقاظ'), findsNothing);
      await tester.enterText(find.byType(TextField), 'xyz');
      await tester.pumpAndSettle();
      expect(find.byType(AdhkarCard), findsNothing);
      expect(find.text('لا نتائج.'), findsOneWidget);
    });

    testWidgets('readers in English see the meaning at once', (tester) async {
      await open(tester, AdhkarCategory.situations, language: 'en');
      expect(find.text('On waking'), findsOneWidget);
      expect(find.textContaining('Praise be to Allah, who gave'), findsOne);
      // Nothing to count where a dua is said once.
      expect(find.textContaining('0 of 1'), findsNothing);
    });
  });
}

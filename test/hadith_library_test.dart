import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tamanina/core/content/hadith_library.dart';
import 'package:tamanina/features/tasbeeh/data/tasbeeh_virtue.dart';

void main() {
  final library = HadithLibrary.parse(
    File(HadithLibrary.asset).readAsStringSync(),
  );

  test('every bundled narration carries its text, source and grading', () {
    expect(library.all, isNotEmpty);
    for (final hadith in library.all) {
      expect(hadith.titleAr, isNotEmpty, reason: hadith.id);
      expect(hadith.textAr, isNotEmpty, reason: hadith.id);
      expect(hadith.sourceAr, isNotEmpty, reason: hadith.id);
      expect(
        hadith.gradeAr,
        anyOf(contains('صحيح'), contains('حسن')),
        reason: '${hadith.id} must not be weak',
      );
    }
  });

  test('each tasbeeh counter shows a narration about its own phrase', () {
    String text(int mode) => library[TasbeehVirtue.forMode(
      mode,
      arabic: true,
    )]!.titleAr.replaceAll(RegExp('[\u064b-\u065f\u0670\u200c]'), '');
    expect(text(-1), contains('أربع وثلاثون تكبيرة'));
    expect(text(0), contains('أفضل الذكر: لا إله إلا الله'));
    expect(text(1), contains('مائة مرة'));
    expect(text(2), contains('صلى علي واحدة'));
    expect(text(3), contains('مائة مرة'));
    expect(text(4), contains('ولا حول ولا قوة'));
    expect(text(5), contains('ذكر الله'));
  });

  test('the English app gets an English text for every counter', () {
    for (var mode = -1; mode < 6; mode++) {
      final hadith = library[TasbeehVirtue.forMode(mode, arabic: false)]!;
      expect(hadith.textEn, isNotNull, reason: 'counter $mode');
    }
  });
}

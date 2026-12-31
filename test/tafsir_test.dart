import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tamanina/core/content/quran_notes.dart';
import 'package:tamanina/core/widgets/quran_text.dart';
import 'package:tamanina/features/quran/data/services/mushaf_geometry.dart';
import 'package:tamanina/features/quran/data/services/mushaf_library.dart';
import 'package:tamanina/features/quran/ui/widgets/tafsir_entry.dart';
import 'package:tamanina/features/quran/ui/widgets/tafsir_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final edition in QuranEdition.values) {
    test('${edition.name} explains every verse of every surah', () async {
      final notes = await QuranNotes.load(edition);
      expect(notes.surahCount, 114);
      var total = 0;
      for (final surah in MushafLibrary.surahs) {
        expect(
          notes.ayahCount(surah.number),
          surah.ayahs.length,
          reason: 'surah ${surah.number}',
        );
        for (final verse in surah.ayahs) {
          expect(
            notes.text(surah.number, verse.numberInSurah).trim(),
            isNotEmpty,
            reason: '${surah.number}:${verse.numberInSurah}',
          );
          total++;
        }
      }
      expect(total, 6236);
      expect(notes.version, isNotEmpty);
      expect(notes.source, 'QuranEnc.com');
    });
  }

  test('a verse is found by its number in the Quran', () {
    expect(MushafLibrary.verseCount, 6236);
    for (final (number, surah, ayah) in [
      (1, 1, 1),
      (7, 1, 7),
      (8, 2, 1),
      (262, 2, 255),
      (6236, 114, 6),
    ]) {
      final entry = MushafLibrary.verse(number);
      expect((entry.surah.number, entry.verse.numberInSurah), (surah, ayah));
    }
  });

  test('the opening basmala is not counted as part of a first verse', () {
    final ikhlas = MushafLibrary.surah(112);
    expect(
      MushafLibrary.verseText(ikhlas, ikhlas.ayahs.first),
      isNot(contains('ٱلرَّحِيمِ')),
    );
    final fatiha = MushafLibrary.surah(1);
    expect(
      MushafLibrary.verseText(fatiha, fatiha.ayahs.first),
      MushafLibrary.basmala,
    );
  });

  test('a pause sign never parts from its word at the end of a line', () {
    final pause = RegExp('[\u06D6-\u06DC\u06E9]');
    for (final surah in MushafLibrary.surahs) {
      final text = surah.ayahs
          .map((verse) => MushafLibrary.verseText(surah, verse))
          .join(' ');
      final painter = TextPainter(
        text: TextSpan(text: text, style: const TextStyle(fontSize: 20)),
        textDirection: TextDirection.rtl,
      )..layout(maxWidth: 330);
      for (final sign in pause.allMatches(text)) {
        final line = painter.getLineBoundary(TextPosition(offset: sign.start));
        expect(line.start, lessThan(sign.start - 1), reason: '${surah.number}');
      }
      painter.dispose();
    }
    // A sign inside a word stays in one piece with it, and only a sign set
    // apart by a space is drawn in the other face.
    for (final surah in MushafLibrary.surahs) {
      for (final verse in surah.ayahs) {
        final text = MushafLibrary.verseText(surah, verse);
        final span = quranSpan(text);
        expect(span.toPlainText(), text);
        for (final part in span.children ?? const <InlineSpan>[]) {
          final words = part.toPlainText();
          if (part.style != null) {
            expect(words, matches(RegExp('^\u00A0[\u06D6-\u06DC]+\$')));
          } else {
            expect(words.startsWith(pause), isFalse, reason: words);
          }
        }
      }
    }
    // The words themselves are untouched.
    final kahf = MushafLibrary.surah(18);
    expect(
      MushafLibrary.verseText(kahf, kahf.ayahs[1]).replaceAll('\u00A0', ' '),
      kahf.ayahs[1].text.trim(),
    );
  });

  test('a press on a printed verse finds that verse', () async {
    await MushafGeometry.instance.load();
    for (final number in [1, 50, 300, 582, 604]) {
      final page = MushafGeometry.instance.page(number)!;
      for (final verse in page.verses) {
        final widest = page
            .rectsFor(verse)
            .reduce((a, b) => a.width >= b.width ? a : b);
        expect(page.verseAt(widest.center), verse, reason: 'page $number');
      }
      expect(page.verseAt(const Offset(-5000, -5000)), isNull);
    }
  });

  test('shared text carries the reference and every source', () async {
    final entry = MushafLibrary.verse(262);
    final arabic = (await AyahNotes.load(
      arabic: true,
    )).asText(entry, arabic: true);
    expect(arabic, contains('الآية 255'));
    expect(arabic, contains('QuranEnc.com'));
    final english = (await AyahNotes.load(
      arabic: false,
    )).asText(entry, arabic: false);
    expect(english, contains('2:255'));
    expect('QuranEnc.com'.allMatches(english), hasLength(2));
  });

  testWidgets('the sheet moves between verses and hands back the last one', (
    tester,
  ) async {
    // The texts load outside the fake clock.
    Future<void> settle() async {
      await tester.pump();
      await tester.runAsync(() => AyahNotes.load(arabic: true));
      await tester.pumpAndSettle();
    }

    final shown = <int>[];
    int? listen;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => listen = await showTafsirSheet(
              context,
              number: 7,
              onShown: shown.add,
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await settle();
    expect(find.text('التفسير الميسر'), findsOneWidget);
    // Al-Fatiha ends at 7, so the next verse opens Al-Baqarah.
    await tester.tap(find.byTooltip('الآية التالية'));
    await settle();
    expect(shown, [8]);
    expect(
      find.text('${MushafLibrary.surahName(MushafLibrary.surah(2))} • 1'),
      findsOneWidget,
    );
    await tester.tap(find.text('استمع من هنا'));
    await settle();
    expect(listen, 8);
  });
}

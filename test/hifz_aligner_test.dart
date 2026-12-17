import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tamanina/features/hifz/data/hifz_arabic.dart';
import 'package:tamanina/features/hifz/data/hifz_lexicon.dart';
import 'package:tamanina/features/hifz/domain/hifz_aligner.dart';

HifzPageContent _page(int page) => _lexicon.page(page);

final _lexicon = HifzLexicon.parse(
  File('assets/data/hifz_words.txt').readAsStringSync(),
);

HifzAligner _aligner(HifzPageContent content, {bool strict = false}) =>
    HifzAligner(
      content.words,
      strict: strict,
      basmalaBefore: content.basmalaBefore,
    )..beginSession();

List<String> _say(Iterable<HifzWord> words) => [
  for (final word in words) ...word.tokens,
];

void main() {
  group('HifzArabic', () {
    test('folds Uthmani and modern spellings to the same letters', () {
      expect(HifzArabic.normalize('ٱلرَّحْمَٰنِ'), 'الرحمن');
      expect(HifzArabic.normalize('الرحمن'), 'الرحمن');
      expect(HifzArabic.normalize('إِلَىٰٓ'), 'الي');
      expect(HifzArabic.normalize('مُؤْمِنِينَ'), 'مومنين');
      expect(HifzArabic.normalize('رَحْمَةٌ'), 'رحمه');
      expect(HifzArabic.tokens('بِسْمِ ۞ ٱللَّهِ'), ['بسم', 'الله']);
    });

    test('tolerates dropped weak letters but not other letters', () {
      expect(HifzArabic.sameWord('الصلاه', 'الصلوه'), isTrue);
      expect(HifzArabic.sameWord('صراط', 'صرط'), isTrue);
      expect(HifzArabic.sameWord('الذين', 'الذي'), isTrue); // lenient
      expect(HifzArabic.sameWord('الذين', 'الذي', strict: true), isFalse);
      expect(HifzArabic.sameWord('قال', 'كان'), isFalse);
      expect(HifzArabic.sameWord('من', 'ما'), isFalse);
      expect(HifzArabic.sameWord('يعلمون', 'تعلمون'), isTrue); // lenient
      expect(HifzArabic.sameWord('يعلمون', 'تعلمون', strict: true), isFalse);
    });
  });

  group('HifzLexicon', () {
    test('splits every verse like the standard spelling file', () {
      var words = 0;
      for (var page = 1; page <= 604; page++) {
        words += _page(page).words.length;
      }
      // 37:130 reads "إل ياسين" in one text and "إلياسين" in the other.
      expect(_lexicon.approximateVerses, {'37:130'});
      expect(words, greaterThan(77000));
      expect(words, lessThan(78000));
    });

    test('keeps pause signs with the word before and drops the basmala', () {
      final first = _page(1).words;
      expect(first.map((w) => w.tokens.join(' ')).take(4), [
        'بسم',
        'الله',
        'الرحمن',
        'الرحيم',
      ]);
      final second = _page(2).words;
      expect(second.first.surah, 2);
      expect(second.first.tokens, ['الم']);
      expect(second.first.number, 1);
      final withSign = second.firstWhere((w) => w.display.contains(' '));
      expect(HifzArabic.isMarkOnly(withSign.display), isFalse);
      expect(
        _page(2).words.first.audioUri.toString(),
        'https://audio.qurancdn.com/wbw/002_001_001.mp3',
      );
    });

    test('numbers words from 1 inside each verse', () {
      for (final section in _page(3).sections) {
        for (final verse in section.verses) {
          expect(verse.words.map((w) => w.number), [
            for (var i = 1; i <= verse.words.length; i++) i,
          ]);
          expect(verse.words.last.endsVerse, isTrue);
        }
      }
    });
  });

  group('HifzAligner on a full recitation', () {
    test('every page is recited correctly word for word', () {
      for (var page = 1; page <= 604; page++) {
        final content = _page(page);
        final aligner = _aligner(content);
        aligner.update(_say(content.words), isFinal: true);
        expect(
          aligner.mistakes,
          isEmpty,
          reason: 'page $page: ${aligner.mistakes}',
        );
        expect(aligner.complete, isTrue, reason: 'page $page incomplete');
        expect(aligner.accuracy, 1);
      }
    });

    test('streaming partial results never marks a correct word wrong', () {
      for (final page in [1, 2, 3, 50, 187, 255, 400, 604]) {
        final content = _page(page);
        final aligner = _aligner(content);
        final heard = _say(content.words);
        for (var end = 1; end <= heard.length; end += 2) {
          aligner.update(heard.take(end), isFinal: false);
          expect(
            aligner.mistakes,
            isEmpty,
            reason: 'page $page after $end words',
          );
        }
        aligner.update(heard, isFinal: true);
        expect(aligner.complete, isTrue, reason: 'page $page');
      }
    });

    test('the last word is held back until it is certain', () {
      final content = _page(1);
      final aligner = _aligner(content);
      // "الحمد" is exact, "لل" is still being heard.
      aligner.update(['بسم', 'الله', 'الرحمن'], isFinal: false);
      expect(aligner.states.take(3), everyElement(HifzWordState.correct));
      expect(aligner.states[3], HifzWordState.hidden);
    });

    test('recognizer spelling noise is not held against the reciter', () {
      final content = _page(1);
      final aligner = _aligner(content);
      aligner.update(
        // ة/ه, hamza and alef variants, a dropped alef in "الصراط".
        'بسم الله الرحمن الرحيم الحمد لله رب العالمين الرحمان الرحيم مالك يوم الدين اياك نعبد واياك نستعين اهدنا الصرط المستقيم'
            .split(' '),
        isFinal: true,
      );
      expect(aligner.mistakes, isEmpty);
      expect(aligner.resolved, 20);
    });

    test('a heard word that is split or merged still matches', () {
      final content = _page(2);
      final aligner = _aligner(content);
      final words = content.words.take(12).toList();
      final heard = <String>[];
      for (final (i, word) in words.indexed) {
        final letters = word.skeleton;
        if (i == 3 && letters.length > 4) {
          heard.addAll([
            letters.substring(0, 2),
            letters.substring(2),
          ]); // split in two
        } else {
          heard.addAll(word.tokens);
        }
      }
      aligner.update(heard, isFinal: true);
      expect(aligner.mistakes, isEmpty);
    });
  });

  group('HifzAligner finds mistakes', () {
    test('a wrong word is marked once the recitation moves past it', () {
      final content = _page(1);
      final aligner = _aligner(content);
      final heard = _say(content.words);
      heard[5] = 'الشكر'; // "لله" -> something else
      aligner.update(heard.take(8), isFinal: false);
      expect(aligner.mistakes, [5]);
      expect(aligner.heardInstead[5], 'الشكر');
      expect(aligner.states[4], HifzWordState.correct);
      expect(aligner.states[6], HifzWordState.correct);
    });

    test(
      'a wrong word is not marked while it is still the last word heard',
      () {
        final content = _page(1);
        final aligner = _aligner(content);
        final heard = _say(content.words).take(6).toList()..[5] = 'الشكر';
        aligner.update(heard, isFinal: false);
        expect(aligner.mistakes, isEmpty);
        expect(aligner.states[5], HifzWordState.hidden);
        aligner.update(heard, isFinal: true);
        expect(aligner.mistakes, [5]);
      },
    );

    test('a skipped word is marked', () {
      final content = _page(1);
      final aligner = _aligner(content);
      final heard = _say(content.words)..removeAt(7); // "العالمين"
      aligner.update(heard, isFinal: true);
      expect(aligner.mistakes, [7]);
      expect(aligner.heardInstead.containsKey(7), isFalse);
    });

    test('a dropped two-letter word is forgiven unless strict', () {
      final content = _page(2);
      final index = content.words.indexWhere((w) => w.skeleton == 'من');
      expect(index, greaterThan(0));
      for (final strict in [false, true]) {
        final aligner = _aligner(content, strict: strict);
        final heard = _say(content.words.take(index + 6))..removeAt(index);
        aligner.update(heard, isFinal: true);
        expect(
          aligner.mistakes,
          strict ? [index] : isEmpty,
          reason: 'strict=$strict',
        );
      }
    });

    test('extra words and repeats are ignored', () {
      final content = _page(1);
      final aligner = _aligner(content);
      final words = _say(content.words);
      final heard = [
        ...words.take(3),
        ...words.take(3), // started the phrase again
        ...words.skip(3).take(10),
        'ههه', // noise
        ...words.skip(13),
      ];
      aligner.update(heard, isFinal: true);
      expect(aligner.mistakes, isEmpty);
      expect(aligner.complete, isTrue);
    });

    test(
      'a different verse recited from the start is not held against the page',
      () {
        final content = _page(1);
        final aligner = _aligner(content);
        aligner.update('قل هو الله احد الله الصمد'.split(' '), isFinal: true);
        expect(aligner.mistakes, isEmpty);
      },
    );
  });

  group('HifzAligner across the Mushaf', () {
    test('one wrong word per page is found and nothing else is', () {
      for (var page = 1; page <= 604; page += 7) {
        final content = _page(page);
        final aligner = _aligner(content);
        final heard = _say(content.words);
        // Wrong word in the middle, in the place of one that has one token.
        final target = content.words.indexWhere(
          (w) => w.index > content.words.length ~/ 2 && w.tokens.length == 1,
        );
        final offset = content.words
            .take(target)
            .fold<int>(0, (sum, w) => sum + w.tokens.length);
        heard[offset] = 'زرزور';
        aligner.update(heard, isFinal: true);
        expect(aligner.mistakes, [target], reason: 'page $page');
      }
    });
  });

  group('HifzAligner controls', () {
    test('retry hides the word and continues from it', () {
      final content = _page(1);
      final aligner = _aligner(content);
      final heard = _say(content.words)..[5] = 'الشكر';
      aligner.update(heard, isFinal: true);
      expect(aligner.mistakes, [5]);
      aligner.retry(5);
      expect(aligner.next, 5);
      aligner.beginSession();
      aligner.update([
        content.words[5].skeleton,
        content.words[6].skeleton,
      ], isFinal: true);
      expect(aligner.mistakes, isEmpty);
      expect(aligner.states[5], HifzWordState.correct);
      // The first slip still counts against the first-try score.
      expect(aligner.accuracy, lessThan(1));
    });

    test('hints reveal the word but count as help', () {
      final content = _page(1);
      final aligner = _aligner(content);
      aligner.reveal(0);
      expect(aligner.states[0], HifzWordState.correct);
      expect(aligner.assisted, {0});
      expect(aligner.recitedWell, 0);
      expect(aligner.next, 1);
    });

    test('the basmala before a surah is not a word', () {
      final content = _page(2);
      final aligner = _aligner(content);
      aligner.update([
        'بسم',
        'الله',
        'الرحمن',
        'الرحيم',
        ..._say(content.words.take(3)),
      ], isFinal: true);
      expect(aligner.basmalaHeard, isTrue);
      expect(aligner.mistakes, isEmpty);
      expect(aligner.resolved, greaterThanOrEqualTo(3));
    });

    test('the isti\'adha before the recitation is ignored', () {
      final content = _page(1);
      final aligner = _aligner(content);
      aligner.update([
        'اعوذ',
        'بالله',
        'من',
        'الشيطان',
        'الرجيم',
        ..._say(content.words.take(4)),
      ], isFinal: true);
      expect(aligner.mistakes, isEmpty);
      expect(aligner.resolved, 4);
    });

    test('a long session is cheap to follow word by word', () {
      final content = _page(50);
      final aligner = _aligner(content);
      final heard = _say(content.words);
      final watch = Stopwatch()..start();
      var worst = 0;
      for (var end = 1; end <= heard.length; end++) {
        final before = watch.elapsedMicroseconds;
        aligner.update(heard.take(end), isFinal: false);
        worst = [
          worst,
          watch.elapsedMicroseconds - before,
        ].reduce((a, b) => a > b ? a : b);
      }
      aligner.update(heard, isFinal: true);
      expect(aligner.mistakes, isEmpty);
      expect(aligner.complete, isTrue);
      // Each update only looks at the words near the end of what was heard.
      expect(worst / 1000, lessThan(40), reason: 'worst update, ms');
    });

    test('a recognizer that rewrites old words does not undo settled ones', () {
      final content = _page(1);
      final aligner = _aligner(content);
      final heard = _say(content.words);
      aligner.update(heard.take(20), isFinal: false);
      final settled = aligner.resolved;
      expect(settled, greaterThan(10));
      // The recognizer now spells the first words differently, and the
      // whole text is shorter than before.
      aligner.update(['x', ...heard.skip(15).take(3)], isFinal: false);
      expect(aligner.states.take(settled), everyElement(HifzWordState.correct));
      expect(aligner.mistakes, isEmpty);
    });
  });
}

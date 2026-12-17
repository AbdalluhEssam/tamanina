import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:quran_sharif/quran_sharif.dart';

import '../../quran/data/services/mushaf_library.dart';
import 'hifz_arabic.dart';

/// One word of the Mushaf as the recitation checker sees it.
@immutable
class HifzWord {
  const HifzWord({
    required this.index,
    required this.surah,
    required this.ayah,
    required this.number,
    required this.display,
    required this.tokens,
    required this.exact,
    required this.endsVerse,
  });

  /// Position on the page, from 0.
  final int index;
  final int surah;
  final int ayah;

  /// Position inside the verse, from 1 (the numbering of the word recordings).
  final int number;

  /// The word as written in the Mushaf, with any pause sign that follows it.
  final String display;

  /// What a recognizer is expected to write for this word. A Mushaf word can be
  /// two modern words ("يا أيها").
  final List<String> tokens;

  /// False when the expected spelling had to be derived from the Mushaf
  /// letters, so matching is looser and the word recording is not offered.
  final bool exact;
  final bool endsVerse;

  String get skeleton => tokens.join();

  bool get hasWordAudio => exact;

  Uri get audioUri => Uri.https(
    'audio.qurancdn.com',
    '/wbw/${_three(surah)}_${_three(ayah)}_${_three(number)}.mp3',
  );

  static String _three(int value) => value.toString().padLeft(3, '0');

  String get key => '$surah:$ayah:$number';
}

@immutable
class HifzVerse {
  const HifzVerse({
    required this.surah,
    required this.ayah,
    required this.number,
    required this.words,
  });

  final int surah;
  final int ayah;

  /// Position in the whole Quran (the numbering of the verse recordings).
  final int number;
  final List<HifzWord> words;
}

@immutable
class HifzSection {
  const HifzSection({
    required this.surah,
    required this.startsSurah,
    required this.verses,
  });

  final Surahs surah;
  final bool startsSurah;
  final List<HifzVerse> verses;

  /// Surahs other than Al-Fatiha and At-Tawbah open with the basmala, which is
  /// not part of their first verse.
  bool get hasBasmala => startsSurah && surah.number != 1 && surah.number != 9;
}

@immutable
class HifzPageContent {
  HifzPageContent(this.page, this.sections)
    : words = [
        for (final section in sections)
          for (final verse in section.verses) ...verse.words,
      ];

  final int page;
  final List<HifzSection> sections;
  final List<HifzWord> words;

  /// Indexes of the first word of every surah that opens with a basmala.
  List<int> get basmalaBefore => [
    for (final section in sections)
      if (section.hasBasmala) section.verses.first.words.first.index,
  ];

  HifzVerse? verseAt(int wordIndex) {
    for (final section in sections) {
      for (final verse in section.verses) {
        if (wordIndex >= verse.words.first.index &&
            wordIndex <= verse.words.last.index) {
          return verse;
        }
      }
    }
    return null;
  }
}

/// Splits Mushaf verses into words and pairs each with its standard spelling.
class HifzLexicon {
  HifzLexicon(Map<String, List<String>> spellings) : _spellings = spellings;

  /// Parses `assets/data/hifz_words.txt` (see `tool/build_hifz_words.py`).
  factory HifzLexicon.parse(String text) {
    final spellings = <String, List<String>>{};
    for (final line in text.split('\n')) {
      final tab = line.indexOf('\t');
      if (tab < 0) continue;
      spellings[line.substring(0, tab)] = line.substring(tab + 1).split('|');
    }
    return HifzLexicon(spellings);
  }

  static Future<HifzLexicon>? _loading;

  static Future<HifzLexicon> load() => _loading ??= () async {
    try {
      return HifzLexicon.parse(
        await rootBundle.loadString('assets/data/hifz_words.txt'),
      );
    } catch (_) {
      _loading = null;
      rethrow;
    }
  }();

  /// Replaces the shared lexicon. For tests.
  @visibleForTesting
  static void use(HifzLexicon? lexicon) {
    _loading = lexicon == null ? null : Future.value(lexicon);
  }

  final Map<String, List<String>> _spellings;
  final _pages = <int, HifzPageContent>{};

  /// Verses whose word count in the spelling file differs from the Mushaf text,
  /// so their words are matched by the Mushaf letters instead.
  final approximateVerses = <String>{};

  HifzPageContent page(int page) =>
      _pages[page] ??= _build(page, MushafLibrary.pages[page] ?? const []);

  HifzPageContent _build(
    int page,
    List<({Surahs surah, Ayahs verse})> entries,
  ) {
    final groups = <({Surahs surah, bool starts, List<HifzVerse> verses})>[];
    var index = 0;
    for (final entry in entries) {
      final first = entry.verse.numberInSurah == 1;
      if (groups.isEmpty ||
          first ||
          groups.last.surah.number != entry.surah.number) {
        groups.add((surah: entry.surah, starts: first, verses: []));
      }
      final words = splitVerse(
        entry.verse.text,
        stripBasmala:
            first && entry.surah.number != 1 && entry.surah.number != 9,
      );
      final key = '${entry.surah.number}:${entry.verse.numberInSurah}';
      final spelled = _spellings[key];
      final exact = spelled != null && spelled.length == words.length;
      if (!exact) approximateVerses.add(key);
      groups.last.verses.add(
        HifzVerse(
          surah: entry.surah.number,
          ayah: entry.verse.numberInSurah,
          number: entry.verse.number,
          words: [
            for (final (i, word) in words.indexed)
              HifzWord(
                index: index + i,
                surah: entry.surah.number,
                ayah: entry.verse.numberInSurah,
                number: i + 1,
                display: word,
                tokens: HifzArabic.tokens(exact ? spelled[i] : word),
                exact: exact,
                endsVerse: i == words.length - 1,
              ),
          ],
        ),
      );
      index += words.length;
    }
    return HifzPageContent(page, [
      for (final group in groups)
        HifzSection(
          surah: group.surah,
          startsSurah: group.starts,
          verses: List.unmodifiable(group.verses),
        ),
    ]);
  }

  /// The words of a verse as written in the Mushaf. A pause sign stays with the
  /// word before it. [stripBasmala] drops the basmala some verse texts begin
  /// with.
  @visibleForTesting
  static List<String> splitVerse(String text, {bool stripBasmala = false}) {
    final words = <StringBuffer>[];
    for (final token in text.replaceAll('﻿', '').trim().split(RegExp(r'\s+'))) {
      if (token.isEmpty) continue;
      if (HifzArabic.isMarkOnly(token)) {
        if (words.isNotEmpty) words.last.write(' $token');
      } else {
        words.add(StringBuffer(token));
      }
    }
    var drop = 0;
    if (stripBasmala) {
      final basmala = HifzArabic.tokens(MushafLibrary.basmala);
      final head = [
        for (final word in words.take(basmala.length))
          HifzArabic.normalize(word.toString()),
      ];
      if (words.length > basmala.length && listEquals(head, basmala)) {
        drop = basmala.length;
      }
    }
    return [for (final word in words.skip(drop)) word.toString()];
  }
}

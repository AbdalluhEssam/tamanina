import 'package:quran_sharif/quran_sharif.dart';

typedef QuranVerse = ({Surahs surah, Ayahs verse});

class MushafLibrary {
  MushafLibrary._();

  static final List<Surahs> surahs = List.unmodifiable(Quran.getAllSurah());
  static final String basmala = surahs.first.ayahs.first.text
      .replaceFirst('\uFEFF', '')
      .trim();

  static final Map<int, List<({Surahs surah, Ayahs verse})>> pages =
      _indexPages();

  static Map<int, List<({Surahs surah, Ayahs verse})>> _indexPages() {
    final result = <int, List<({Surahs surah, Ayahs verse})>>{};
    for (final surah in surahs) {
      for (final verse in surah.ayahs) {
        (result[verse.page] ??= []).add((surah: surah, verse: verse));
      }
    }
    return result.map(
      (page, verses) => MapEntry(page, List.unmodifiable(verses)),
    );
  }

  static final Map<int, ({Surahs surah, Ayahs verse})> juzStarts = {
    for (final entry in pages.values.expand((page) => page).toList().reversed)
      entry.verse.juz: entry,
  };

  static final _searchableVerses = [
    for (final entry in pages.values.expand((page) => page))
      (entry: entry, text: normalize(entry.verse.text)),
  ];

  static Iterable<({Surahs surah, Ayahs verse})> searchVerses(String query) =>
      _searchableVerses
          .where((verse) => verse.text.contains(query))
          .map((verse) => verse.entry);

  static final List<int> _legacyPageStarts = [
    for (final surah in surahs)
      // Previous releases grouped each surah into blocks of 15 verses.
      for (var i = 0; i < surah.ayahs.length; i += 15) surah.ayahs[i].page,
  ];

  static int migratePage(int legacyPage) =>
      _legacyPageStarts[legacyPage.clamp(1, _legacyPageStarts.length) - 1];

  static Surahs surah(int number) => surahs[number.clamp(1, surahs.length) - 1];

  /// The surah of a verse, from its number in the whole Quran.
  static Surahs surahOf(Ayahs verse) =>
      surahs.lastWhere((surah) => surah.ayahs.first.number <= verse.number);

  /// The verse with this [number] in the whole Quran, from 1 to 6236.
  static ({Surahs surah, Ayahs verse}) verse(int number) {
    final surah = surahs.lastWhere((s) => s.ayahs.first.number <= number);
    return (
      surah: surah,
      verse: surah.ayahs[number - surah.ayahs.first.number],
    );
  }

  static final int verseCount = surahs.last.ayahs.last.number;

  /// The Arabic name of [surah], with the plain sukun every typeface has.
  static String surahName(Surahs surah) =>
      surah.name.replaceAll('\u06E1', '\u0652');

  static final _spaceBeforePause = RegExp(' (?=[\u06D6-\u06DC\u06E9])');

  /// [text] with each pause sign held to the word it follows. The Mushaf data
  /// puts a plain space between them, so a line break could part the two.
  static String keepPauses(String text) =>
      text.replaceAll(_spaceBeforePause, '\u00A0');

  /// The words of [verse], without the basmala that opens its surah.
  static String verseText(Surahs surah, Ayahs verse) {
    final clean = keepPauses(verse.text.replaceFirst('\uFEFF', '').trim());
    final opensWithBasmala =
        verse.numberInSurah == 1 && surah.number != 1 && surah.number != 9;
    return opensWithBasmala && clean.startsWith(basmala)
        ? clean.substring(basmala.length).trimLeft()
        : clean;
  }

  static String normalize(String text) => text
      .toLowerCase()
      .replaceAll(
        RegExp(r'[\u0610-\u061a\u064b-\u065f\u0670\u06d6-\u06edـ]'),
        '',
      )
      .replaceAll(RegExp('[أإآٱ]'), 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll(RegExp(r'[-\s]+'), '')
      .replaceAll('سورة', '');
}

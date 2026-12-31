import 'package:equatable/equatable.dart';

import '../../../quran/data/services/mushaf_library.dart';

/// A text in both languages of the app.
class AdhkarLabel extends Equatable {
  const AdhkarLabel({required this.ar, required this.en});

  factory AdhkarLabel.fromJson(Map<String, dynamic> json) =>
      AdhkarLabel(ar: json['ar'] as String, en: json['en'] as String);

  final String ar;
  final String en;

  String text({required bool arabic}) => arabic ? ar : en;

  @override
  List<Object?> get props => [ar, en];
}

/// The verses a dhikr is taken from, written as `2:255` or `112:1-4`.
class AdhkarVerses extends Equatable {
  const AdhkarVerses({
    required this.surah,
    required this.first,
    required this.last,
  });

  factory AdhkarVerses.parse(String source) {
    final [surah, range] = source.split(':');
    final ends = range.split('-').map(int.parse);
    return AdhkarVerses(
      surah: int.parse(surah),
      first: ends.first,
      last: ends.last,
    );
  }

  final int surah;
  final int first;
  final int last;

  List<QuranVerse> get entries {
    final source = MushafLibrary.surah(surah);
    return [
      for (final verse in source.ayahs.sublist(first - 1, last))
        (surah: source, verse: verse),
    ];
  }

  /// The words in the app's own mushaf, opened with the basmala where the
  /// surah is recited from its start.
  String get text => [
    if (first == 1) '${MushafLibrary.basmala}\n',
    entries
        .map((entry) => MushafLibrary.verseText(entry.surah, entry.verse))
        .join(' ۝ '),
  ].join();

  String reference({required bool arabic}) {
    final source = MushafLibrary.surah(surah);
    final range = first == last ? '$first' : '$first-$last';
    final noun = switch (last - first) {
      0 => 'الآية',
      1 => 'الآيتان',
      _ => 'الآيات',
    };
    return arabic
        ? '${MushafLibrary.surahName(source)}، $noun $range'
        : 'Quran, ${source.englishName} $surah:$range';
  }

  @override
  List<Object?> get props => [surah, first, last];
}

/// One dhikr or dua, with where it comes from.
///
/// `test/adhkar_test.dart` checks the words of each against its narrations or
/// its verses.
class AdhkarModel extends Equatable {
  const AdhkarModel({
    required this.id,
    required this.arabicText,
    required this.count,
    this.title,
    this.note,
    this.translation = '',
    this.transliteration = '',
    this.hadith = const [],
    this.verses,
    this.isFavorite = false,
  });

  factory AdhkarModel.fromJson(Map<String, dynamic> json) {
    AdhkarLabel? label(String key) => json[key] == null
        ? null
        : AdhkarLabel.fromJson(json[key] as Map<String, dynamic>);
    final verses = json['verses'] == null
        ? null
        : AdhkarVerses.parse(json['verses'] as String);
    return AdhkarModel(
      id: json['id'] as int,
      arabicText: switch (json['arabicText'] as String?) {
        final text? => MushafLibrary.keepPauses(text),
        null => verses!.text,
      },
      count: json['count'] as int,
      title: label('title'),
      note: label('note'),
      translation: json['translation'] as String? ?? '',
      transliteration: json['transliteration'] as String? ?? '',
      hadith: [...?(json['hadith'] as List?)?.cast<String>()],
      verses: verses,
    );
  }

  /// Unique within its collection.
  final int id;
  final String arabicText;

  /// How many times it is said, as narrated.
  final int count;

  /// What it is, or when it is said.
  final AdhkarLabel? title;

  /// How it is said.
  final AdhkarLabel? note;
  final String translation;
  final String transliteration;

  /// The narrations it comes from, by their id in `HadithLibrary`.
  final List<String> hadith;
  final AdhkarVerses? verses;
  final bool isFavorite;

  AdhkarModel withFavorite(bool isFavorite) => AdhkarModel(
    id: id,
    arabicText: arabicText,
    count: count,
    title: title,
    note: note,
    translation: translation,
    transliteration: transliteration,
    hadith: hadith,
    verses: verses,
    isFavorite: isFavorite,
  );

  @override
  List<Object?> get props => [
    id,
    arabicText,
    count,
    title,
    note,
    translation,
    transliteration,
    hadith,
    verses,
    isFavorite,
  ];
}

// Hallmark · component: verse quotation · existing Tamanina visual system
import 'package:flutter/material.dart';

import '../../features/home/ui/widgets/home_visuals.dart';
import '../../features/quran/data/services/mushaf_library.dart';
import '../content/quran_notes.dart';
import 'quran_text.dart';
import 'tamanina_ui.dart';

/// One ayah with its reference, and its translation in English.
class VerseCard extends StatelessWidget {
  const VerseCard({super.key, required this.surah, required this.ayah});

  final int surah;
  final int ayah;

  @override
  Widget build(BuildContext context) {
    final colors = HomePalette.of(context);
    final type = Theme.of(context).textTheme;
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final chapter = MushafLibrary.surahs[surah - 1];
    final number = MaterialLocalizations.of(context).formatDecimal(ayah);
    return Semantics(
      container: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Column(
          children: [
            Text.rich(
              quranSpan(
                '﴿${MushafLibrary.verseText(chapter, chapter.ayahs[ayah - 1])}﴾',
              ),
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              style: type.titleMedium?.copyWith(
                color: colors.ink,
                fontFamily: 'Amiri',
                fontSize: 19,
                height: 1.8,
                fontWeight: FontWeight.w400,
              ),
            ),
            if (!arabic)
              FutureBuilder(
                future: QuranNotes.load(QuranEdition.saheeh),
                builder: (context, notes) => Text(
                  notes.data?.text(surah, ayah) ?? '',
                  textAlign: TextAlign.center,
                  style: type.bodyMedium?.copyWith(color: colors.ink),
                ),
              ),
            Text(
              appText(
                context,
                '${MushafLibrary.surahName(chapter)}، الآية $number',
                'Surah ${chapter.englishName} $surah:$ayah',
              ),
              textAlign: TextAlign.center,
              style: type.bodySmall?.copyWith(color: colors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

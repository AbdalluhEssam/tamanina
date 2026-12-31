// Hallmark · component: ayah with its tafsir · existing Tamanina visual system
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/content/quran_notes.dart';
import '../../../../core/widgets/quran_text.dart';
import '../../../../core/widgets/tamanina_ui.dart';
import '../../../home/ui/widgets/home_visuals.dart';
import '../../data/services/mushaf_library.dart';

/// The texts shown next to an ayah: the tafsir, and before it the translation
/// for readers in English.
class AyahNotes {
  const AyahNotes({required this.tafsir, this.translation});

  static Future<AyahNotes> load({required bool arabic}) async {
    final (tafsir, translation) = await (
      QuranNotes.load(QuranEdition.muyassar),
      arabic
          ? Future<QuranNotes?>.value()
          : QuranNotes.load(QuranEdition.saheeh),
    ).wait;
    return AyahNotes(tafsir: tafsir, translation: translation);
  }

  final QuranNotes tafsir;
  final QuranNotes? translation;

  List<QuranNotes> get editions => [?translation, tafsir];

  /// [entry] with its notes and their sources, to send to someone.
  String asText(QuranVerse entry, {required bool arabic}) {
    final (:surah, :verse) = entry;
    final number = verse.numberInSurah;
    return [
      '﴿${MushafLibrary.verseText(surah, verse)}﴾\n'
          '${arabic ? '${MushafLibrary.surahName(surah)}، الآية $number' : 'Surah ${surah.englishName} ${surah.number}:$number'}',
      for (final edition in editions)
        '${edition.text(surah.number, number)}\n'
                '— ${edition.title(arabic: arabic)}, ${edition.source}'
            .replaceFirst(',', arabic ? '،' : ','),
    ].join('\n\n');
  }
}

class TafsirEntry extends StatelessWidget {
  const TafsirEntry({
    super.key,
    required this.entry,
    required this.notes,
    this.trailing,
  });

  final QuranVerse entry;
  final AyahNotes notes;

  /// Shown under the ayah, at the end of its line.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = HomePalette.of(context);
    final type = Theme.of(context).textTheme;
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final (:surah, :verse) = entry;
    final number = verse.numberInSurah;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.raised,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, trailing == null ? 14 : 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text.rich(
                  quranSpan(MushafLibrary.verseText(surah, verse)),
                  textDirection: TextDirection.rtl,
                  style: type.titleLarge?.copyWith(
                    color: colors.ink,
                    fontFamily: 'Amiri',
                    fontSize: 23,
                    height: 1.95,
                    fontWeight: FontWeight.w400,
                  ),
                ),
                if (trailing case final trailing?)
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          appText(
                            context,
                            'الآية $number',
                            'Verse ${surah.number}:$number',
                          ),
                          style: type.labelLarge?.copyWith(
                            color: colors.accent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      trailing,
                    ],
                  ),
              ],
            ),
          ),
        ),
        for (final edition in notes.editions)
          _Note(
            edition: edition,
            surah: surah.number,
            ayah: number,
            inArabic: edition == notes.tafsir,
            arabic: arabic,
          ),
      ],
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({
    required this.edition,
    required this.surah,
    required this.ayah,
    required this.inArabic,
    required this.arabic,
  });

  final QuranNotes edition;
  final int surah;
  final int ayah;

  /// Whether the note itself is in Arabic.
  final bool inArabic;
  final bool arabic;

  @override
  Widget build(BuildContext context) {
    final colors = HomePalette.of(context);
    final type = Theme.of(context).textTheme;
    final direction = inArabic ? TextDirection.rtl : TextDirection.ltr;
    final footnotes = edition.footnotes(surah, ayah);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 4,
        children: [
          Text(
            edition.title(arabic: arabic),
            style: type.labelLarge?.copyWith(
              color: colors.accent,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            edition.text(surah, ayah),
            textDirection: direction,
            style: type.bodyLarge?.copyWith(
              color: colors.ink,
              height: inArabic ? 1.85 : 1.55,
            ),
          ),
          if (footnotes != null)
            Text(
              footnotes,
              textDirection: direction,
              style: type.bodySmall?.copyWith(color: colors.muted, height: 1.5),
            ),
        ],
      ),
    );
  }
}

/// Where the notes come from, as their publisher asks.
class TafsirCredit extends StatelessWidget {
  const TafsirCredit({super.key, required this.notes});

  final AyahNotes notes;

  @override
  Widget build(BuildContext context) {
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    return Text(
      [
        for (final edition in notes.editions)
          appText(
            context,
            '${edition.title(arabic: arabic)}، الإصدار ${edition.version}، '
                'المصدر: ${edition.source}',
            '${edition.title(arabic: arabic)}, version ${edition.version}. '
                'Source: ${edition.source}',
          ),
        if (!arabic)
          'A translation conveys meanings. It is not the Quran itself.',
      ].join('\n'),
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        color: HomePalette.of(context).muted,
        height: 1.6,
      ),
    );
  }
}

/// Copies or shares an ayah with its notes.
class TafsirActions extends StatefulWidget {
  const TafsirActions({super.key, required this.entry, required this.notes});

  final QuranVerse entry;
  final AyahNotes notes;

  @override
  State<TafsirActions> createState() => _TafsirActionsState();
}

class _TafsirActionsState extends State<TafsirActions> {
  bool _copied = false;

  String get _text => widget.notes.asText(
    widget.entry,
    arabic: Localizations.localeOf(context).languageCode == 'ar',
  );

  @override
  void didUpdateWidget(TafsirActions old) {
    super.didUpdateWidget(old);
    if (old.entry != widget.entry) _copied = false;
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _text));
    if (mounted) setState(() => _copied = true);
  }

  void _share(BuildContext button) {
    final box = button.findRenderObject()! as RenderBox;
    Share.share(
      _text,
      sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size,
    );
  }

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconButton(
        tooltip: _copied
            ? appText(context, 'تم النسخ', 'Copied')
            : appText(context, 'انسخ الآية وتفسيرها', 'Copy verse and notes'),
        onPressed: _copy,
        icon: Icon(_copied ? Icons.check_rounded : Icons.copy_rounded),
      ),
      Builder(
        builder: (button) => IconButton(
          tooltip: appText(
            context,
            'شارك الآية وتفسيرها',
            'Share verse and notes',
          ),
          onPressed: () => _share(button),
          icon: const Icon(Icons.ios_share_rounded),
        ),
      ),
    ],
  );
}

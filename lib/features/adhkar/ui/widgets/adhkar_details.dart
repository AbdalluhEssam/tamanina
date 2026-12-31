// Hallmark · component: dhikr meaning and source · existing Tamanina visual system
import 'package:flutter/material.dart';

import '../../../../core/widgets/hadith_card.dart';
import '../../../quran/ui/widgets/tafsir_entry.dart';
import '../../data/models/adhkar_model.dart';

/// What a dhikr means and the narrations or verses it comes from.
class AdhkarDetails extends StatelessWidget {
  const AdhkarDetails(this.entry, {super.key});

  final AdhkarModel entry;

  @override
  Widget build(BuildContext context) {
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final body = Theme.of(context).textTheme.bodyMedium;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        if (!arabic && entry.transliteration.isNotEmpty)
          Text(entry.transliteration, style: body),
        for (final id in entry.hadith) HadithCard(id),
        if (entry.verses case final verses?) _Verses(verses),
        // Readers in English already have it under the Arabic.
        if (arabic)
          for (final text in [entry.translation, entry.transliteration])
            if (text.isNotEmpty)
              Text(text, textDirection: TextDirection.ltr, style: body),
      ],
    );
  }
}

class _Verses extends StatefulWidget {
  const _Verses(this.verses);

  final AdhkarVerses verses;

  @override
  State<_Verses> createState() => _VersesState();
}

class _VersesState extends State<_Verses> {
  Future<AyahNotes>? _notes;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _notes = AyahNotes.load(
      arabic: Localizations.localeOf(context).languageCode == 'ar',
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _notes,
    builder: (context, snapshot) => switch (snapshot.data) {
      null => const LinearProgressIndicator(minHeight: 3),
      final notes => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          for (final entry in widget.verses.entries)
            TafsirEntry(entry: entry, notes: notes),
          TafsirCredit(notes: notes),
        ],
      ),
    },
  );
}

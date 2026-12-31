// Hallmark · component: ayah tafsir sheet · existing Tamanina visual system
import 'package:flutter/material.dart';

import '../../../../core/widgets/tamanina_ui.dart';
import '../../data/services/mushaf_library.dart';
import 'tafsir_entry.dart';

/// Explains the verse with this [number] in the whole Quran.
///
/// [onShown] is told about every verse the reader moves to. Returns the verse
/// to recite from when the reader asks to listen.
Future<int?> showTafsirSheet(
  BuildContext context, {
  required int number,
  ValueChanged<int>? onShown,
}) => showAppSheet<int>(
  context,
  (_) => _TafsirSheet(number: number, onShown: onShown),
);

class _TafsirSheet extends StatefulWidget {
  const _TafsirSheet({required this.number, this.onShown});

  final int number;
  final ValueChanged<int>? onShown;

  @override
  State<_TafsirSheet> createState() => _TafsirSheetState();
}

class _TafsirSheetState extends State<_TafsirSheet> {
  late int _number = widget.number;
  Future<AyahNotes>? _notes;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _notes ??= AyahNotes.load(
      arabic: Localizations.localeOf(context).languageCode == 'ar',
    );
  }

  void _move(int by) {
    setState(() => _number += by);
    widget.onShown?.call(_number);
  }

  @override
  Widget build(BuildContext context) {
    final entry = MushafLibrary.verse(_number);
    final (:surah, :verse) = entry;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .78,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSheetHeading(
            title: appText(
              context,
              '${MushafLibrary.surahName(surah)} • ${verse.numberInSurah}',
              '${surah.englishName} ${surah.number}:${verse.numberInSurah}',
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: appText(context, 'الآية السابقة', 'Previous verse'),
                  onPressed: _number > 1 ? () => _move(-1) : null,
                  icon: Icon(appChevron(context, backwards: true)),
                ),
                IconButton(
                  tooltip: appText(context, 'الآية التالية', 'Next verse'),
                  onPressed: _number < MushafLibrary.verseCount
                      ? () => _move(1)
                      : null,
                  icon: Icon(appChevron(context)),
                ),
              ],
            ),
          ),
          Flexible(
            child: FutureBuilder(
              future: _notes,
              builder: (context, snapshot) => switch (snapshot) {
                AsyncSnapshot(data: final notes?) => SingleChildScrollView(
                  // A new verse starts from its first line.
                  key: ValueKey(_number),
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 18,
                    children: [
                      SelectionArea(
                        child: TafsirEntry(entry: entry, notes: notes),
                      ),
                      TafsirCredit(notes: notes),
                    ],
                  ),
                ),
                AsyncSnapshot(hasError: true) => Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    appText(
                      context,
                      'تعذّر فتح التفسير الآن.',
                      'The tafsir could not be opened.',
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                _ => const SizedBox(height: 260, child: ListSkeleton(rows: 3)),
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 12),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => Navigator.pop(context, _number),
                    icon: const Icon(Icons.headphones_rounded),
                    label: Text(
                      appText(context, 'استمع من هنا', 'Listen from here'),
                    ),
                  ),
                ),
                FutureBuilder(
                  future: _notes,
                  builder: (context, snapshot) => snapshot.data == null
                      ? const SizedBox(width: 96)
                      : TafsirActions(entry: entry, notes: snapshot.data!),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

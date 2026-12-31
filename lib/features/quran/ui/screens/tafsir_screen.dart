// Hallmark · component: tafsir reader · existing Tamanina visual system
import 'package:flutter/material.dart';

import '../../../../core/widgets/tamanina_ui.dart';
import '../../data/services/mushaf_library.dart';
import '../../data/services/reading_position_manager.dart';
import '../widgets/tafsir_entry.dart';

/// The tafsir of the whole Mushaf, one Mushaf page at a time.
class TafsirScreen extends StatefulWidget {
  const TafsirScreen({super.key, this.initialPage});

  /// Starts from the last page read when null.
  final int? initialPage;

  @override
  State<TafsirScreen> createState() => _TafsirScreenState();
}

class _TafsirScreenState extends State<TafsirScreen> {
  static final _pageCount = MushafLibrary.pages.length;

  PageController? _pages;
  Future<AyahNotes>? _opening;
  int _page = 1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _opening ??= _open(
      arabic: Localizations.localeOf(context).languageCode == 'ar',
    );
  }

  Future<AyahNotes> _open({required bool arabic}) async {
    final (notes, page) = await (
      AyahNotes.load(arabic: arabic),
      widget.initialPage == null
          ? ReadingPositionManager.getCurrentPage()
          : Future.value(widget.initialPage!),
    ).wait;
    _page = page.clamp(1, _pageCount);
    _pages = PageController(initialPage: _page - 1);
    return notes;
  }

  @override
  void dispose() {
    _pages?.dispose();
    super.dispose();
  }

  void _turn(int page) => _pages!.animateToPage(
    page - 1,
    duration: const Duration(milliseconds: 260),
    curve: Curves.easeOutCubic,
  );

  Future<void> _choosePage() async {
    final page = await showQuranPageDialog(
      context,
      current: _page,
      pageCount: _pageCount,
    );
    if (page != null && mounted) _pages!.jumpToPage(page - 1);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _opening,
    builder: (context, snapshot) {
      final notes = snapshot.data;
      return Scaffold(
        appBar: AppBar(
          title: Text(appText(context, 'تفسير القرآن', 'Quran tafsir')),
        ),
        body: notes != null
            ? PageView.builder(
                controller: _pages,
                itemCount: _pageCount,
                onPageChanged: (index) => setState(() => _page = index + 1),
                itemBuilder: (context, index) => _PageNotes(
                  key: PageStorageKey(index),
                  page: index + 1,
                  notes: notes,
                ),
              )
            : snapshot.hasError
            ? Center(
                child: Text(
                  appText(
                    context,
                    'تعذّر فتح التفسير الآن.',
                    'The tafsir could not be opened.',
                  ),
                ),
              )
            : const ListSkeleton(rows: 5),
        bottomNavigationBar: notes == null
            ? null
            : SafeArea(
                top: false,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      tooltip: appText(
                        context,
                        'الصفحة السابقة',
                        'Previous page',
                      ),
                      onPressed: _page > 1 ? () => _turn(_page - 1) : null,
                      icon: Icon(appChevron(context, backwards: true)),
                    ),
                    Flexible(
                      child: TextButton(
                        onPressed: _choosePage,
                        child: Text(
                          appText(
                            context,
                            'صفحة $_page من $_pageCount',
                            'Page $_page of $_pageCount',
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: appText(context, 'الصفحة التالية', 'Next page'),
                      onPressed: _page < _pageCount
                          ? () => _turn(_page + 1)
                          : null,
                      icon: Icon(appChevron(context)),
                    ),
                  ],
                ),
              ),
      );
    },
  );
}

class _PageNotes extends StatelessWidget {
  const _PageNotes({super.key, required this.page, required this.notes});

  final int page;
  final AyahNotes notes;

  @override
  Widget build(BuildContext context) {
    final entries = MushafLibrary.pages[page]!;
    final type = Theme.of(context).textTheme;
    return SelectionArea(
      child: ContentFrame(
        child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          itemCount: entries.length + 1,
          itemBuilder: (context, index) {
            if (index == entries.length) return TafsirCredit(notes: notes);
            final entry = entries[index];
            final newSurah = index == 0 || entry.verse.numberInSurah == 1;
            return Padding(
              padding: const EdgeInsets.only(bottom: 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (newSurah)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Semantics(
                        header: true,
                        child: Text(
                          appText(
                            context,
                            MushafLibrary.surahName(entry.surah),
                            entry.surah.englishName,
                          ),
                          style: type.titleLarge,
                        ),
                      ),
                    ),
                  TafsirEntry(
                    entry: entry,
                    notes: notes,
                    trailing: TafsirActions(entry: entry, notes: notes),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

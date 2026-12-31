import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:just_audio/just_audio.dart';
import 'package:quran_sharif/quran_sharif.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/audio/audio_catalog.dart';
import '../../../../core/audio/audio_library.dart';
import '../../../../core/widgets/quran_text.dart';
import '../../../../core/widgets/tamanina_ui.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../hifz/ui/screens/hifz_screen.dart';
import '../../../khatma/data/khatma_plan.dart';
import '../../../statistics/data/worship_activity.dart';
import '../../data/services/mushaf_geometry.dart';
import '../../data/services/mushaf_library.dart';
import '../../data/services/mushaf_settings.dart';
import '../../data/services/reading_position_manager.dart';
import '../../data/services/recitation_playback.dart';
import '../../data/services/recitation_store.dart';
import '../widgets/mushaf_page_typography.dart';
import '../widgets/printed_mushaf_page.dart';
import '../widgets/recitation_bar.dart';
import '../widgets/reciter_sheet.dart';
import '../widgets/tafsir_sheet.dart';
import 'mushaf_settings_screen.dart';
import 'tafsir_screen.dart';

enum _PageTool {
  hifz,
  tafsir,
  bookmarks,
  history,
  theme,
  settings,
  audio,
  reciter,
  download,
}

class SimpleMushafPageScreen extends StatefulWidget {
  const SimpleMushafPageScreen({
    super.key,
    this.initialPage,
    this.initialSurah,
    this.initialVerse,
  });

  final int? initialPage;
  final int? initialSurah;
  final int? initialVerse;

  @override
  State<SimpleMushafPageScreen> createState() => _SimpleMushafPageScreenState();
}

class _SimpleMushafPageScreenState extends State<SimpleMushafPageScreen> {
  final _verseKey = GlobalKey();
  late Future<void> _initialization;
  Future<void> _readingWrites = Future.value();
  PageController? _pages;
  late MushafSettingsData _settings;
  RecitationPlayback? _recitation;
  StreamSubscription<PlaybackState>? _recitationState;
  HttpClient? _downloadClient;
  int _playback = 0;
  int _page = 1;
  int? _anchorSurah;
  int? _anchorVerse;
  double _initialScroll = 0;
  int _pageCount = 604;
  bool _playing = false;
  bool _showBars = true;
  int? _activeVerse;

  /// The verse whose tafsir is open. It is highlighted like a recited one.
  int? _studiedVerse;
  List<int> _playlistVerses = const [];
  StreamSubscription<int?>? _indexSub;
  StreamSubscription<void>? _completionSub;
  bool _continuous = true;
  int _repeat = 1;
  double _speed = 1;
  Reciter? _reciter;

  void _toggleReadingBars() => setState(() => _showBars = !_showBars);

  @override
  void initState() {
    super.initState();
    _initialization = _load();
  }

  Future<void> _load() async {
    _settings = await MushafSettings.getAllSettings();
    // The verse positions are only needed once recitation starts, so the reader
    // does not wait for them.
    unawaited(
      MushafGeometry.instance.load().then((_) {
        if (mounted) setState(() {});
      }),
    );
    unawaited(
      selectedReciter().then((reciter) {
        if (mounted) setState(() => _reciter = reciter);
      }),
    );
    final preferences = await SharedPreferences.getInstance();
    _continuous = preferences.getBool('recitation_continue') ?? true;
    _repeat = (preferences.getInt('recitation_repeat') ?? 1).clamp(1, 3);
    final speed = preferences.getDouble('recitation_speed') ?? 1;
    _speed = recitationSpeeds.contains(speed) ? speed : 1;
    _pageCount = MushafLibrary.pages.length;
    final surah = widget.initialSurah;
    _page =
        (surah == null
                ? widget.initialPage ??
                      await ReadingPositionManager.getCurrentPage()
                : MushafLibrary.surah(surah).ayahs.first.page)
            .clamp(1, _pageCount);
    _anchorSurah = surah;
    _anchorVerse = widget.initialVerse;
    if (surah == null && widget.initialPage == null) {
      _initialScroll = await ReadingPositionManager.getScrollPosition(_page);
    }
    if (!mounted) return;
    _pages = PageController(initialPage: _page - 1);
    _remember(_page);
    if (surah != null || widget.initialVerse != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToSurah());
    }
  }

  void _scrollToSurah() {
    final anchor = _verseKey.currentContext;
    if (anchor != null && mounted) Scrollable.ensureVisible(anchor);
  }

  /// Less time than this on a page is leafing through, not reading.
  static const _readingTime = Duration(seconds: 15);
  final _onPage = Stopwatch()..start();

  /// Counts [page] towards the khatma if it was open long enough to read.
  void _finishPage(int page) {
    if (_onPage.elapsed < _readingTime) return;
    _readingWrites = _readingWrites.then((_) => KhatmaPlan.pageRead(page));
  }

  void _remember(int page) {
    _onPage.reset();
    _readingWrites = _readingWrites.then((_) async {
      await ReadingPositionManager.saveCurrentPage(page);
      await WorshipLog.openQuranPage(page);
    });
  }

  Future<void> _jump(int page) async {
    if (_pages?.hasClients != true) return;
    _pages!.jumpToPage(page.clamp(1, _pageCount) - 1);
  }

  Future<void> _showPageTools(
    BuildContext context, {
    required bool appIsDark,
  }) async {
    final page = MaterialLocalizations.of(context).formatDecimal(_page);
    final surah = MushafLibrary.pages[_page]!.first.surah;
    final action = await showAppSheet<_PageTool>(context, (sheetContext) {
      void choose(_PageTool tool) => Navigator.pop(sheetContext, tool);
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppSheetHeading(
              title: appText(context, 'أدوات الصفحة', 'Page tools'),
              description: appText(
                context,
                '${surah.name} • صفحة $page',
                '${surah.englishName} • Page $page',
              ),
              horizontalPadding: 4,
            ),
            // The two things people open this sheet for come first.
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 10,
                children: [
                  Expanded(
                    child: AppActionTile(
                      icon: _playing
                          ? Icons.stop_rounded
                          : Icons.headphones_rounded,
                      label: _playing
                          ? appText(context, 'إيقاف التلاوة', 'Stop recitation')
                          : appText(
                              context,
                              'استمع للتلاوة',
                              'Play recitation',
                            ),
                      onTap: () => choose(_PageTool.audio),
                    ),
                  ),
                  Expanded(
                    child: AppActionTile(
                      icon: Icons.mic_none_rounded,
                      label: appText(
                        context,
                        'اختبر حفظ الصفحة',
                        'Test page recall',
                      ),
                      onTap: () => choose(_PageTool.hifz),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            AppActionGroup(
              children: [
                AppActionRow(
                  icon: Icons.auto_stories_outlined,
                  label: appText(context, 'تفسير الصفحة', 'Page tafsir'),
                  onTap: () => choose(_PageTool.tafsir),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 6, 4, 12),
              child: Text(
                appText(
                  context,
                  'لتفسير آية واحدة، اضغط عليها مطولًا في الصفحة.',
                  'For one verse, press and hold it on the page.',
                ),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            AppActionGroup(
              children: [
                AppActionRow(
                  icon: Icons.bookmark_border_rounded,
                  label: appText(context, 'العلامات المرجعية', 'Bookmarks'),
                  onTap: () => choose(_PageTool.bookmarks),
                ),
                AppActionRow(
                  icon: Icons.history_rounded,
                  label: appText(context, 'سجل القراءة', 'Reading history'),
                  onTap: () => choose(_PageTool.history),
                ),
              ],
            ),
            const SizedBox(height: 12),
            AppActionGroup(
              children: [
                AppActionRow(
                  icon: Icons.record_voice_over_outlined,
                  label: _reciter == null
                      ? appText(context, 'اختر القارئ', 'Choose the reciter')
                      : appText(
                          context,
                          'القارئ: ${_reciter!.nameAr}',
                          'Reciter: ${_reciter!.nameEn}',
                        ),
                  onTap: () => choose(_PageTool.reciter),
                ),
                AppActionRow(
                  icon: Icons.download_rounded,
                  label: _downloadClient == null
                      ? appText(
                          context,
                          'حمّل صوت الصفحة',
                          'Download page audio',
                        )
                      : appText(
                          context,
                          'جارٍ تحميل الصوت',
                          'Downloading audio',
                        ),
                  opensScreen: false,
                  onTap: _downloadClient == null
                      ? () => choose(_PageTool.download)
                      : null,
                ),
                if (!appIsDark)
                  AppActionRow(
                    icon: Icons.palette_outlined,
                    label: switch (_settings.readingTheme) {
                      'dark' => appText(
                        context,
                        'الوضع النهاري',
                        'Light theme',
                      ),
                      'cream' => appText(context, 'الوضع الليلي', 'Dark theme'),
                      _ => appText(
                        context,
                        'الوضع الورقي الدافئ',
                        'Warm paper theme',
                      ),
                    },
                    opensScreen: false,
                    onTap: () => choose(_PageTool.theme),
                  ),
                AppActionRow(
                  icon: Icons.tune_rounded,
                  label: appText(context, 'ضبط القراءة', 'Reading settings'),
                  onTap: () => choose(_PageTool.settings),
                ),
              ],
            ),
          ],
        ),
      );
    });
    if (!context.mounted || action == null) return;
    switch (action) {
      case _PageTool.hifz:
        await _openHifz();
      case _PageTool.tafsir:
        final page = _page;
        await Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => TafsirScreen(initialPage: page),
          ),
        );
      case _PageTool.bookmarks:
        await _openSaved(context, bookmarks: true);
      case _PageTool.history:
        await _openSaved(context, bookmarks: false);
      case _PageTool.theme:
        await _cycleTheme();
      case _PageTool.audio:
        await _listen();
      case _PageTool.reciter:
        await _chooseReciter();
      case _PageTool.download:
        await _downloadAudio();
      case _PageTool.settings:
        await Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => const MushafSettingsScreen()),
        );
        if (!mounted) return;
        final updated = await MushafSettings.getAllSettings();
        if (mounted) setState(() => _settings = updated);
    }
  }

  Future<void> _openSaved(
    BuildContext context, {
    required bool bookmarks,
  }) async {
    await showAppSheet<void>(context, (context) {
      final future = bookmarks
          ? ReadingPositionManager.getBookmarks()
          : ReadingPositionManager.getReadingHistory();
      return FractionallySizedBox(
        heightFactor: .72,
        child: FutureBuilder<List<Object>>(
          future: future,
          builder: (context, snapshot) {
            if (!snapshot.hasData) return const ListSkeleton(rows: 4);
            final entries = snapshot.data!;
            return ContentFrame(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  AppSheetHeading(
                    title: bookmarks
                        ? appText(context, 'العلامات المرجعية', 'Bookmarks')
                        : appText(context, 'سجل القراءة', 'Reading history'),
                  ),
                  if (entries.isEmpty)
                    ListTile(
                      title: Text(
                        appText(
                          context,
                          'لا توجد صفحات محفوظة بعد.',
                          'No pages saved yet.',
                        ),
                      ),
                    ),
                  for (final entry in entries)
                    ListTile(
                      title: Text(switch (entry) {
                        BookmarkModel bookmark => bookmark.title,
                        ReadingHistoryModel history => appText(
                          context,
                          'صفحة ${history.page}',
                          'Page ${history.page}',
                        ),
                        _ => '',
                      }),
                      trailing: entry is BookmarkModel
                          ? IconButton(
                              tooltip: appText(
                                context,
                                'حذف العلامة',
                                'Remove bookmark',
                              ),
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () async {
                                await ReadingPositionManager.removeBookmark(
                                  entry.page,
                                );
                                if (context.mounted) Navigator.pop(context);
                              },
                            )
                          : null,
                      onTap: () {
                        Navigator.pop(context);
                        _jump(
                          entry is BookmarkModel
                              ? entry.page
                              : (entry as ReadingHistoryModel).page,
                        );
                      },
                    ),
                ],
              ),
            );
          },
        ),
      );
    });
  }

  Future<void> _choosePage(BuildContext context) async {
    final number = await showQuranPageDialog(
      context,
      current: _page,
      pageCount: _pageCount,
    );
    if (number != null && mounted) _jump(number);
  }

  Future<void> _downloadAudio() async {
    if (_downloadClient != null) return;
    final page = _page;
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    setState(() => _downloadClient = client);
    try {
      final store = await RecitationStore.open(await selectedReciter());
      await store.downloadPage(
        MushafLibrary.pages[page]!.map((entry) => entry.verse),
        client,
      );
      if (mounted) {
        _audioStatus(
          'تم حفظ تلاوة الصفحة على الجهاز.',
          'Page recitation saved on this device.',
        );
      }
    } catch (_) {
      if (mounted) {
        _audioStatus(
          'تعذّر التحميل. جرّب عند توفر الإنترنت.',
          'Download unavailable. Try again when connected.',
        );
      }
    } finally {
      client.close(force: true);
      if (mounted) setState(() => _downloadClient = null);
    }
  }

  void _audioStatus(String arabic, String english) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(appText(context, arabic, english))));

  void _stopTracking() {
    unawaited(_indexSub?.cancel());
    unawaited(_completionSub?.cancel());
    _indexSub = null;
    _completionSub = null;
    _activeVerse = null;
    _playlistVerses = const [];
  }

  Future<void> _setRepeat() async {
    final next = _repeat % 3 + 1;
    setState(() => _repeat = next);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setInt('recitation_repeat', next);
    if (_playing) {
      _audioStatus(
        'يسري التكرار عند بدء التلاوة من جديد.',
        'The repeat setting applies the next time you start the recitation.',
      );
    }
  }

  Future<void> _setSpeed(double speed) async {
    setState(() => _speed = speed);
    await _recitation?.setSpeed(speed);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setDouble('recitation_speed', speed);
  }

  Future<void> _setContinuous() async {
    final next = !_continuous;
    setState(() => _continuous = next);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool('recitation_continue', next);
  }

  /// Recite this page from memory. The recitation stops first, since the
  /// microphone would hear it.
  Future<void> _openHifz() async {
    final page = _page;
    await _stopRecitation();
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => HifzScreen(initialPage: page)),
    );
  }

  Future<void> _stopRecitation() async {
    _playback++;
    _stopTracking();
    setState(() => _playing = false);
    await _recitation?.stop();
  }

  /// Lets the reader pick a voice. While reciting, the new voice carries on
  /// from the same verse.
  Future<void> _chooseReciter() async {
    final chosen = await showReciterSheet(context);
    if (chosen == null || !mounted) return;
    setState(() => _reciter = chosen);
    if (!_playing) return;
    final verse = _activeVerse;
    await _stopRecitation();
    if (mounted) await _listen(from: verse);
  }

  /// Explains the pressed [verse], and recites from it when asked.
  Future<void> _openTafsir(int verse) async {
    setState(() => _studiedVerse = verse);
    final from = await showTafsirSheet(
      context,
      number: verse,
      onShown: (verse) => setState(() => _studiedVerse = verse),
    );
    if (!mounted) return;
    setState(() => _studiedVerse = null);
    if (from == null) return;
    if (_playing) await _stopRecitation();
    if (!mounted) return;
    final page = MushafLibrary.verse(from).verse.page;
    if (page != _page) await _jump(page);
    if (mounted) await _listen(from: from);
  }

  /// Starts the page's recitation, or stops it. [from] is the verse to begin
  /// with, by its number in the whole Quran.
  Future<void> _listen({int? from}) async {
    final token = ++_playback;
    if (_playing) {
      _stopTracking();
      setState(() => _playing = false);
      await _recitation?.stop();
      return;
    }
    final page = _page;
    final title = appText(
      context,
      'تلاوة المصحف • صفحة $page',
      'Quran recitation • Page $page',
    );
    final entries = MushafLibrary.pages[page]!;
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    setState(() => _playing = true);
    try {
      final reciter = _reciter = await selectedReciter();
      final store = await RecitationStore.open(reciter);
      final artwork = await recitationArtwork();
      final sources = <AudioSource>[];
      final items = <MediaItem>[];
      final verses = <int>[];
      for (final entry in entries) {
        final file = await store.savedFileFor(entry.verse);
        final source = file != null
            ? AudioSource.file(file.path)
            : AudioSource.uri(store.uriFor(entry.verse));
        for (var i = 0; i < _repeat; i++) {
          sources.add(source);
          verses.add(entry.verse.number);
          items.add(
            MediaItem(
              id: 'verse-${entry.verse.number}-$i',
              title: arabic
                  ? '${entry.surah.name} • الآية ${entry.verse.numberInSurah}'
                  : '${entry.surah.englishName} • Verse ${entry.verse.numberInSurah}',
              artist: arabic ? reciter.nameAr : reciter.nameEn,
              album: arabic ? 'طمأنينة' : 'Tamanina',
              artUri: artwork,
            ),
          );
        }
      }
      if (sources.isEmpty || !mounted || token != _playback) return;
      final player = await RecitationPlayback.instance;
      if (!mounted || token != _playback) return;
      _recitation = player;
      await player.preparePage(
        page: page,
        title: title,
        sources: sources,
        items: items,
        start: from == null ? 0 : math.max(0, verses.indexOf(from)),
      );
      if (!mounted || token != _playback) return;
      await player.setSpeed(_speed);
      if (!mounted || token != _playback) return;
      _stopTracking();
      _playlistVerses = verses;
      _indexSub = player.currentIndex.listen((index) {
        if (!mounted || token != _playback || index == null) return;
        if (index < _playlistVerses.length) {
          setState(() => _activeVerse = _playlistVerses[index]);
        }
      });
      _completionSub = player.completions.listen((_) {
        if (mounted && token == _playback) {
          unawaited(_continueToNextPage(token));
        }
      });
      await _recitationState?.cancel();
      if (!mounted || token != _playback) return;
      _recitationState = player.playbackState.listen((state) {
        if (mounted &&
            token == _playback &&
            _playing &&
            state.processingState == AudioProcessingState.idle &&
            !player.hasPage) {
          setState(() {
            _playing = false;
            _activeVerse = null;
          });
        }
      });
      await player.play();
    } catch (_) {
      if (mounted && token == _playback) {
        await _recitation?.stop();
        if (mounted && token == _playback) {
          _audioStatus(
            'تعذّر تشغيل التلاوة. حمّل الصوت عند توفر الإنترنت.',
            'Recitation unavailable. Download the audio when connected.',
          );
        }
      }
    } finally {
      if (mounted && token == _playback && _recitation?.hasPage != true) {
        setState(() => _playing = false);
      }
    }
  }

  /// After the last verse of a page, turns to the next page and keeps reciting.
  Future<void> _continueToNextPage(int token) async {
    if (!_continuous || _page >= _pageCount || token != _playback) {
      if (mounted && token == _playback) {
        setState(() {
          _playing = false;
          _activeVerse = null;
        });
      }
      return;
    }
    _pages?.jumpToPage(_page); // index of the next page
    await Future<void>.delayed(const Duration(milliseconds: 250));
    if (!mounted) return;
    await _listen();
  }

  @override
  void dispose() {
    // The last page is never turned.
    if (_page == _pageCount) _finishPage(_page);
    _pages?.dispose();
    _downloadClient?.close(force: true);
    unawaited(_recitationState?.cancel());
    _stopTracking();
    if (_playing) unawaited(_recitation?.stop());
    super.dispose();
  }

  Future<void> _cycleTheme() async {
    final next = switch (_settings.readingTheme) {
      'light' => 'cream',
      'cream' => 'dark',
      _ => 'light',
    };
    await MushafSettings.setReadingTheme(next);
    if (mounted) {
      setState(() {
        _settings = _settings.copyWith(
          readingTheme: next,
          darkMode: next == 'dark',
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: _initialization,
    builder: (context, snapshot) {
      final ready = _pages != null;
      final appTheme = Theme.of(context);
      final readerTheme = ready
          ? AppTheme.readingTheme(appTheme, _settings.readingTheme)
          : appTheme;
      final screen = Builder(
        builder: (context) => _readerScaffold(
          context,
          ready: ready,
          hasError: snapshot.hasError,
          appIsDark: appTheme.brightness == Brightness.dark,
        ),
      );
      return Theme(
        data: readerTheme,
        // The reading theme can differ from the app's.
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: AppTheme.systemBars(
            readerTheme.brightness,
            readerTheme.scaffoldBackgroundColor,
          ),
          child: screen,
        ),
      );
    },
  );

  Widget _readerScaffold(
    BuildContext context, {
    required bool ready,
    required bool hasError,
    required bool appIsDark,
  }) {
    return Scaffold(
      appBar: _showBars
          ? AppBar(
              leadingWidth: 48,
              titleSpacing: 4,
              title: FittedBox(
                alignment: AlignmentDirectional.centerStart,
                fit: BoxFit.scaleDown,
                child: Text(appText(context, 'المصحف', 'Mushaf')),
              ),
              actions: [
                if (ready) ...[
                  // زر ملء الشاشة للقراءة الممتعة والمستمرة
                  IconButton(
                    tooltip: appText(
                      context,
                      'ملء الشاشة للقراءة',
                      'Full screen reading',
                    ),
                    icon: const Icon(Icons.fullscreen_rounded),
                    onPressed: _toggleReadingBars,
                  ),
                  // زر ضبط مظهر القراءة وحجم الخط المباشر
                  IconButton(
                    tooltip: appText(
                      context,
                      'خيارات الخط والمظهر',
                      'Appearance & font',
                    ),
                    icon: const Icon(Icons.format_size_rounded),
                    onPressed: () =>
                        _openQuickAppearance(context, appIsDark: appIsDark),
                  ),
                  IconButton(
                    tooltip: appText(context, 'أدوات الصفحة', 'Page tools'),
                    icon: const Icon(Icons.more_horiz_rounded),
                    onPressed: () =>
                        _showPageTools(context, appIsDark: appIsDark),
                  ),
                ],
              ],
            )
          : null,
      body: SafeArea(
        top: !_showBars,
        bottom: !ready || !_showBars,
        child: hasError
            ? Center(
                child: OutlinedButton(
                  onPressed: () => setState(() {
                    _initialization = _load();
                  }),
                  child: Text(
                    appText(context, 'إعادة تحميل المصحف', 'Reload Quran'),
                  ),
                ),
              )
            : !ready
            ? const ListSkeleton(rows: 7)
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!_showBars)
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: TextButton.icon(
                          onPressed: _toggleReadingBars,
                          icon: const Icon(Icons.fullscreen_exit_rounded),
                          label: Text(
                            appText(context, 'إظهار الأشرطة', 'Show bars'),
                          ),
                        ),
                      ),
                    ),
                  Expanded(
                    child: ContentFrame(
                      maxWidth: 780,
                      child: PageView.builder(
                        controller: _pages,
                        itemCount: _pageCount,
                        onPageChanged: (index) {
                          if (_page == index + 1) return;
                          if (index == _page) _finishPage(_page);
                          setState(() {
                            _page = index + 1;
                            _anchorSurah = null;
                            _anchorVerse = null;
                            _initialScroll = 0;
                            _playing = false;
                            _activeVerse = null;
                          });
                          _stopTracking();
                          _playback++;
                          unawaited(_recitation?.stop());
                          _remember(_page);
                        },
                        itemBuilder: (context, index) =>
                            _buildPage(context, index + 1),
                      ),
                    ),
                  ),
                ],
              ),
      ),
      bottomNavigationBar: ready && (_showBars || _playing)
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_playing && _activeVerse != null) _recitationBar(context),
                if (_showBars) _readerControls(context),
              ],
            )
          : null,
    );
  }

  Widget _recitationBar(BuildContext context) {
    final player = _recitation;
    final entry = MushafLibrary.pages[_page]!
        .where((entry) => entry.verse.number == _activeVerse)
        .firstOrNull;
    if (player == null || entry == null) return const SizedBox.shrink();
    return RecitationBar(
      player: player,
      surahName: appText(context, entry.surah.name, entry.surah.englishName),
      ayah: entry.verse.numberInSurah,
      verseText: MushafLibrary.keepPauses(entry.verse.text),
      repeat: _repeat,
      continuous: _continuous,
      speed: _speed,
      reciter: switch (_reciter) {
        final reciter? => appText(context, reciter.nameAr, reciter.nameEn),
        null => '',
      },
      onReciter: _chooseReciter,
      onRepeat: _setRepeat,
      onSpeed: _setSpeed,
      onContinuous: _setContinuous,
      onStop: _stopRecitation,
    );
  }

  Widget _readerControls(BuildContext context) => SafeArea(
    top: false,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          tooltip: appText(context, 'الصفحة السابقة', 'Previous page'),
          onPressed: _page > 1 ? () => _jump(_page - 1) : null,
          icon: Icon(appChevron(context, backwards: true)),
        ),
        Flexible(
          child: TextButton(
            onPressed: () => _choosePage(context),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 4),
            ),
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
          onPressed: _page < _pageCount ? () => _jump(_page + 1) : null,
          icon: Icon(appChevron(context)),
        ),
        IconButton(
          tooltip: appText(context, 'احفظ الصفحة', 'Bookmark page'),
          icon: const Icon(Icons.bookmark_add_outlined),
          onPressed: () async {
            final page = _page;
            await ReadingPositionManager.addBookmark(
              page,
              appText(context, 'صفحة $page', 'Page $page'),
            );
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    appText(context, 'تم حفظ العلامة', 'Bookmark saved'),
                  ),
                ),
              );
            }
          },
        ),
      ],
    ),
  );

  static const _surahBannerHeight = 44.0;

  static EdgeInsets _surahBannerMargin(bool firstOnPage) =>
      EdgeInsets.only(top: firstOnPage ? 0 : 10, bottom: 8);

  Widget _buildSurahBanner({
    required BuildContext context,
    required Surahs surah,
    required Color gold,
    required bool isFirstOnPage,
    required Key? key,
  }) => Padding(
    key: key,
    padding: _surahBannerMargin(isFirstOnPage),
    child: Container(
      height: _surahBannerHeight,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: gold.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: gold.withValues(alpha: .45)),
      ),
      alignment: Alignment.center,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          children: [
            Text(
              surah.name,
              style: TextStyle(
                fontFamily: 'Amiri',
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: gold,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              appText(
                context,
                'آيَاتُهَا ${_arabicDigits(surah.ayahs.length)}',
                '${surah.ayahs.length} verses',
              ),
              style: TextStyle(fontSize: 12, color: gold),
            ),
          ],
        ),
      ),
    ),
  );

  /// شريط رأس الصفحة القرآني الأنيق - مستوحى من مصحف المدينة النبوية
  Widget _pageHeader(
    BuildContext context,
    int page,
    List<({Surahs surah, Ayahs verse})> entries,
    ColorScheme scheme,
  ) {
    // في المصحف الحقيقي: الصفحتان الافتتاحيتان (الفاتحة وبداية البقرة)
    // لا تحتويان على شريط رأس في الأعلى؛ الترويسة الزخرفية للسورة هي العنوان الأوحد.
    if (page <= 2) {
      return const SizedBox.shrink();
    }

    final first = entries.first;
    // إذا كانت الصفحة تبدأ بسورة جديدة (الآية 1)، لا نكرر اسم السورة في الشريط العلوي
    // منعاً للتكرار المزدوج الذي نهى عنه المستخدم، وتماشياً مع مصحف المدينة
    final startsWithNewSurah = first.verse.numberInSurah == 1;
    final juz = first.verse.juz;
    final isDark = scheme.brightness == Brightness.dark;
    final gold = isDark ? AppTheme.gold : const Color(0xFF8C642B);
    final border = scheme.outlineVariant;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.surface.withValues(alpha: 0.55),
        border: Border(bottom: BorderSide(color: border, width: 0.7)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // يمين: اسم السورة بالخط العثماني (إذا لم تكن السورة تبدأ في رأس الصفحة)
          Flexible(
            child: startsWithNewSurah
                ? Text(
                    '— ❖ —',
                    style: TextStyle(
                      fontSize: 11,
                      color: gold.withValues(alpha: 0.5),
                    ),
                  )
                : Text(
                    first.surah.name,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: gold,
                    ),
                  ),
          ),
          // حلية إسلامية في المنتصف
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              '— ❖ —',
              style: TextStyle(
                fontSize: 10,
                color: gold.withValues(alpha: 0.55),
              ),
            ),
          ),
          // يسار: رقم الجزء
          Flexible(
            child: Text(
              appText(context, 'الجزء $juz', 'Juz $juz'),
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPage(BuildContext context, int page) {
    if (_settings.printLayout && (_anchorVerse == null || page != _page)) {
      return PrintedMushafPage(
        key: ValueKey(page),
        page: page,
        warmPaper: _settings.readingTheme == 'cream',
        onTap: _toggleReadingBars,
        onVerse: _openTafsir,
        activeVerse: page == _page ? _studiedVerse ?? _activeVerse : null,
      );
    }

    final entries = MushafLibrary.pages[page]!;
    final font = switch (_settings.fontFamily) {
      'Scheherazade' => 'Scheherazade New',
      'NotoNaskhArabic' => 'Noto Naskh Arabic',
      final family => family,
    };
    final scheme = Theme.of(context).colorScheme;
    final gold = scheme.brightness == Brightness.dark
        ? AppTheme.gold
        : const Color(0xFF8C642B);
    final opening = page == 1;
    final alignment = page <= 2 ? TextAlign.center : TextAlign.justify;
    final baseStyle = TextStyle(
      fontFamily: font,
      fontFamilyFallback: const ['Amiri'],
      fontSize: _settings.fontSize,
      height: _settings.lineHeight,
      color: scheme.onSurface,
    );

    final groups = <List<({Surahs surah, Ayahs verse})>>[];
    for (final entry in entries) {
      if (groups.isEmpty || entry.verse.numberInSurah == 1) groups.add([]);
      groups.last.add(entry);
    }
    final sections = [
      for (final group in groups)
        (
          surah: group.first.surah,
          startsSurah: group.first.verse.numberInSurah == 1,
          hasBasmala:
              group.first.verse.numberInSurah == 1 &&
              group.first.surah.number != 1 &&
              group.first.surah.number != 9 &&
              _settings.showBasmala,
          hasAnchor:
              page == _page &&
              _anchorSurah == null &&
              group.any((entry) => entry.verse.number == _anchorVerse),
          numbers: [for (final entry in group) entry.verse.number],
          verses: TextSpan(
            children: [
              for (final (index, entry) in group.indexed) ...[
                quranSpan(
                  MushafLibrary.verseText(entry.surah, entry.verse),
                  style: entry.verse.number == (_studiedVerse ?? _activeVerse)
                      ? TextStyle(
                          backgroundColor: gold.withValues(
                            alpha: scheme.brightness == Brightness.dark
                                ? 0.5
                                : 0.42,
                          ),
                        )
                      : entry.verse.number == _anchorVerse
                      ? TextStyle(backgroundColor: scheme.secondaryContainer)
                      : null,
                ),
                TextSpan(
                  text: '\u00A0﴿${_arabicDigits(entry.verse.numberInSurah)}﴾',
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    color: gold,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (index < group.length - 1)
                  TextSpan(text: opening ? '\n' : ' '),
              ],
            ],
          ),
        ),
    ];

    const basmalaPadding = 6.0;
    final basmala = TextSpan(text: MushafLibrary.basmala);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _pageHeader(context, page, entries, scheme),
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _toggleReadingBars,
            child: _MushafScroll(
              key: ValueKey(page),
              page: page,
              initialOffset: page == _page ? _initialScroll : 0,
              builder: (context, space) {
                var style = baseStyle;
                if (_settings.autoFit) {
                  var textHeight = space.height;
                  for (final (index, section) in sections.indexed) {
                    if (section.startsSurah) {
                      textHeight -=
                          _surahBannerHeight +
                          _surahBannerMargin(index == 0).vertical;
                    }
                    if (section.hasBasmala) textHeight -= basmalaPadding;
                  }
                  final defaults = DefaultTextStyle.of(context);
                  final fitted = fitMushafText(
                    style: defaults.style.merge(baseStyle),
                    textScaler: MediaQuery.textScalerOf(context),
                    textHeightBehavior: defaults.textHeightBehavior,
                    textAlign: alignment,
                    paragraphs: [
                      for (final section in sections) ...[
                        if (section.hasBasmala) basmala,
                        section.verses,
                      ],
                    ],
                    space: Size(space.width, textHeight),
                    opening: opening,
                  );
                  style = baseStyle.copyWith(
                    fontSize: fitted.fontSize! * _settings.fontScale,
                    height: fitted.height,
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (index, section) in sections.indexed) ...[
                      if (section.startsSurah)
                        _buildSurahBanner(
                          context: context,
                          surah: section.surah,
                          gold: gold,
                          isFirstOnPage: index == 0,
                          key:
                              section.surah.number == _anchorSurah &&
                                  page == _page
                              ? _verseKey
                              : null,
                        ),
                      if (section.hasBasmala)
                        Padding(
                          padding: const EdgeInsets.only(
                            bottom: basmalaPadding,
                          ),
                          child: Text.rich(
                            basmala,
                            textDirection: TextDirection.rtl,
                            textAlign: TextAlign.center,
                            style: style.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      _VersePress(
                        verses: section.numbers,
                        onVerse: _openTafsir,
                        child: Text.rich(
                          section.verses,
                          key: section.hasAnchor ? _verseKey : null,
                          textAlign: alignment,
                          textDirection: TextDirection.rtl,
                          style: style,
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  /// نافذة تخصيص القراءة السريعة والمباشرة
  Future<void> _openQuickAppearance(
    BuildContext context, {
    required bool appIsDark,
  }) async {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final gold = isDark ? AppTheme.gold : const Color(0xFF8C642B);

    await showAppSheet<void>(
      context,
      (_) => StatefulBuilder(
        builder: (context, setSheetState) {
          final currentTheme = _settings.readingTheme;

          void updateFontSize(double size) {
            final value = size.clamp(
              MushafSettings.minFontSize,
              MushafSettings.maxFontSize,
            );
            setState(() => _settings = _settings.copyWith(fontSize: value));
            setSheetState(() {});
          }

          void stepFontSize(double step) {
            updateFontSize(_settings.fontSize + step);
            unawaited(MushafSettings.setFontSize(_settings.fontSize));
          }

          return SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                bottom: MediaQuery.of(context).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppSheetHeading(
                      title: appText(
                        context,
                        'تخصيص القراءة',
                        'Reading appearance',
                      ),
                      horizontalPadding: 0,
                      trailing: IconButton(
                        tooltip: appText(context, 'إغلاق', 'Close'),
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ),

                    if (!appIsDark) ...[
                      // 1. سمة القراءة (نهاري - ورقي دافئ - ليلي)
                      Text(
                        appText(context, 'نمط العرض والسمة', 'Reading theme'),
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          _themeCard(
                            context: context,
                            id: 'light',
                            title: appText(context, 'نهاري', 'Light'),
                            bg: const Color(0xFFFFFFFF),
                            border: const Color(0xFFD4AF37),
                            text: const Color(0xFF1E242B),
                            icon: Icons.light_mode_rounded,
                            selected: currentTheme == 'light',
                            onTap: () async {
                              await MushafSettings.setReadingTheme('light');
                              setState(() {
                                _settings = _settings.copyWith(
                                  readingTheme: 'light',
                                  darkMode: false,
                                );
                              });
                              setSheetState(() {});
                            },
                          ),
                          const SizedBox(width: 10),
                          _themeCard(
                            context: context,
                            id: 'cream',
                            title: appText(context, 'ورقي دافئ', 'Warm paper'),
                            bg: const Color(0xFFFAF6ED),
                            border: const Color(0xFFC79848),
                            text: const Color(0xFF22262E),
                            icon: Icons.auto_stories_rounded,
                            selected: currentTheme == 'cream',
                            onTap: () async {
                              await MushafSettings.setReadingTheme('cream');
                              setState(() {
                                _settings = _settings.copyWith(
                                  readingTheme: 'cream',
                                  darkMode: false,
                                );
                              });
                              setSheetState(() {});
                            },
                          ),
                          const SizedBox(width: 10),
                          _themeCard(
                            context: context,
                            id: 'dark',
                            title: appText(context, 'ليلي فاخر', 'Dark night'),
                            bg: AppTheme.night,
                            border: AppTheme.gold,
                            text: AppColors.textOnSurfaceDark,
                            icon: Icons.dark_mode_rounded,
                            selected: currentTheme == 'dark',
                            onTap: () async {
                              await MushafSettings.setReadingTheme('dark');
                              setState(() {
                                _settings = _settings.copyWith(
                                  readingTheme: 'dark',
                                  darkMode: true,
                                );
                              });
                              setSheetState(() {});
                            },
                          ),
                        ],
                      ),

                      const SizedBox(height: 18),
                    ],

                    MushafLayoutSwitch(
                      printLayout: _settings.printLayout,
                      onChanged: (enabled) {
                        setState(() {
                          _settings = _settings.copyWith(printLayout: enabled);
                          if (enabled) _anchorVerse = null;
                        });
                        setSheetState(() {});
                        unawaited(MushafSettings.setPrintLayout(enabled));
                      },
                    ),

                    if (!_settings.printLayout) ...[
                      // 2. حجم الخط مع ملاءمة الصفحة للشاشة
                      Row(
                        children: [
                          Text(
                            appText(context, 'حجم الخط', 'Font size'),
                            style: theme.textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: gold.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: gold.withValues(alpha: 0.3),
                              ),
                            ),
                            child: Text(
                              _settings.fontSizeLabel,
                              style: TextStyle(
                                color: gold,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          IconButton.filledTonal(
                            icon: const Text(
                              'A-',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                            onPressed:
                                _settings.fontSize > MushafSettings.minFontSize
                                ? () => stepFontSize(-1)
                                : null,
                          ),
                          Expanded(
                            child: Slider(
                              value: _settings.fontSize.clamp(
                                MushafSettings.minFontSize,
                                MushafSettings.maxFontSize,
                              ),
                              min: MushafSettings.minFontSize,
                              max: MushafSettings.maxFontSize,
                              divisions:
                                  (MushafSettings.maxFontSize -
                                          MushafSettings.minFontSize)
                                      .toInt(),
                              activeColor: gold,
                              onChanged: updateFontSize,
                              onChangeEnd: MushafSettings.setFontSize,
                            ),
                          ),
                          IconButton.filledTonal(
                            icon: const Text(
                              'A+',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                            onPressed:
                                _settings.fontSize < MushafSettings.maxFontSize
                                ? () => stepFontSize(1)
                                : null,
                          ),
                        ],
                      ),

                      // 3. خيار ملاءمة الصفحة للشاشة تلقائياً
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _settings.autoFit,
                        activeThumbColor: gold,
                        title: Text(
                          appText(
                            context,
                            'ملاءمة أسطر الصفحة للشاشة',
                            'Fit page lines to screen',
                          ),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          appText(
                            context,
                            'يكبّر الآيات حسب مساحة الشاشة. يمكنك التمرير بعد زيادة حجم الخط.',
                            'Fills the reading area. Scroll when you increase text size.',
                          ),
                          style: TextStyle(
                            fontSize: 11.5,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        onChanged: (val) async {
                          await MushafSettings.setAutoFit(val);
                          setState(
                            () => _settings = _settings.copyWith(autoFit: val),
                          );
                          setSheetState(() {});
                        },
                      ),

                      const SizedBox(height: 8),

                      // 4. نوع الخط القرآني
                      Text(
                        appText(context, 'نوع الخط القرآني', 'Arabic font'),
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final font in MushafSettings.supportedFonts)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  label: Text(
                                    MushafSettings.fontDisplayNames[font] ??
                                        font,
                                    style: TextStyle(
                                      fontFamily: font == 'Scheherazade'
                                          ? 'Scheherazade New'
                                          : font,
                                      fontSize: 14,
                                    ),
                                  ),
                                  selected: _settings.fontFamily == font,
                                  selectedColor: gold.withValues(alpha: 0.22),
                                  side: BorderSide(
                                    color: _settings.fontFamily == font
                                        ? gold
                                        : theme.colorScheme.outlineVariant,
                                  ),
                                  onSelected: (_) async {
                                    await MushafSettings.setFontFamily(font);
                                    setState(
                                      () => _settings = _settings.copyWith(
                                        fontFamily: font,
                                      ),
                                    );
                                    setSheetState(() {});
                                  },
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _themeCard({
    required BuildContext context,
    required String id,
    required String title,
    required Color bg,
    required Color border,
    required Color text,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected
                  ? border
                  : Theme.of(context).colorScheme.outlineVariant,
              width: selected ? 2.0 : 0.8,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: border.withValues(alpha: 0.25),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 22,
                color: selected ? border : border.withValues(alpha: .75),
              ),
              const SizedBox(height: 6),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: text,
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                ),
              ),
              if (selected) ...[
                const SizedBox(height: 4),
                Icon(Icons.check_circle_rounded, size: 14, color: border),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _arabicDigits(int number) => number
      .toString()
      .split('')
      .map((digit) => '٠١٢٣٤٥٦٧٨٩'[int.parse(digit)])
      .join();
}

/// Turns a long press on a paragraph of verses into the verse under the finger.
class _VersePress extends StatelessWidget {
  const _VersePress({
    required this.verses,
    required this.onVerse,
    required this.child,
  });

  /// The numbers of the verses in [child], in order. Each one ends with the
  /// only `﴾` it contains.
  final List<int> verses;
  final ValueChanged<int> onVerse;
  final Text child;

  int? _verseAt(BuildContext context, Offset point) {
    RenderParagraph? paragraph;
    void find(RenderObject object) {
      if (object is RenderParagraph) {
        paragraph = object;
      } else {
        object.visitChildren(find);
      }
    }

    context.findRenderObject()?.visitChildren(find);
    if (paragraph == null) return null;
    final offset = paragraph!.getPositionForOffset(point).offset;
    final before = child.textSpan!.toPlainText().substring(0, offset);
    final index = '﴾'.allMatches(before).length;
    return verses[index.clamp(0, verses.length - 1)];
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    onLongPressStart: (details) {
      final verse = _verseAt(context, details.localPosition);
      if (verse == null) return;
      Feedback.forLongPress(context);
      onVerse(verse);
    },
    child: child,
  );
}

class _MushafScroll extends StatefulWidget {
  const _MushafScroll({
    super.key,
    required this.page,
    required this.initialOffset,
    required this.builder,
  });

  final int page;
  final double initialOffset;
  final Widget Function(BuildContext, Size) builder;

  @override
  State<_MushafScroll> createState() => _MushafScrollState();
}

class _MushafScrollState extends State<_MushafScroll> {
  late final _scroll = ScrollController(
    initialScrollOffset: widget.initialOffset,
  );

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollEndNotification>(
        onNotification: (event) {
          if (event.depth == 0 && event.metrics.axis == Axis.vertical) {
            unawaited(
              ReadingPositionManager.saveScrollPosition(
                widget.page,
                event.metrics.pixels,
              ),
            );
          }
          return false;
        },
        child: LayoutBuilder(
          builder: (context, constraints) {
            final theme = Theme.of(context);
            final isDark = theme.brightness == Brightness.dark;
            final gold = isDark ? AppTheme.gold : const Color(0xFF8C642B);

            const margin = EdgeInsets.fromLTRB(6, 4, 6, 4);
            const inset = EdgeInsets.fromLTRB(10, 8, 10, 8);
            final space = Size(
              (constraints.maxWidth - margin.horizontal - inset.horizontal)
                  .clamp(0.0, double.infinity),
              (constraints.maxHeight - margin.vertical - inset.vertical).clamp(
                0.0,
                double.infinity,
              ),
            );
            return SingleChildScrollView(
              controller: _scroll,
              physics: const ClampingScrollPhysics(),
              padding: margin,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: gold.withValues(alpha: isDark ? 0.22 : 0.16),
                    width: 0.8,
                  ),
                ),
                child: Padding(
                  padding: inset,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: space.height),
                    child: widget.builder(context, space),
                  ),
                ),
              ),
            );
          },
        ),
      );
}

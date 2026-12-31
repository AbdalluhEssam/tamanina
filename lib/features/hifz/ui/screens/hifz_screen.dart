import 'dart:async';

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/tamanina_ui.dart';
import '../../../quran/data/services/mushaf_library.dart';
import '../../../quran/data/services/mushaf_settings.dart';
import '../../../quran/data/services/reading_position_manager.dart';
import '../../data/hifz_audio.dart';
import '../../data/hifz_lexicon.dart';
import '../../data/hifz_progress_store.dart';
import '../../data/hifz_speech.dart';
import '../cubit/hifz_cubit.dart';
import '../cubit/hifz_state.dart';
import '../widgets/hifz_controls.dart';
import '../widgets/hifz_page_text.dart';
import '../widgets/hifz_sheets.dart';
import '../widgets/hifz_style.dart';

/// Recite a page from memory: the words are hidden and appear as the speech
/// recognizer hears them, and mistakes are marked so the right reading can be
/// heard.
class HifzScreen extends StatefulWidget {
  const HifzScreen({
    super.key,
    this.initialPage,
    this.speech,
    this.audio,
    this.store,
  });

  final int? initialPage;

  /// Replace the system speech recognizer, the recording player or the stored
  /// results. For tests.
  final HifzSpeech? speech;
  final HifzClipPlayer? audio;
  final HifzStore? store;

  @override
  State<HifzScreen> createState() => _HifzScreenState();
}

class _Boot {
  const _Boot(this.store, this.settings, this.page);

  final HifzStore store;
  final MushafSettingsData settings;
  final int page;
}

class _HifzScreenState extends State<HifzScreen> {
  late final Future<_Boot> _boot = _open();

  Future<_Boot> _open() async {
    final store = widget.store ?? await HifzStore.open();
    final settings = await MushafSettings.getAllSettings();
    final page =
        widget.initialPage ??
        store.lastPage ??
        await ReadingPositionManager.getCurrentPage();
    return _Boot(store, settings, page.clamp(1, 604));
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<_Boot>(
    future: _boot,
    builder: (context, snapshot) {
      final boot = snapshot.data;
      if (boot == null) {
        return Scaffold(
          appBar: AppBar(
            title: Text(appText(context, 'اختبار الحفظ', 'Recitation test')),
          ),
          body: snapshot.hasError
              ? Center(
                  child: Text(
                    appText(
                      context,
                      'تعذّر فتح الاختبار.',
                      'The test could not be opened.',
                    ),
                  ),
                )
              : const ListSkeleton(rows: 6),
        );
      }
      return BlocProvider(
        create: (_) => HifzCubit(
          speech: widget.speech ?? SystemHifzSpeech(),
          audio: widget.audio ?? HifzAudio(),
          store: boot.store,
          page: boot.page,
        )..load(),
        child: Theme(
          data: AppTheme.readingTheme(
            Theme.of(context),
            boot.settings.readingTheme,
          ),
          child: _HifzView(settings: boot.settings),
        ),
      );
    },
  );
}

class _HifzView extends StatefulWidget {
  const _HifzView({required this.settings});

  final MushafSettingsData settings;

  @override
  State<_HifzView> createState() => _HifzViewState();
}

class _HifzViewState extends State<_HifzView> with WidgetsBindingObserver {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The microphone must not stay open behind another app.
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      unawaited(context.read<HifzCubit>().stop());
    }
  }

  TextStyle _textStyle(HifzPalette palette) {
    final settings = widget.settings;
    final family = switch (settings.fontFamily) {
      'Scheherazade' => 'Scheherazade New',
      'NotoNaskhArabic' => 'Noto Naskh Arabic',
      final other => other,
    };
    return TextStyle(
      fontFamily: family,
      fontFamilyFallback: const ['Amiri'],
      fontSize: (settings.fontSize * 1.2).clamp(22.0, 34.0),
      height: settings.lineHeight.clamp(1.7, 2.4),
      color: palette.ink,
    );
  }

  Future<void> _toggle(HifzCubit cubit) async {
    if (!cubit.state.listening && cubit.needsExplanation) {
      if (!await showHifzExplanation(context) || !mounted) return;
      await cubit.markExplained();
    }
    if (mounted) await cubit.toggle();
  }

  Future<void> _openWord(
    HifzCubit cubit,
    HifzWord word,
    HifzPalette palette,
    TextStyle style,
  ) async {
    cubit.prepareWord(word);
    await cubit.stop();
    if (!mounted) return;
    await showHifzWordSheet(
      context,
      cubit: cubit,
      word: word,
      palette: palette,
      textStyle: style,
    );
    await cubit.stopAudio();
  }

  Future<void> _confirmReset(HifzCubit cubit) async {
    if (cubit.state.resolved == 0) return;
    final agreed = await showAppPrompt(
      context,
      icon: Icons.restart_alt_rounded,
      title: appText(context, 'إعادة الصفحة؟', 'Start the page over?'),
      body: appText(
        context,
        'ستُخفى كل الكلمات من جديد.',
        'All the words will be hidden again.',
      ),
      action: appText(context, 'أعد', 'Start over'),
      cancel: appText(context, 'إلغاء', 'Cancel'),
    );
    if (agreed == true && mounted) await cubit.reset();
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<HifzCubit>();
    final palette = HifzPalette.of(
      context,
      warmPaper: widget.settings.readingTheme == 'cream',
    );
    final style = _textStyle(palette);
    final theme = Theme.of(context);

    return MultiBlocListener(
      listeners: [
        BlocListener<HifzCubit, HifzState>(
          listenWhen: (a, b) => a.summary == null && b.summary != null,
          listener: (context, state) {
            final content = state.content;
            if (content == null) return;
            showHifzSummarySheet(
              context,
              cubit: cubit,
              summary: state.summary!,
              content: content,
              palette: palette,
              textStyle: style,
              onReview: (word) => _openWord(cubit, word, palette, style),
            ).whenComplete(cubit.dismissSummary);
          },
        ),
        BlocListener<HifzCubit, HifzState>(
          listenWhen: (a, b) =>
              a.problem != b.problem &&
              b.problem == HifzProblem.audioUnavailable,
          listener: (context, state) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  appText(
                    context,
                    'تعذّر تشغيل الصوت. تحقق من الاتصال بالإنترنت أو حمّل صوت الصفحة من المصحف.',
                    'The recitation could not be played. Check your connection or download the page audio from the Mushaf.',
                  ),
                ),
              ),
            );
            cubit.dismissProblem();
          },
        ),
      ],
      child: BlocBuilder<HifzCubit, HifzState>(
        builder: (context, state) {
          final content = state.content;
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: AppTheme.systemBars(theme.brightness, palette.paper),
            child: Scaffold(
              backgroundColor: palette.dark
                  ? theme.colorScheme.surface
                  : palette.paper,
              appBar: AppBar(
                backgroundColor: palette.paper,
                surfaceTintColor: Colors.transparent,
                title: _Title(state: state),
                actions: [
                  IconButton(
                    tooltip: appText(context, 'إعادة الصفحة', 'Start over'),
                    onPressed: content == null
                        ? null
                        : () => _confirmReset(cubit),
                    icon: const Icon(Icons.restart_alt_rounded),
                  ),
                  IconButton(
                    tooltip: appText(context, 'الإعدادات', 'Settings'),
                    onPressed: () =>
                        showHifzSettingsSheet(context, cubit: cubit),
                    icon: const Icon(Icons.tune_rounded),
                  ),
                ],
              ),
              body: SafeArea(
                top: false,
                child: Column(
                  children: [
                    _PageBar(state: state, cubit: cubit),
                    Expanded(
                      child: content == null
                          ? state.problem == HifzProblem.loadFailed
                                ? Center(
                                    child: FilledButton(
                                      onPressed: cubit.load,
                                      child: Text(
                                        appText(
                                          context,
                                          'إعادة المحاولة',
                                          'Try again',
                                        ),
                                      ),
                                    ),
                                  )
                                : const ListSkeleton(rows: 7)
                          : ContentFrame(
                              maxWidth: 780,
                              child: SingleChildScrollView(
                                controller: _scroll,
                                padding: const EdgeInsets.fromLTRB(
                                  18,
                                  8,
                                  18,
                                  24,
                                ),
                                child: HifzPageText(
                                  key: ValueKey(content.page),
                                  content: content,
                                  states: state.states,
                                  palette: palette,
                                  textStyle: style,
                                  listening: state.listening,
                                  next: state.next,
                                  hint: state.hint,
                                  playing: state.playing,
                                  basmalaHeard: state.basmalaHeard,
                                  onWordTap: (word) =>
                                      _openWord(cubit, word, palette, style),
                                ),
                              ),
                            ),
                    ),
                    _Panel(
                      state: state,
                      palette: palette,
                      onToggle: () => _toggle(cubit),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title({required this.state});

  final HifzState state;

  @override
  Widget build(BuildContext context) {
    final content = state.content;
    final surahs = content == null
        ? ''
        : {
            for (final section in content.sections) section.surah.name,
          }.join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(appText(context, 'اختبار الحفظ', 'Recitation test')),
        if (surahs.isNotEmpty)
          Text(
            surahs,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              fontFamily: 'Amiri',
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
      ],
    );
  }
}

/// Previous page, the current page (tap to jump) and next page.
class _PageBar extends StatelessWidget {
  const _PageBar({required this.state, required this.cubit});

  final HifzState state;
  final HifzCubit cubit;

  @override
  Widget build(BuildContext context) {
    final page = state.page;
    final previous = state.previous;
    final juz = MushafLibrary.pages[page]?.first.verse.juz;
    final currentPage = appText(
      context,
      'صفحة ${localDigits(context, page)}',
      'Page $page',
    );
    final label = juz == null
        ? currentPage
        : appText(
            context,
            '$currentPage، الجزء ${localDigits(context, juz)}',
            '$currentPage, Juz $juz',
          );
    return Row(
      children: [
        IconButton(
          tooltip: appText(context, 'الصفحة السابقة', 'Previous page'),
          onPressed: page > 1 ? () => cubit.load(page - 1) : null,
          icon: Icon(appChevron(context, backwards: true)),
        ),
        Expanded(
          child: TextButton(
            onPressed: () async {
              final target = await showQuranPageDialog(
                context,
                current: page,
                pageCount: 604,
              );
              if (target != null && target != page && context.mounted) {
                await cubit.load(target);
              }
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label, textAlign: TextAlign.center),
                if (previous != null)
                  Text(
                    appText(
                      context,
                      'آخر نتيجة ${percent(context, previous.last)}',
                      'Last score ${percent(context, previous.last)}',
                    ),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
              ],
            ),
          ),
        ),
        IconButton(
          tooltip: appText(context, 'الصفحة التالية', 'Next page'),
          onPressed: page < 604 ? () => cubit.load(page + 1) : null,
          icon: Icon(appChevron(context)),
        ),
      ],
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({
    required this.state,
    required this.palette,
    required this.onToggle,
  });

  final HifzState state;
  final HifzPalette palette;
  final VoidCallback onToggle;

  String? _status(BuildContext context) {
    if (state.problem == HifzProblem.silence) {
      return appText(
        context,
        'لم يلتقط الميكروفون تلاوة.',
        'No recitation detected.',
      );
    }
    if (state.listening) {
      return appText(
        context,
        'أسمعك، تابع التلاوة',
        'Listening, keep reciting',
      );
    }
    if (state.total > 0 && state.next == null) {
      return appText(context, 'اكتمل تسميع الصفحة', 'Page complete');
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<HifzCubit>();
    final theme = Theme.of(context);
    final ready = state.content != null && state.next != null;
    final problem = state.problem == null
        ? null
        : hifzProblemNotice(
            context,
            state.problem!,
            palette,
            onDismiss: cubit.dismissProblem,
          );
    final status = _status(context);
    final words = state.heard
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();

    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.paper,
        border: Border(
          top: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: ContentFrame(
        maxWidth: 780,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 11, 18, 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (state.total > 0)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      appText(
                        context,
                        '${localDigits(context, state.resolved)} من ${localDigits(context, state.total)} كلمة',
                        '${state.resolved} of ${state.total} words',
                      ),
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (state.stumbled.isNotEmpty)
                      Flexible(
                        child: Text(
                          appText(
                            context,
                            '${localDigits(context, state.stumbled.length)} للمراجعة',
                            '${state.stumbled.length} to review',
                          ),
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: palette.error,
                          ),
                          textAlign: TextAlign.end,
                        ),
                      ),
                  ],
                ),
              if (state.total > 0) ...[
                const SizedBox(height: 6),
                ExcludeSemantics(
                  child: LinearProgressIndicator(
                    value: state.progress,
                    minHeight: 3,
                    borderRadius: BorderRadius.circular(3),
                    color: palette.gold,
                    backgroundColor: palette.veil,
                  ),
                ),
              ],
              AnimatedSize(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 160),
                alignment: Alignment.topCenter,
                child: Column(
                  children: [
                    ?problem,
                    if (state.correction case final index?
                        when state.content != null)
                      HifzCorrection(
                        word: state.content!.words[index],
                        heard: state.heardInstead[index],
                        playing: state.playing == index,
                        palette: palette,
                        onPlay: () => cubit.play(state.content!.words[index]),
                        onAccept: () => cubit.accept(index),
                      ),
                    if (state.offTrack && state.listening)
                      HifzNotice(
                        icon: Icons.explore_off_rounded,
                        palette: palette,
                        message: appText(
                          context,
                          'ما سمعناه لا يطابق الكلمات المنتظرة. ابدأ من الكلمة المحاطة بإطار، أو اضغط كلمة ثم «ابدأ من هنا».',
                          'What we heard does not match the words ahead. Start from the outlined word, or tap a word and choose “Start from here”.',
                        ),
                      ),
                    if (state.showHeard && state.listening && words.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          words.length > 10
                              ? words.sublist(words.length - 10).join(' ')
                              : words.join(' '),
                          textDirection: TextDirection.rtl,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (status != null && problem == null)
                Padding(
                  padding: const EdgeInsets.only(top: 7),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      status,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 10),
              if (ready) HifzMicButton(state: state, onPressed: onToggle),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  Flexible(
                    child: HifzPanelButton(
                      icon: platformIcon(
                        context,
                        Icons.lightbulb_outline_rounded,
                        CupertinoIcons.lightbulb,
                      ),
                      label: state.hint == state.next && state.hint != null
                          ? appText(context, 'أظهر الكلمة', 'Show word')
                          : appText(context, 'تلميح', 'Hint'),
                      onPressed: ready && !state.busy ? cubit.hint : null,
                    ),
                  ),
                  Flexible(
                    child: HifzPanelButton(
                      icon: platformIcon(
                        context,
                        Icons.visibility_outlined,
                        CupertinoIcons.eye,
                      ),
                      label: appText(context, 'اكشف الآية', 'Show verse'),
                      onPressed: ready && !state.busy
                          ? cubit.revealVerse
                          : null,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

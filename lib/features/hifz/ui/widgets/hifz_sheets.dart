import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/quran_text.dart';
import '../../../../core/widgets/tamanina_ui.dart';
import '../../../quran/data/services/mushaf_library.dart';
import '../../data/hifz_lexicon.dart';
import '../../domain/hifz_aligner.dart';
import '../cubit/hifz_cubit.dart';
import '../cubit/hifz_state.dart';
import 'hifz_style.dart';

// --- a word -----------------------------------------------------------------

/// What to do with one word: hear it, try it again, or start from it.
Future<void> showHifzWordSheet(
  BuildContext context, {
  required HifzCubit cubit,
  required HifzWord word,
  required HifzPalette palette,
  required TextStyle textStyle,
}) => showAppSheet<void>(
  context,
  (_) => BlocProvider.value(
    value: cubit,
    child: _WordSheet(word: word, palette: palette, textStyle: textStyle),
  ),
);

class _WordSheet extends StatelessWidget {
  const _WordSheet({
    required this.word,
    required this.palette,
    required this.textStyle,
  });

  final HifzWord word;
  final HifzPalette palette;
  final TextStyle textStyle;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<HifzCubit>();
    final theme = Theme.of(context);
    return BlocBuilder<HifzCubit, HifzState>(
      builder: (context, state) {
        final status = state.states[word.index];
        final heard = state.heardInstead[word.index];
        final playing = state.playing == word.index;
        final wrong = status == HifzWordState.mistake;
        final hidden = status == HifzWordState.hidden;
        final surah = MushafLibrary.surah(word.surah);
        void close() => Navigator.pop(context);

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // The word is the one thing this sheet is about, so it is large.
              Container(
                padding: const EdgeInsets.symmetric(vertical: 20),
                decoration: BoxDecoration(
                  color: (wrong ? palette.error : palette.gold).withValues(
                    alpha: .1,
                  ),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text.rich(
                  hidden && !playing
                      ? TextSpan(
                          text: appText(context, 'كلمة مخفية', 'Hidden word'),
                        )
                      : quranSpan(word.display),
                  textAlign: TextAlign.center,
                  textDirection: hidden && !playing
                      ? Directionality.of(context)
                      : TextDirection.rtl,
                  style: hidden && !playing
                      ? theme.textTheme.titleMedium
                      : textStyle.copyWith(
                          fontSize: 44,
                          height: 1.5,
                          color: wrong ? palette.error : palette.ink,
                        ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                appText(
                  context,
                  '${surah.name} · الآية ${localDigits(context, word.ayah)} · الكلمة ${localDigits(context, word.number)}',
                  '${surah.englishName} · verse ${word.ayah} · word ${word.number}',
                ),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (wrong) ...[
                const SizedBox(height: 12),
                Text(
                  heard != null
                      ? appText(
                          context,
                          'سمعنا: «$heard»',
                          'We heard: “$heard”',
                        )
                      : appText(
                          context,
                          'لم نسمع هذه الكلمة في تلاوتك.',
                          'We did not hear this word in your recitation.',
                        ),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: palette.error,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  appText(
                    context,
                    'قد يخطئ التعرّف الآلي. إن كنتَ نطقتَها صحيحة فاختر «نطقتُها صحيحة».',
                    'Recognition can be wrong. If you said it correctly, choose “I said it right”.',
                  ),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ] else if (state.stumbled.contains(word.index) &&
                  status == HifzWordState.correct) ...[
                const SizedBox(height: 8),
                Text(
                  state.assisted.contains(word.index)
                      ? appText(
                          context,
                          'أظهرناها لك بتلميح.',
                          'You needed a hint for this word.',
                        )
                      : appText(
                          context,
                          'أخطأتَ فيها قبل أن تصيب.',
                          'You slipped on this word before getting it right.',
                        ),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: playing || state.busy
                    ? null
                    : () => cubit.play(word),
                icon: playing
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2.2),
                      )
                    : const Icon(Icons.volume_up_rounded),
                label: Text(
                  wrong
                      ? appText(
                          context,
                          'استمع للنطق الصحيح',
                          'Hear the correct reading',
                        )
                      : appText(context, 'استمع للكلمة', 'Hear the word'),
                ),
              ),
              if (!word.hasWordAudio)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    appText(
                      context,
                      'سيُشغَّل صوت الآية كاملة لهذه الكلمة.',
                      'The whole verse will play for this word.',
                    ),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              const SizedBox(height: 8),
              if (wrong) ...[
                OutlinedButton.icon(
                  onPressed: () {
                    close();
                    cubit.retry(word.index);
                  },
                  icon: const Icon(Icons.replay_rounded),
                  label: Text(appText(context, 'أعد المحاولة', 'Try again')),
                ),
                TextButton(
                  onPressed: () {
                    close();
                    cubit.accept(word.index);
                  },
                  child: Text(
                    appText(context, 'نطقتُها صحيحة', 'I said it right'),
                  ),
                ),
              ] else if (hidden) ...[
                OutlinedButton.icon(
                  onPressed: () {
                    close();
                    cubit.startFrom(word.index);
                  },
                  icon: const Icon(Icons.flag_outlined),
                  label: Text(
                    appText(context, 'ابدأ من هنا', 'Start from here'),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    close();
                    cubit.showWord(word.index);
                  },
                  child: Text(appText(context, 'أظهر الكلمة', 'Show the word')),
                ),
              ] else
                OutlinedButton.icon(
                  onPressed: () {
                    close();
                    cubit.retry(word.index);
                  },
                  icon: const Icon(Icons.replay_rounded),
                  label: Text(
                    appText(context, 'سمّعها مرة أخرى', 'Recite it again'),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

// --- result -----------------------------------------------------------------

Future<void> showHifzSummarySheet(
  BuildContext context, {
  required HifzCubit cubit,
  required HifzSummary summary,
  required HifzPageContent content,
  required HifzPalette palette,
  required TextStyle textStyle,
  required ValueChanged<HifzWord> onReview,
}) => showAppSheet<void>(
  context,
  (sheetContext) => _Summary(
    summary: summary,
    content: content,
    palette: palette,
    textStyle: textStyle,
    onReview: onReview,
    onAgain: () {
      Navigator.pop(sheetContext);
      cubit.reset();
    },
    onNext: summary.page < 604
        ? () {
            Navigator.pop(sheetContext);
            cubit.load(summary.page + 1);
          }
        : null,
    onClose: () => Navigator.pop(sheetContext),
  ),
);

class _Summary extends StatelessWidget {
  const _Summary({
    required this.summary,
    required this.content,
    required this.palette,
    required this.textStyle,
    required this.onReview,
    required this.onAgain,
    required this.onNext,
    required this.onClose,
  });

  final HifzSummary summary;
  final HifzPageContent content;
  final HifzPalette palette;
  final TextStyle textStyle;
  final ValueChanged<HifzWord> onReview;
  final VoidCallback onAgain;
  final VoidCallback? onNext;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accuracy = summary.accuracy;
    final headline = accuracy >= .95
        ? appText(context, 'ما شاء الله، حفظ متقن', 'Excellent recall')
        : accuracy >= .8
        ? appText(
            context,
            'حفظ جيد، راجع الكلمات المعلّمة',
            'Good, review the marked words',
          )
        : appText(
            context,
            'تحتاج هذه الصفحة إلى مراجعة',
            'This page needs review',
          );
    final words = [for (final i in summary.mistakes) content.words[i]];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: _ScoreRing(
              value: accuracy,
              color: palette.gold,
              track: palette.veil,
              label: percent(context, accuracy),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            headline,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            appText(
              context,
              'سمّعتَ ${localDigits(context, summary.recitedWell)} من ${localDigits(context, summary.total)} كلمة من أول مرة'
                  '${summary.assisted > 0 ? '، وأعنّاك بتلميح في ${localDigits(context, summary.assisted)}' : ''}.',
              'You recited ${summary.recitedWell} of ${summary.total} words correctly the first time'
                  '${summary.assisted > 0 ? ', with a hint on ${summary.assisted}' : ''}.',
            ),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium,
          ),
          if (summary.improved)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                appText(
                  context,
                  'أفضل نتيجة لك في هذه الصفحة حتى الآن.',
                  'Your best result on this page so far.',
                ),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(color: palette.gold),
              ),
            )
          else if (summary.record.attempts > 1)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                appText(
                  context,
                  'أفضل نتيجة: ${percent(context, summary.record.best)} · المحاولات: ${localDigits(context, summary.record.attempts)}',
                  'Best: ${percent(context, summary.record.best)} · attempts: ${summary.record.attempts}',
                ),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ),
          if (words.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text(
              appText(context, 'كلمات للمراجعة', 'Words to review'),
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final word in words)
                  ActionChip(
                    onPressed: () {
                      onClose();
                      onReview(word);
                    },
                    side: BorderSide(
                      color: palette.error.withValues(alpha: .5),
                    ),
                    backgroundColor: palette.error.withValues(alpha: .08),
                    label: Text.rich(
                      quranSpan(word.display),
                      textDirection: TextDirection.rtl,
                      style: textStyle.copyWith(
                        fontSize: 22,
                        height: 1.3,
                        color: palette.error,
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 20),
          if (onNext != null)
            FilledButton.icon(
              onPressed: onNext,
              icon: Icon(appChevron(context)),
              label: Text(appText(context, 'الصفحة التالية', 'Next page')),
            ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: onAgain,
            icon: const Icon(Icons.replay_rounded),
            label: Text(appText(context, 'أعد الصفحة', 'Recite again')),
          ),
          TextButton(
            onPressed: onClose,
            child: Text(appText(context, 'إغلاق', 'Close')),
          ),
        ],
      ),
    );
  }
}

class _ScoreRing extends StatelessWidget {
  const _ScoreRing({
    required this.value,
    required this.color,
    required this.track,
    required this.label,
  });

  final double value;
  final Color color;
  final Color track;
  final String label;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: value),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 900),
    curve: Curves.easeOutCubic,
    builder: (context, animated, _) => SizedBox.square(
      dimension: 124,
      child: CustomPaint(
        painter: _RingPainter(animated, color, track),
        child: Center(
          child: Text(
            label,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ),
      ),
    ),
  );
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.value, this.color, this.track);

  final double value;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 10.0;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, math.pi * 2, false, paint..color = track);
    // Starts at the top and runs clockwise, the same in both directions.
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * value,
      false,
      paint..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value || old.color != color || old.track != track;
}

// --- first use --------------------------------------------------------------

/// Says what the microphone is for before the system asks for it. Returns true
/// when the reciter agrees to go on.
Future<bool> showHifzExplanation(BuildContext context) async {
  final agreed = await showAppSheet<bool>(context, (context) {
    final theme = Theme.of(context);
    Widget point(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22, color: theme.colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSheetHeading(
            title: appText(context, 'قبل أن نبدأ التسميع', 'Before you start'),
            horizontalPadding: 0,
          ),
          point(
            Icons.mic_rounded,
            appText(
              context,
              'نستخدم الميكروفون لنسمع تلاوتك أثناء الاختبار فقط.',
              'The microphone is used only while you are being tested.',
            ),
          ),
          point(
            Icons.cloud_outlined,
            appText(
              context,
              'يحوّل الصوتَ إلى كلام خدمةُ التعرّف على الكلام في هاتفك (Google أو Apple)، وقد يُرسَل الصوت إليها عبر الإنترنت. طمأنينة لا يسجّل صوتك ولا يحفظه ولا يرسله إلى خادم خاص به.',
              'Your phone’s speech service (Google or Apple) turns the voice into text and may send the audio over the internet. Tamanina does not record, keep or upload your voice.',
            ),
          ),
          point(
            Icons.rule_rounded,
            appText(
              context,
              'يكشف الاختبار الكلمات الخاطئة والمنسيّة، ولا يحكم على التشكيل وأحكام التجويد؛ فهذا يحتاج معلّمًا.',
              'The test finds wrong and forgotten words. It cannot judge vowels or tajweed; that needs a teacher.',
            ),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(appText(context, 'فهمت، لنبدأ', 'Got it, let’s start')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(appText(context, 'ليس الآن', 'Not now')),
          ),
        ],
      ),
    );
  });
  return agreed ?? false;
}

// --- settings and navigation --------------------------------------------------

Future<void> showHifzSettingsSheet(
  BuildContext context, {
  required HifzCubit cubit,
}) => showAppSheet<void>(
  context,
  (_) => BlocProvider.value(
    value: cubit,
    child: BlocBuilder<HifzCubit, HifzState>(
      builder: (context, state) => SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppSheetHeading(
              title: appText(context, 'إعدادات التسميع', 'Recall settings'),
            ),
            SwitchListTile.adaptive(
              value: state.strict,
              onChanged: cubit.setStrict,
              title: Text(appText(context, 'تصحيح صارم', 'Strict checking')),
              subtitle: Text(
                appText(
                  context,
                  'لا يتساهل في اختلاف الحروف المتشابهة في الكلمة، فيعلّم أخطاء أكثر وقد يخطئ في سماعك.',
                  'Accepts fewer spelling differences, so it flags more, and may flag words that were only misheard.',
                ),
              ),
            ),
            SwitchListTile.adaptive(
              value: state.correctAloud,
              onChanged: cubit.setCorrectAloud,
              title: Text(
                appText(context, 'صحّح لي بالصوت', 'Correct me aloud'),
              ),
              subtitle: Text(
                appText(
                  context,
                  'عند الخطأ يُسمعك النطق الصحيح للكلمة ثم يكمل معك من بعدها.',
                  'Plays the right reading of a wrong word, then keeps listening from there.',
                ),
              ),
            ),
            SwitchListTile.adaptive(
              value: state.showHeard,
              onChanged: cubit.setShowHeard,
              title: Text(
                appText(
                  context,
                  'إظهار ما سمعه التطبيق',
                  'Show what was heard',
                ),
              ),
              subtitle: Text(
                appText(
                  context,
                  'يعرض النص الذي فهمه التعرّف الآلي من صوتك، لتعرف سبب أي علامة خاطئة.',
                  'Shows the text the recognizer made of your voice, to see why a word was marked.',
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.info_outline_rounded),
              title: Text(
                appText(
                  context,
                  'التعرّف الآلي على الكلام لا يلتقط أخطاء التشكيل والتجويد. استعن بمعلّم لضبط الأداء.',
                  'Speech recognition cannot catch vowel or tajweed mistakes. Use a teacher to perfect your recitation.',
                ),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: Text(
                appText(
                  context,
                  'مصادر الاختبار: الإملاء القياسي للكلمات من Tanzil.net (CC BY 3.0)، وتسجيلات الكلمات من Quran.com.',
                  'Sources: standard word spelling from Tanzil.net (CC BY 3.0); word recordings from Quran.com.',
                ),
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  ),
);

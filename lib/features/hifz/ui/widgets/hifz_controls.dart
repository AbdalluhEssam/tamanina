import 'package:flutter/cupertino.dart'
    show CupertinoActivityIndicator, CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../../core/widgets/quran_text.dart';
import '../../../../core/widgets/tamanina_ui.dart';
import '../../data/hifz_lexicon.dart';
import '../cubit/hifz_state.dart';
import 'hifz_style.dart';

/// Starts and stops a recitation session and shows its current listening state.
class HifzMicButton extends StatelessWidget {
  const HifzMicButton({
    super.key,
    required this.state,
    required this.onPressed,
  });

  final HifzState state;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final listening = state.listening;
    final busy = state.phase == HifzPhase.preparing;
    final icon = listening
        ? platformIcon(context, Icons.stop_rounded, CupertinoIcons.stop_fill)
        : platformIcon(context, Icons.mic_rounded, CupertinoIcons.mic_fill);
    final label = busy
        ? appText(context, 'جارٍ التحضير…', 'Getting ready…')
        : listening
        ? appText(context, 'إيقاف الاستماع', 'Stop listening')
        : state.canRetrySpeech
        ? appText(context, 'حاول التسميع مجددًا', 'Try reciting again')
        : state.resolved == 0
        ? appText(context, 'ابدأ التسميع', 'Start reciting')
        : appText(context, 'تابع التسميع', 'Continue reciting');
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: busy ? null : onPressed,
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 52),
          disabledBackgroundColor: busy ? colors.primary : null,
          disabledForegroundColor: busy ? colors.onPrimary : null,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (busy)
              SizedBox.square(
                dimension: 19,
                child: usesCupertinoDialogs(context)
                    ? CupertinoActivityIndicator(
                        color: colors.onPrimary,
                        radius: 8,
                      )
                    : CircularProgressIndicator(
                        strokeWidth: 2,
                        color: colors.onPrimary,
                      ),
              )
            else
              Icon(icon, size: 22),
            const SizedBox(width: 8),
            Flexible(child: Text(label, textAlign: TextAlign.center)),
            if (listening) ...[
              const SizedBox(width: 10),
              ExcludeSemantics(child: _VoiceLevel(level: state.level)),
            ],
          ],
        ),
      ),
    );
  }
}

class _VoiceLevel extends StatelessWidget {
  const _VoiceLevel({required this.level});

  final double level;

  @override
  Widget build(BuildContext context) {
    final onPrimary = Theme.of(context).colorScheme.onPrimary;
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final height in [4.0, 7.0, 5.0])
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 1.5),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: reduced ? 1 : 1 + level),
              duration: reduced
                  ? Duration.zero
                  : const Duration(milliseconds: 130),
              builder: (_, scale, child) =>
                  Transform.scale(scaleY: scale, child: child),
              child: Container(
                height: height,
                width: 2.5,
                decoration: BoxDecoration(
                  color: onPrimary,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class HifzPanelButton extends StatelessWidget {
  const HifzPanelButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: onPressed,
    style: TextButton.styleFrom(
      minimumSize: const Size(0, 44),
      padding: const EdgeInsets.symmetric(horizontal: 8),
    ),
    icon: Icon(icon, size: 19),
    label: Text(label, textAlign: TextAlign.center),
  );
}

/// The word that was just said wrong, next to its right reading.
class HifzCorrection extends StatelessWidget {
  const HifzCorrection({
    super.key,
    required this.word,
    required this.heard,
    required this.playing,
    required this.palette,
    required this.onPlay,
    required this.onAccept,
  });

  final HifzWord word;

  /// What was said instead, or null when the word was skipped.
  final String? heard;
  final bool playing;
  final HifzPalette palette;
  final VoidCallback onPlay;
  final VoidCallback onAccept;

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    const quran = TextStyle(fontFamily: 'Amiri', fontSize: 22, height: 1.5);
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsetsDirectional.fromSTEB(14, 6, 6, 6),
      decoration: BoxDecoration(
        color: palette.error.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.error.withValues(alpha: .4)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: appText(context, 'الصواب: ', 'Correct: '),
                          style: type.bodyMedium?.copyWith(color: muted),
                        ),
                        quranSpan(
                          word.display,
                          style: quran.copyWith(color: palette.ink),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    heard == null
                        ? appText(
                            context,
                            'لم نسمع هذه الكلمة',
                            'We did not hear this word',
                          )
                        : appText(
                            context,
                            'سمعنا: «$heard»',
                            'We heard: “$heard”',
                          ),
                    style: type.bodySmall?.copyWith(color: palette.error),
                  ),
                ],
              ),
            ),
          ),
          TextButton(
            onPressed: onAccept,
            child: Text(appText(context, 'قلتُها صحيحة', 'I said it right')),
          ),
          IconButton.filledTonal(
            tooltip: appText(
              context,
              'استمع للنطق الصحيح',
              'Hear the correct reading',
            ),
            onPressed: playing ? null : onPlay,
            icon: Icon(
              playing ? Icons.graphic_eq_rounded : Icons.volume_up_rounded,
            ),
          ),
        ],
      ),
    );
  }
}

/// Explains what stopped the recitation and what to do about it.
class HifzNotice extends StatelessWidget {
  const HifzNotice({
    super.key,
    required this.icon,
    required this.message,
    required this.palette,
    this.actionLabel,
    this.onAction,
    this.onDismiss,
    this.warning = false,
  });

  final IconData icon;
  final String message;
  final HifzPalette palette;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback? onDismiss;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tint = warning ? palette.error : palette.gold;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 4, 8),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tint.withValues(alpha: .4)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: tint),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  liveRegion: warning,
                  child: Text(
                    message,
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: scheme.onSurface),
                  ),
                ),
                if (actionLabel != null)
                  TextButton(onPressed: onAction, child: Text(actionLabel!)),
              ],
            ),
          ),
          if (onDismiss != null)
            IconButton(
              tooltip: appText(context, 'إغلاق', 'Dismiss'),
              onPressed: onDismiss,
              icon: Icon(
                platformIcon(
                  context,
                  Icons.close_rounded,
                  CupertinoIcons.xmark,
                ),
                size: 18,
              ),
            ),
        ],
      ),
    );
  }
}

/// The notice for [problem], with the action that fixes it where there is one.
HifzNotice? hifzProblemNotice(
  BuildContext context,
  HifzProblem problem,
  HifzPalette palette, {
  required VoidCallback onDismiss,
}) {
  switch (problem) {
    case HifzProblem.denied:
      return HifzNotice(
        icon: Icons.mic_off_rounded,
        warning: true,
        palette: palette,
        message: appText(
          context,
          Theme.of(context).platform == TargetPlatform.iOS
              ? 'اسمح باستخدام الميكروفون والتعرّف على الكلام من الإعدادات.'
              : 'اسمح باستخدام الميكروفون من الإعدادات لتسميع الصفحة.',
          Theme.of(context).platform == TargetPlatform.iOS
              ? 'Allow Microphone and Speech Recognition access in Settings.'
              : 'Allow microphone access in Settings to recite the page.',
        ),
        actionLabel: appText(context, 'الإعدادات', 'Settings'),
        onAction: openAppSettings,
        onDismiss: onDismiss,
      );
    case HifzProblem.unavailable:
      return HifzNotice(
        icon: Icons.mic_off_rounded,
        warning: true,
        palette: palette,
        message: appText(
          context,
          'خدمة التعرّف على الكلام غير متاحة على هذا الجهاز. تدرّب يدويًا: اضغط على أي كلمة لتظهر.',
          'Speech recognition is not available on this device. Practise by hand: tap any word to show it.',
        ),
        onDismiss: onDismiss,
      );
    case HifzProblem.noArabic:
      return HifzNotice(
        icon: Icons.translate_rounded,
        warning: true,
        palette: palette,
        message: appText(
          context,
          'التعرّف على العربية غير متاح الآن. اضغط على الكلمات للتدرّب يدويًا.',
          'Arabic recognition is unavailable. Practise by tapping the words.',
        ),
        onDismiss: onDismiss,
      );
    case HifzProblem.recognizerFailed:
      return HifzNotice(
        icon: Icons.error_outline_rounded,
        warning: true,
        palette: palette,
        message: appText(
          context,
          'توقّفت خدمة التعرّف على الكلام. تقدر تحاول تاني أو تكمل بالتلميحات.',
          'Speech recognition stopped. Try again or continue with hints.',
        ),
        onDismiss: onDismiss,
      );
    case HifzProblem.microphoneUnavailable:
      return HifzNotice(
        icon: Icons.mic_off_rounded,
        warning: true,
        palette: palette,
        message: appText(
          context,
          'تعذّر تشغيل الميكروفون. تأكد إنه متاح وحاول مجددًا.',
          'The microphone could not start. Check that it is available and try again.',
        ),
        onDismiss: onDismiss,
      );
    case HifzProblem.networkUnavailable:
      return HifzNotice(
        icon: Icons.wifi_off_rounded,
        warning: true,
        palette: palette,
        message: appText(
          context,
          'خدمة التعرّف على الكلام لم تتصل بالإنترنت. تقدر تكمل بالتلميحات.',
          'The speech service could not connect. You can continue with hints.',
        ),
        onDismiss: onDismiss,
      );
    case HifzProblem.silence:
    case HifzProblem.loadFailed:
    case HifzProblem.audioUnavailable:
      return null;
  }
}

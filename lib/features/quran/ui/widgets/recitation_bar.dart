import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';

import '../../../../core/widgets/quran_text.dart';
import '../../../../core/widgets/tamanina_ui.dart';
import '../../data/services/recitation_playback.dart';

/// The speeds the reciter can be played at, in the order the button steps.
const recitationSpeeds = [1.0, 1.25, 1.5, .75];

/// Shows the verse being recited with ayah-by-ayah controls.
class RecitationBar extends StatelessWidget {
  const RecitationBar({
    required this.player,
    required this.surahName,
    required this.ayah,
    required this.verseText,
    required this.repeat,
    required this.continuous,
    required this.speed,
    required this.reciter,
    required this.onReciter,
    required this.onRepeat,
    required this.onContinuous,
    required this.onSpeed,
    required this.onStop,
    super.key,
  });

  final RecitationPlayback player;
  final String surahName;
  final int ayah;
  final String verseText;
  final int repeat;
  final bool continuous;
  final double speed;
  final String reciter;
  final VoidCallback onReciter;
  final VoidCallback onRepeat;
  final VoidCallback onContinuous;
  final ValueChanged<double> onSpeed;
  final VoidCallback onStop;

  String get _speedLabel =>
      '${speed.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '')}×';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: theme.bottomSheetTheme.backgroundColor ?? scheme.surface,
      shape: Border(top: BorderSide(color: scheme.outlineVariant)),
      child: SafeArea(
        top: false,
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 8, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      appText(
                        context,
                        '$surahName • الآية $ayah',
                        '$surahName • Verse $ayah',
                      ),
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge,
                    ),
                  ),
                  if (reciter.isNotEmpty)
                    Flexible(
                      child: TextButton.icon(
                        onPressed: onReciter,
                        iconAlignment: IconAlignment.end,
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        icon: const Icon(Icons.expand_more_rounded, size: 18),
                        label: Text(
                          reciter,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          semanticsLabel: appText(
                            context,
                            'القارئ $reciter، اضغط للتغيير',
                            'Reciter $reciter, tap to change',
                          ),
                        ),
                      ),
                    ),
                  IconButton(
                    tooltip: appText(
                      context,
                      'إيقاف التلاوة',
                      'Stop recitation',
                    ),
                    icon: const Icon(Icons.close_rounded),
                    onPressed: onStop,
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: Text.rich(
                  quranSpan(verseText),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.rtl,
                  style: const TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 18,
                    height: 1.7,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              // Scales down rather than overflowing on narrow phones or with
              // large text.
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  spacing: 4,
                  children: [
                    _option(
                      context,
                      label: _speedLabel,
                      tooltip: appText(
                        context,
                        'سرعة التلاوة',
                        'Recitation speed',
                      ),
                      active: speed != 1,
                      onPressed: () => onSpeed(
                        recitationSpeeds[(recitationSpeeds.indexOf(speed) + 1) %
                            recitationSpeeds.length],
                      ),
                    ),
                    _option(
                      context,
                      icon: Icons.repeat_rounded,
                      label: '$repeat×',
                      tooltip: appText(
                        context,
                        'تكرار كل آية',
                        'Repeat each verse',
                      ),
                      active: repeat > 1,
                      onPressed: onRepeat,
                    ),
                    _transport(context),
                    _option(
                      context,
                      icon: Icons.auto_stories_outlined,
                      label: appText(context, 'تتابع', 'Continue'),
                      tooltip: appText(
                        context,
                        'الانتقال تلقائيًا للصفحة التالية',
                        'Move on to the next page automatically',
                      ),
                      active: continuous,
                      onPressed: onContinuous,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _transport(BuildContext context) => StreamBuilder<PlaybackState>(
    stream: player.playbackState,
    builder: (context, snapshot) {
      final playing = snapshot.data?.playing ?? true;
      return Row(
        // Playback runs left to right in both languages.
        textDirection: TextDirection.ltr,
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: appText(context, 'الآية السابقة', 'Previous verse'),
            icon: const Icon(Icons.skip_previous_rounded),
            onPressed: player.skipToPrevious,
          ),
          IconButton.filled(
            tooltip: playing
                ? appText(context, 'إيقاف مؤقت', 'Pause')
                : appText(context, 'تشغيل', 'Play'),
            style: IconButton.styleFrom(
              fixedSize: const Size.square(52),
              iconSize: 28,
            ),
            icon: Icon(
              playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
            ),
            onPressed: playing ? player.pause : player.play,
          ),
          IconButton(
            tooltip: appText(context, 'الآية التالية', 'Next verse'),
            icon: const Icon(Icons.skip_next_rounded),
            onPressed: player.skipToNext,
          ),
        ],
      );
    },
  );

  Widget _option(
    BuildContext context, {
    IconData? icon,
    required String label,
    required String tooltip,
    required bool active,
    required VoidCallback onPressed,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        selected: active,
        child: TextButton(
          onPressed: onPressed,
          style: TextButton.styleFrom(
            minimumSize: const Size(52, 44),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            backgroundColor: active ? scheme.secondaryContainer : null,
            foregroundColor: active
                ? scheme.onSecondaryContainer
                : scheme.onSurfaceVariant,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 5,
            children: [if (icon != null) Icon(icon, size: 18), Text(label)],
          ),
        ),
      ),
    );
  }
}

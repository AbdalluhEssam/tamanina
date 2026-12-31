// Hallmark · component: completion sheet · existing Tamanina visual system
import 'package:flutter/material.dart';

import '../../../../core/widgets/hadith_card.dart';
import '../../../../core/widgets/tamanina_ui.dart';
import '../../../home/ui/widgets/home_visuals.dart';

/// Shown when a round is finished: what was completed, and why it matters.
Future<void> showTasbeehComplete(
  BuildContext context, {
  required String phrase,
  required int rounds,
  required String hadithId,
}) => showAppSheet<void>(
  context,
  (context) => TasbeehCompleteSheet(
    phrase: phrase,
    rounds: rounds,
    hadithId: hadithId,
  ),
);

class TasbeehCompleteSheet extends StatelessWidget {
  const TasbeehCompleteSheet({
    super.key,
    required this.phrase,
    required this.rounds,
    required this.hadithId,
  });

  final String phrase;
  final int rounds;
  final String hadithId;

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    final count = MaterialLocalizations.of(context).formatDecimal(rounds);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HomePanel(
            background: HomePalette.deepGreen,
            border: HomePalette.deepGreen,
            artwork: const Opacity(
              opacity: .34,
              child: HomeArt(
                'assets/images/journey_tasbeeh.webp',
                alignment: Alignment.center,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
              child: Column(
                children: [
                  const _CompletionMark(),
                  const SizedBox(height: 12),
                  Text(
                    appText(context, 'أتممت التسبيح', 'Round completed'),
                    textAlign: TextAlign.center,
                    style: type.headlineSmall?.copyWith(
                      color: HomePalette.ivory,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    phrase,
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                    style: type.titleLarge?.copyWith(
                      color: HomePalette.gold,
                      fontFamily: 'Amiri',
                      height: 1.6,
                    ),
                  ),
                  Text(
                    appText(
                      context,
                      'عدد الدورات: $count',
                      'Rounds: $count',
                    ),
                    style: type.bodyMedium?.copyWith(color: HomePalette.mist),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          HadithCard(
            hadithId,
            label: appText(context, 'فضل هذا الذِّكر', 'Why it matters'),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: Text(appText(context, 'متابعة التسبيح', 'Continue counting')),
          ),
        ],
      ),
    );
  }
}

/// The gold ring closing around a check, once.
class _CompletionMark extends StatelessWidget {
  const _CompletionMark();

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 650),
    curve: Curves.easeOutCubic,
    builder: (context, value, child) => SizedBox.square(
      dimension: 60,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CircularProgressIndicator(
            value: value,
            strokeWidth: 3.5,
            strokeCap: StrokeCap.round,
            color: HomePalette.gold,
            backgroundColor: HomePalette.mist.withValues(alpha: .22),
          ),
          Opacity(opacity: value, child: child),
        ],
      ),
    ),
    child: const Icon(Icons.check_rounded, color: HomePalette.gold, size: 32),
  );
}

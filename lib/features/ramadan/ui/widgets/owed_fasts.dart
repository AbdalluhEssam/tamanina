// Hallmark · component: owed fasts · existing Tamanina visual system
import 'package:flutter/material.dart';

import '../../../../core/widgets/section_title.dart';
import '../../../../core/widgets/tamanina_ui.dart';
import '../../../home/ui/widgets/home_visuals.dart';
import '../../../statistics/data/streak.dart' show daysLabel;
import '../../data/fasting_log.dart';

/// Days still to be made up, and a way to log one that was.
class OwedFasts extends StatelessWidget {
  const OwedFasts({super.key, required this.today, required this.canMakeUp});

  final DateTime today;

  /// Owed days are not made up during Ramadan itself.
  final bool canMakeUp;

  @override
  Widget build(BuildContext context) {
    final palette = HomePalette.of(context);
    final type = Theme.of(context).textTheme;
    final format = MaterialLocalizations.of(context);
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final owed = FastingLog.owed;
    final madeUpToday = FastingLog.madeUpOn(today);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(appText(context, 'أيام القضاء', 'Days to make up')),
        HomePanel(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  owed == 0
                      ? appText(
                          context,
                          'لا أيام مسجّلة عليك',
                          'No days are recorded',
                        )
                      : appText(
                          context,
                          'عليك ${daysLabel(owed, format.formatDecimal(owed), arabic: arabic)}',
                          '${daysLabel(owed, format.formatDecimal(owed), arabic: arabic)} to make up',
                        ),
                  style: type.titleLarge?.copyWith(color: palette.ink),
                ),
                const SizedBox(height: 2),
                Text(
                  appText(
                    context,
                    'نحسبها من الأيام التي تسجّلها، ومن رصيدك السابق.',
                    'Counted from the days you log and your earlier total.',
                  ),
                  style: type.bodySmall?.copyWith(color: palette.muted),
                ),
                const SizedBox(height: 10),
                if (canMakeUp && (owed > 0 || madeUpToday))
                  FilledButton.tonalIcon(
                    onPressed: () => FastingLog.setMadeUp(today, !madeUpToday),
                    icon: Icon(
                      madeUpToday
                          ? Icons.check_circle_rounded
                          : Icons.event_available_rounded,
                    ),
                    label: Text(
                      madeUpToday
                          ? appText(
                              context,
                              'سُجّل قضاء اليوم. تراجع',
                              'Today is logged. Undo',
                            )
                          : appText(
                              context,
                              'صمت اليوم قضاءً',
                              'I made one up today',
                            ),
                    ),
                  ),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        appText(context, 'رصيدك السابق', 'Earlier total'),
                        style: type.bodyMedium?.copyWith(color: palette.ink),
                      ),
                    ),
                    IconButton(
                      tooltip: appText(context, 'أنقص يومًا', 'One day less'),
                      onPressed: FastingLog.previous == 0
                          ? null
                          : () =>
                                FastingLog.setPrevious(FastingLog.previous - 1),
                      icon: const Icon(Icons.remove_rounded),
                    ),
                    Text(
                      format.formatDecimal(FastingLog.previous),
                      style: type.titleMedium?.copyWith(color: palette.ink),
                    ),
                    IconButton(
                      tooltip: appText(context, 'زد يومًا', 'One day more'),
                      onPressed: () =>
                          FastingLog.setPrevious(FastingLog.previous + 1),
                      icon: const Icon(Icons.add_rounded),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

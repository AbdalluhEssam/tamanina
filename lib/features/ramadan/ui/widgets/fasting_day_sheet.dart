// Hallmark · component: fasting day sheet · existing Tamanina visual system
import 'package:flutter/material.dart';

import '../../../../core/calendar/hijri_day.dart';
import '../../../../core/widgets/hadith_card.dart';
import '../../../../core/widgets/tamanina_ui.dart';
import '../../data/fasting_log.dart';

/// Asks whether [date] was fasted, and remembers the answer.
Future<void> showFastingDaySheet(BuildContext context, DateTime date) =>
    showAppSheet<void>(context, (_) => _FastingDaySheet(date: date));

class _FastingDaySheet extends StatelessWidget {
  const _FastingDaySheet({required this.date});

  final DateTime date;

  void _log(BuildContext context, FastStatus? status) {
    FastingLog.setStatus(date, status);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final hijri = HijriDay.of(date);
    final status = FastingLog.status(date);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSheetHeading(
            title: appText(context, 'هل صمت هذا اليوم؟', 'Did you fast?'),
            description:
                '${hijri.day} ${hijri.monthName(arabic: arabic)} • '
                '${MaterialLocalizations.of(context).formatFullDate(date)}',
            horizontalPadding: 4,
          ),
          AppActionGroup(
            children: [
              for (final (value, icon, title) in [
                (
                  FastStatus.fasted,
                  Icons.check_rounded,
                  appText(context, 'نعم، صمت', 'Yes, I fasted'),
                ),
                (
                  FastStatus.toMakeUp,
                  Icons.event_repeat_rounded,
                  appText(
                    context,
                    'أفطرت، وأقضيه لاحقًا',
                    'No, I will make it up',
                  ),
                ),
              ])
                ListTile(
                  minTileHeight: 56,
                  selected: status == value,
                  leading: Icon(icon),
                  title: Text(title),
                  trailing: status == value
                      ? Icon(
                          Icons.check_circle_rounded,
                          color: colors.secondary,
                        )
                      : null,
                  onTap: () => _log(context, value),
                ),
            ],
          ),
          if (status != null)
            TextButton(
              onPressed: () => _log(context, null),
              child: Text(appText(context, 'امسح الاختيار', 'Clear')),
            ),
          const SizedBox(height: 12),
          HadithCard(status == FastStatus.toMakeUp ? '3449' : '4525'),
        ],
      ),
    );
  }
}

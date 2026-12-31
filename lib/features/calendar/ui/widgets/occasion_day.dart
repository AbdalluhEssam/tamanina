// Hallmark · component: day of the Hijri calendar · existing Tamanina visual system
import 'package:flutter/material.dart';

import '../../../../core/calendar/hijri_day.dart';
import '../../../../core/widgets/hadith_card.dart';
import '../../../../core/widgets/tamanina_ui.dart';
import '../../../home/ui/widgets/home_visuals.dart';
import '../../../ramadan/data/fasting_log.dart';
import '../../../ramadan/ui/widgets/fasting_day_sheet.dart';
import '../../data/occasion.dart';

/// The chosen day: what falls on it, where that comes from, and its fast.
class OccasionDay extends StatelessWidget {
  const OccasionDay({super.key, required this.date, required this.today});

  final DateTime date;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final colors = HomePalette.of(context);
    final type = Theme.of(context).textTheme;
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final occasions = Occasion.on(date);
    final forbidden = occasions.any(
      (occasion) => occasion.ruling == FastRuling.forbidden,
    );
    final narrations = {for (final occasion in occasions) ...occasion.hadith};
    return HomePanel(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${HijriDay.of(date).label(arabic: arabic)} • '
              '${MaterialLocalizations.of(context).formatFullDate(date)}',
              style: type.bodySmall?.copyWith(color: colors.muted),
            ),
            const SizedBox(height: 2),
            Text(
              occasions.isEmpty
                  ? appText(
                      context,
                      'لا مناسبة في هذا اليوم',
                      'No occasion on this day',
                    )
                  : occasions
                        .map((occasion) => occasion.name(arabic: arabic))
                        .join(' • '),
              style: type.titleLarge?.copyWith(
                color: colors.ink,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (_advice(context, occasions) case final advice?) ...[
              const SizedBox(height: 4),
              Text(advice, style: type.bodyMedium?.copyWith(color: colors.ink)),
            ],
            for (final id in narrations) ...[
              const SizedBox(height: 10),
              // The narration on Arafah is long; its title is the part meant.
              HadithCard(id, brief: id == '65874'),
            ],
            if (!forbidden && !date.isAfter(today)) ...[
              const SizedBox(height: 12),
              _FastButton(date: date),
            ],
          ],
        ),
      ),
    );
  }

  static String? _advice(BuildContext context, List<Occasion> occasions) {
    if (occasions.contains(Occasion.arafah)) {
      return appText(
        context,
        'يُسنّ صيامه لغير الحاج.',
        'Fasting is recommended for those not on Hajj.',
      );
    }
    return switch (occasions.firstOrNull?.ruling) {
      FastRuling.recommended => appText(
        context,
        'يُسنّ صيامه.',
        'Fasting is recommended.',
      ),
      FastRuling.forbidden => appText(
        context,
        'لا صيام فيه.',
        'A day without fasting.',
      ),
      FastRuling.obligatory || null => null,
    };
  }
}

class _FastButton extends StatelessWidget {
  const _FastButton({required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final fasted = FastingLog.status(date) == FastStatus.fasted;
    final inRamadan = HijriDay.of(date).month == HijriDay.ramadan;
    return FilledButton.tonalIcon(
      // A day of Ramadan that was not fasted is to be made up, so it is asked.
      onPressed: () => inRamadan
          ? showFastingDaySheet(context, date)
          : FastingLog.setStatus(date, fasted ? null : FastStatus.fasted),
      icon: Icon(fasted ? Icons.check_circle_rounded : Icons.add_rounded),
      label: Text(
        fasted
            ? appText(context, 'سُجّل صيام هذا اليوم', 'This fast is logged')
            : appText(context, 'سجّل صيام هذا اليوم', 'Log a fast on this day'),
      ),
    );
  }
}

// Hallmark · component: month of moons · existing Tamanina visual system
import 'package:flutter/material.dart';

import '../../../../core/widgets/hijri_month_grid.dart';
import '../../../../core/widgets/moon.dart';
import '../../../../core/widgets/section_title.dart';
import '../../../../core/widgets/tamanina_ui.dart';
import '../../../home/ui/widgets/home_visuals.dart';
import '../../data/fasting_log.dart';
import '../../data/ramadan_period.dart';
import 'fasting_day_sheet.dart';

/// The days of Ramadan as thirty moons. A fasted day is lit.
class FastingMonth extends StatelessWidget {
  const FastingMonth({super.key, required this.month, required this.today});

  final RamadanMonth month;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final format = MaterialLocalizations.of(context);
    final fasted = FastingLog.count(month.dates, FastStatus.fasted);
    final fastedText = format.formatDecimal(fasted);
    final lengthText = format.formatDecimal(month.length);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          appText(context, 'أيام صيامك', 'Your fasts'),
          trailing: appText(
            context,
            '$fastedText من $lengthText',
            '$fastedText of $lengthText',
          ),
        ),
        HomePanel(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 14, 8, 10),
            child: HijriMonthGrid(
              month: month,
              cell: (day, date) => _Day(day: day, date: date, today: today),
            ),
          ),
        ),
      ],
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({required this.day, required this.date, required this.today});

  final int day;
  final DateTime date;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final palette = HomePalette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final status = FastingLog.status(date);
    final future = date.isAfter(today);
    final isToday = date == today;
    final fasted = status == FastStatus.fasted;
    final owed = status == FastStatus.toMakeUp;
    final number = MaterialLocalizations.of(context).formatDecimal(day);
    return Semantics(
      button: !future,
      label: [
        appText(context, '$number رمضان', 'Ramadan $number'),
        if (fasted) appText(context, 'صمت', 'fasted'),
        if (owed) appText(context, 'للقضاء', 'to make up'),
      ].join('، '),
      excludeSemantics: true,
      child: InkResponse(
        radius: 28,
        onTap: future ? null : () => showFastingDaySheet(context, date),
        child: SizedBox(
          height: 58,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: isToday || owed
                      ? Border.all(
                          color: owed ? palette.muted : palette.accent,
                          width: 1.4,
                        )
                      : null,
                ),
                child: Moon(
                  day: day,
                  size: 24,
                  light: fasted
                      ? HomePalette.goldLight
                      : palette.muted.withValues(alpha: future ? .28 : .5),
                  shade: fasted
                      ? palette.accent.withValues(alpha: dark ? .28 : .8)
                      : palette.raised,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                number,
                textScaler: MediaQuery.textScalerOf(
                  context,
                ).clamp(maxScaleFactor: 1.2),
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.2,
                  fontWeight: fasted || isToday
                      ? FontWeight.w800
                      : FontWeight.w500,
                  color: fasted || isToday ? palette.accent : palette.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

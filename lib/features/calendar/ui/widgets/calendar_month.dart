// Hallmark · component: Hijri month · existing Tamanina visual system
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../../../core/calendar/hijri_day.dart';
import '../../../../core/widgets/hijri_month_grid.dart';
import '../../../../core/widgets/tamanina_ui.dart';
import '../../../home/ui/widgets/home_visuals.dart';
import '../../../ramadan/data/fasting_log.dart';
import '../../data/occasion.dart';

/// A month to leaf through. Each day shows its date in both calendars, whether
/// fasting it is recommended, and whether it was fasted.
class CalendarMonth extends StatelessWidget {
  const CalendarMonth({
    super.key,
    required this.month,
    required this.today,
    required this.selected,
    required this.onSelected,
    required this.onMove,
  });

  final HijriMonth month;
  final DateTime today;
  final DateTime selected;
  final ValueChanged<DateTime> onSelected;

  /// Called with one or minus one, for the next month or the one before.
  final ValueChanged<int> onMove;

  @override
  Widget build(BuildContext context) => HomePanel(
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0;
        if (velocity.abs() < 180) return;
        final rtl = Directionality.of(context) == TextDirection.rtl;
        onMove((velocity > 0) == rtl ? 1 : -1);
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 12),
        child: Column(
          children: [
            _Heading(month: month, onMove: onMove),
            const SizedBox(height: 6),
            HijriMonthGrid(
              month: month,
              cell: (day, date) => _Day(
                day: day,
                date: date,
                isToday: date == today,
                isSelected: date == selected,
                onTap: () => onSelected(date),
              ),
            ),
            const SizedBox(height: 8),
            const _Legend(),
          ],
        ),
      ),
    ),
  );
}

/// The fill of a day of Eid and the number on it.
(Color, Color) _eidColors(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? (HomePalette.ivory, HomePalette.deepGreen)
    : (HomePalette.deepGreen, HomePalette.goldLight);

class _Heading extends StatelessWidget {
  const _Heading({required this.month, required this.onMove});

  final HijriMonth month;
  final ValueChanged<int> onMove;

  @override
  Widget build(BuildContext context) {
    final colors = HomePalette.of(context);
    final type = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).languageCode;
    final first = DateFormat.MMMM(locale).format(month.start);
    final last = DateFormat.yMMMM(locale).format(month.dateOf(month.length));
    return Row(
      children: [
        IconButton(
          tooltip: appText(context, 'الشهر السابق', 'Previous month'),
          onPressed: () => onMove(-1),
          icon: Icon(appChevron(context, backwards: true)),
        ),
        Expanded(
          child: Column(
            children: [
              Semantics(
                header: true,
                liveRegion: true,
                child: Text(
                  '${month.name(arabic: locale == 'ar')} ${month.year}',
                  textAlign: TextAlign.center,
                  style: type.titleMedium?.copyWith(
                    color: colors.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                last.startsWith(first) ? last : '$first – $last',
                textAlign: TextAlign.center,
                style: type.bodySmall?.copyWith(color: colors.muted),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: appText(context, 'الشهر التالي', 'Next month'),
          onPressed: () => onMove(1),
          icon: Icon(appChevron(context)),
        ),
      ],
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({
    required this.day,
    required this.date,
    required this.isToday,
    required this.isSelected,
    required this.onTap,
  });

  final int day;
  final DateTime date;
  final bool isToday;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = HomePalette.of(context);
    final format = MaterialLocalizations.of(context);
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final occasions = Occasion.on(date);
    final eid = occasions.any((occasion) => occasion.isEid);
    final recommended = occasions.any(
      (occasion) => occasion.ruling == FastRuling.recommended,
    );
    final fasted = FastingLog.status(date) == FastStatus.fasted;
    final (fill, ink) = eid
        ? _eidColors(context)
        : fasted
        ? (HomePalette.gold, HomePalette.onGold)
        : (null, isToday ? colors.accent : colors.ink);
    return Semantics(
      button: true,
      selected: isSelected,
      label: [
        HijriDay.of(date).label(arabic: arabic),
        format.formatFullDate(date),
        for (final occasion in occasions) occasion.name(arabic: arabic),
        if (fasted) appText(context, 'صمت', 'fasted'),
      ].join('، '),
      excludeSemantics: true,
      child: Material(
        color: isSelected ? colors.raised : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.2,
            child: SizedBox(
              height: 60,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: fill,
                      border: isToday
                          ? Border.all(color: colors.accent, width: 1.6)
                          : null,
                    ),
                    child: Text(
                      format.formatDecimal(day),
                      style: TextStyle(
                        fontSize: 16,
                        height: 1.1,
                        fontWeight: fill != null || isToday
                            ? FontWeight.w800
                            : FontWeight.w600,
                        color: ink,
                      ),
                    ),
                  ),
                  Text(
                    format.formatDecimal(date.day),
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.25,
                      color: colors.muted,
                    ),
                  ),
                  _Dot(color: recommended ? colors.accent : Colors.transparent),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color, this.size = 5});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    child: SizedBox.square(dimension: size),
  );
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final colors = HomePalette.of(context);
    return ExcludeSemantics(
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 16,
        runSpacing: 4,
        children: [
          for (final (color, size, label) in [
            (
              colors.accent,
              6.0,
              appText(context, 'يُسنّ صيامه', 'Fasting recommended'),
            ),
            (HomePalette.gold, 12.0, appText(context, 'صمته', 'Fasted')),
            (_eidColors(context).$1, 12.0, appText(context, 'عيد', 'Eid')),
          ])
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                _Dot(color: color, size: size),
                Text(
                  label,
                  style: Theme.of(
                    context,
                  ).textTheme.labelSmall?.copyWith(color: colors.muted),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

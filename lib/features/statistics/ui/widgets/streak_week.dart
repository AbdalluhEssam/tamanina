// Hallmark · component: streak week row · existing Tamanina visual system
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/widgets/tamanina_ui.dart';
import '../../../home/ui/widgets/home_visuals.dart';
import '../../data/streak.dart';

/// This week, a mark for each day of worship.
class StreakWeek extends StatelessWidget {
  const StreakWeek({
    super.key,
    required this.streak,
    this.onDark = false,
    this.compact = false,
  });

  final Streak streak;

  /// For cards on the app's dark green artwork in either theme.
  final bool onDark;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final first = MaterialLocalizations.of(context).firstDayOfWeekIndex;
    return Row(
      children: [
        for (final day in streak.week(first))
          Expanded(
            child: _Day(
              day: day,
              isToday: day == streak.today,
              state: streak.stateOf(day),
              onDark: onDark,
              compact: compact,
            ),
          ),
      ],
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({
    required this.day,
    required this.isToday,
    required this.state,
    required this.onDark,
    required this.compact,
  });

  final DateTime day;
  final bool isToday;
  final StreakDay state;
  final bool onDark;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = HomePalette.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final muted = onDark ? HomePalette.mist : colors.muted;
    final ink = onDark ? HomePalette.ivory : colors.ink;
    final done = state == StreakDay.done;
    final name = DateFormat.EEEE(locale).format(day);
    final status = switch (state) {
      StreakDay.done => appText(context, 'تم', 'done'),
      StreakDay.excused => appText(context, 'عذر', 'excused'),
      StreakDay.missed => appText(context, 'لم يُسجَّل', 'not logged'),
      StreakDay.open => appText(context, 'اليوم', 'today'),
      StreakDay.future => appText(context, 'قادم', 'to come'),
    };
    return Semantics(
      label: '$name، $status',
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            // Keeps neighbouring names apart on narrow phones and in large text.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                // Two weekdays share a first letter in both languages.
                locale == 'ar'
                    ? _arabicShort[day.weekday % 7]
                    : DateFormat.E(locale).format(day),
                maxLines: 1,
                style: TextStyle(
                  color: isToday ? ink : muted,
                  fontSize: compact ? 10 : 11.5,
                  height: 1.3,
                  fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ),
          SizedBox(height: compact ? 4 : 7),
          Container(
            width: compact ? 22 : 32,
            height: compact ? 22 : 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: done
                  ? HomePalette.gold
                  : muted.withValues(alpha: isToday ? 0 : .14),
              border: isToday && !done
                  ? Border.all(color: HomePalette.gold, width: 1.6)
                  : null,
            ),
            child: switch (state) {
              StreakDay.done => Icon(
                Icons.check_rounded,
                size: compact ? 15 : 20,
                color: HomePalette.onGold,
              ),
              StreakDay.excused => Container(
                width: compact ? 8 : 11,
                height: 2,
                color: muted,
              ),
              _ => null,
            },
          ),
        ],
      ),
    );
  }

  static const _arabicShort = [
    'أحد',
    'إثنين',
    'ثلاثاء',
    'أربعاء',
    'خميس',
    'جمعة',
    'سبت',
  ];
}

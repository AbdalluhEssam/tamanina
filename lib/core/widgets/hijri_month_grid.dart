import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../features/home/ui/widgets/home_visuals.dart';
import '../calendar/hijri_day.dart';

/// The days of a Hijri month under the names of the week.
class HijriMonthGrid extends StatelessWidget {
  const HijriMonthGrid({super.key, required this.month, required this.cell});

  final HijriMonth month;

  /// Builds one day of the month, counted from one.
  final Widget Function(int day, DateTime date) cell;

  @override
  Widget build(BuildContext context) {
    final format = MaterialLocalizations.of(context);
    final weekday = DateFormat.E(Localizations.localeOf(context).languageCode);
    final lead = (month.start.weekday - format.firstDayOfWeekIndex) % 7;
    return Column(
      children: [
        ExcludeSemantics(
          child: Row(
            children: [
              for (var column = 0; column < 7; column++)
                Expanded(
                  child: Text(
                    // Any week shows the names in the local order.
                    weekday.format(
                      DateTime(
                        2024,
                        1,
                        7 + format.firstDayOfWeekIndex + column,
                      ),
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.fade,
                    softWrap: false,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: HomePalette.of(context).muted,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        for (var row = 0; row * 7 < lead + month.length; row++)
          Row(
            children: [
              for (var column = 0; column < 7; column++)
                Expanded(
                  child: switch (row * 7 + column - lead + 1) {
                    final day when day < 1 || day > month.length =>
                      const SizedBox.shrink(),
                    final day => cell(day, month.dateOf(day)),
                  },
                ),
            ],
          ),
      ],
    );
  }
}

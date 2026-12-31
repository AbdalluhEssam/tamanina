// Hallmark · component: upcoming occasions · existing Tamanina visual system
import 'package:flutter/material.dart';

import '../../../../core/widgets/section_title.dart';
import '../../../../core/widgets/tamanina_ui.dart';
import '../../../home/ui/widgets/home_visuals.dart';
import '../../../statistics/data/streak.dart' show daysLabel;
import '../../data/occasion.dart';

/// The occasions of the coming year and how far off they are.
class UpcomingOccasions extends StatelessWidget {
  const UpcomingOccasions({
    super.key,
    required this.today,
    required this.onSelected,
  });

  final DateTime today;
  final ValueChanged<DateTime> onSelected;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionTitle(appText(context, 'المناسبات القادمة', 'Coming up')),
      AppActionGroup(
        children: [
          for (final (occasion, date) in Occasion.upcoming(today))
            _row(context, occasion, date),
        ],
      ),
    ],
  );

  Widget _row(BuildContext context, Occasion occasion, DateTime date) {
    final colors = HomePalette.of(context);
    final format = MaterialLocalizations.of(context);
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    // Counted in UTC, where every day has 24 hours.
    final days = DateTime.utc(
      date.year,
      date.month,
      date.day,
    ).difference(DateTime.utc(today.year, today.month, today.day)).inDays;
    final number = format.formatDecimal(days);
    return ListTile(
      minTileHeight: 56,
      horizontalTitleGap: 14,
      iconColor: colors.accent,
      leading: Icon(switch (occasion) {
        Occasion.ramadan => Icons.nightlight_round,
        Occasion.arafah => Icons.landscape_outlined,
        Occasion.eidFitr || Occasion.eidAdha => Icons.auto_awesome_outlined,
        _ => Icons.event_outlined,
      }),
      title: Text(occasion.name(arabic: arabic)),
      subtitle: Text(format.formatMediumDate(date)),
      trailing: Text(
        switch (days) {
          0 => appText(context, 'اليوم', 'Today'),
          1 => appText(context, 'غدًا', 'Tomorrow'),
          _ => daysLabel(days, number, arabic: arabic),
        },
        style: Theme.of(
          context,
        ).textTheme.labelLarge?.copyWith(color: colors.accent),
      ),
      onTap: () => onSelected(date),
    );
  }
}

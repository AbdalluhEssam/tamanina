// Hallmark · component: Hijri date of today · existing Tamanina visual system
import 'package:flutter/material.dart';

import '../../../../core/calendar/hijri_day.dart';
import '../../../../core/widgets/moon.dart';
import '../../../home/ui/widgets/home_visuals.dart';

/// Today in both calendars, with the moon as it looks tonight.
class CalendarHero extends StatelessWidget {
  const CalendarHero({super.key, required this.today, required this.onTap});

  final DateTime today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final hijri = HijriDay.of(today);
    return HomePanel(
      radius: 22,
      background: HomePalette.deepGreen,
      border: HomePalette.gold.withValues(alpha: .28),
      artwork: const Opacity(
        opacity: .5,
        child: HomeArt('assets/images/home_horizon.webp'),
      ),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hijri.label(arabic: arabic),
                    style: type.headlineSmall?.copyWith(
                      color: HomePalette.ivory,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    MaterialLocalizations.of(context).formatFullDate(today),
                    style: type.bodyMedium?.copyWith(color: HomePalette.mist),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Moon(
              day: hijri.day,
              size: 54,
              light: HomePalette.goldLight,
              shade: HomePalette.mist.withValues(alpha: .16),
            ),
          ],
        ),
      ),
    );
  }
}

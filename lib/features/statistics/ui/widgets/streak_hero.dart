// Hallmark · component: streak hero · existing Tamanina visual system
import 'package:flutter/material.dart';

import '../../../../core/widgets/tamanina_ui.dart';
import '../../../home/ui/widgets/home_visuals.dart';
import '../../data/streak.dart';
import 'streak_flame.dart';
import 'streak_week.dart';

/// The flame, the number of days and this week, on the app's night artwork.
class StreakHero extends StatelessWidget {
  const StreakHero({
    super.key,
    required this.streak,
    this.message,
    this.footer,
    this.flameSize = 104,
    this.lit,
  });

  final Streak streak;

  /// Replaces the line under the number.
  final String? message;
  final Widget? footer;
  final double flameSize;

  /// Overrides whether the flame burns, which otherwise follows today.
  final bool? lit;

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final number = MaterialLocalizations.of(
      context,
    ).formatDecimal(streak.length);
    return HomePanel(
      radius: 24,
      background: HomePalette.deepGreen,
      border: HomePalette.gold.withValues(alpha: .28),
      artwork: const Opacity(
        opacity: .3,
        child: HomeArt('assets/images/journey_sunrise.webp'),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 22, 16, 18),
        child: Column(
          children: [
            StreakFlame(size: flameSize, lit: lit ?? streak.todayDone),
            const SizedBox(height: 10),
            MergeSemantics(
              child: Column(
                children: [
                  Text(
                    number,
                    style: type.displayLarge?.copyWith(
                      color: HomePalette.goldLight,
                      fontWeight: FontWeight.w800,
                      height: 1.05,
                    ),
                  ),
                  Text(
                    arabic
                        ? '${arabicDayUnit(streak.length)} من الثبات'
                        : 'day streak',
                    style: type.titleLarge?.copyWith(
                      color: HomePalette.ivory,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              message ?? streakMessage(context, streak),
              textAlign: TextAlign.center,
              style: type.bodyMedium?.copyWith(color: HomePalette.mist),
            ),
            const SizedBox(height: 18),
            StreakWeek(streak: streak, onDark: true),
            ?footer,
          ],
        ),
      ),
    );
  }
}

/// One line on where the streak stands today.
String streakMessage(BuildContext context, Streak streak) {
  if (streak.atMilestone && streak.length > 0) {
    return appText(
      context,
      'محطة جديدة في طريقك، ثبّتك الله',
      'A new milestone. May Allah keep you steadfast',
    );
  }
  if (streak.todayDone) {
    return appText(context, 'نورك مضيء اليوم', 'Your light is burning today');
  }
  return streak.length == 0
      ? appText(
          context,
          'ابدأ اليوم بأي عبادة، ولو قليلة',
          'Start today with any act of worship, however small',
        )
      : appText(
          context,
          'عبادة واحدة اليوم تُبقي نورك مضيئًا',
          'One act of worship today keeps your light burning',
        );
}

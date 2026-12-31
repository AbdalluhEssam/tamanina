// Hallmark · screen: streak · existing Tamanina visual system
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/services/prayer_service_enhanced.dart';
import '../../../../core/services/service_locator.dart';
import '../../../../core/widgets/hadith_card.dart';
import '../../../../core/widgets/section_title.dart';
import '../../../../core/widgets/tamanina_ui.dart';
import '../../../home/ui/widgets/home_visuals.dart';
import '../../../prayer_times/ui/widgets/next_prayer_panel.dart';
import '../../data/prayer_check_in.dart';
import '../../data/streak.dart';
import '../../data/worship_activity.dart';
import '../widgets/prayer_check_in_sheet.dart';
import '../widgets/streak_hero.dart';
import '../widgets/streak_share.dart';

/// "ثباتي": the streak, today's prayers and the days behind them.
class StreakScreen extends StatefulWidget {
  const StreakScreen({super.key});

  @override
  State<StreakScreen> createState() => _StreakScreenState();
}

class _StreakScreenState extends State<StreakScreen> {
  late final Future<DailyPrayerTimes?> _schedule =
      sl.isRegistered<PrayerServiceEnhanced>()
      ? sl<PrayerServiceEnhanced>().getTodayPrayerTimes()
      : Future.value();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(appText(context, 'ثباتي', 'My streak')),
      actions: [
        IconButton(
          tooltip: appText(context, 'مشاركة الثبات', 'Share your streak'),
          onPressed: () => shareStreak(context, Streak.read()),
          icon: const Icon(Icons.ios_share_rounded),
        ),
      ],
    ),
    body: SafeArea(
      top: false,
      child: ContentFrame(
        maxWidth: 640,
        child: ValueListenableBuilder(
          valueListenable: WorshipLog.box.listenable(),
          builder: (context, _, _) => _content(context, Streak.read()),
        ),
      ),
    ),
  );

  Widget _content(BuildContext context, Streak streak) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
    children: [
      StreakHero(
        streak: streak,
        footer: Padding(
          padding: const EdgeInsets.only(top: 18),
          child: _Milestone(streak: streak),
        ),
      ),
      if (!streak.todayDone) ...[
        const SizedBox(height: 12),
        const _WaysToContinue(),
      ],
      const SizedBox(height: 20),
      FutureBuilder(
        future: _schedule,
        builder: (context, schedule) => switch (schedule.data) {
          final day? => _TodayPrayers(schedule: day),
          null => const SizedBox.shrink(),
        },
      ),
      _Totals(streak: streak),
      const SizedBox(height: 20),
      _Month(streak: streak),
      const SizedBox(height: 20),
      const HadithCard('5845'),
      const SizedBox(height: 8),
      _ExcusedToday(today: streak.today),
      TextButton.icon(
        onPressed: () => Navigator.pushNamed(context, AppRoutes.statistics),
        icon: const Icon(Icons.insights_outlined, size: 20),
        label: Text(appText(context, 'تفاصيل النشاط', 'Activity details')),
      ),
    ],
  );
}

class _Milestone extends StatelessWidget {
  const _Milestone({required this.streak});

  final Streak streak;

  @override
  Widget build(BuildContext context) {
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final format = MaterialLocalizations.of(context).formatDecimal;
    final left = streak.nextMilestone - streak.length;
    final style = Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(color: HomePalette.mist);
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: streak.progress,
            minHeight: 7,
            color: HomePalette.gold,
            backgroundColor: HomePalette.mist.withValues(alpha: .2),
          ),
        ),
        const SizedBox(height: 7),
        Row(
          children: [
            Expanded(
              child: Text(
                appText(
                  context,
                  'المحطة التالية: ${daysLabel(streak.nextMilestone, format(streak.nextMilestone), arabic: arabic)}',
                  'Next milestone: ${daysLabel(streak.nextMilestone, format(streak.nextMilestone), arabic: arabic)}',
                ),
                style: style,
              ),
            ),
            Text(
              appText(
                context,
                'بقي ${daysLabel(left, format(left), arabic: true)}',
                '${daysLabel(left, format(left), arabic: false)} to go',
              ),
              style: style,
            ),
          ],
        ),
      ],
    );
  }
}

class _WaysToContinue extends StatelessWidget {
  const _WaysToContinue();

  @override
  Widget build(BuildContext context) {
    final ways = [
      (
        Icons.fingerprint_rounded,
        appText(context, 'تسبيح', 'Tasbeeh'),
        AppRoutes.sebha,
      ),
      (
        Icons.wb_twilight_rounded,
        appText(context, 'أذكار', 'Adhkar'),
        AppRoutes.azkar,
      ),
      (
        Icons.menu_book_outlined,
        appText(context, 'صفحة قرآن', 'A Quran page'),
        AppRoutes.mushafReader,
      ),
    ];
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          for (final (icon, label, route) in ways)
            Expanded(
              child: AppActionTile(
                icon: icon,
                label: label,
                onTap: () => Navigator.pushNamed(context, route),
              ),
            ),
        ],
      ),
    );
  }
}

class _TodayPrayers extends StatelessWidget {
  const _TodayPrayers({required this.schedule});

  final DailyPrayerTimes schedule;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final date = WorshipLog.day(schedule.date);
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(appText(context, 'صلوات اليوم', "Today's prayers")),
          AppActionGroup(
            children: [
              for (final prayer in schedule.obligatoryPrayers)
                _prayer(context, prayer, date, now),
            ],
          ),
        ],
      ),
    );
  }

  Widget _prayer(
    BuildContext context,
    PrayerTimeData prayer,
    DateTime date,
    DateTime now,
  ) {
    final colors = HomePalette.of(context);
    final come = !prayer.time.isAfter(now);
    final logged = WorshipLog.prayerCompleted(prayer.name, date);
    final status = switch (WorshipLog.prayerStatus(prayer.name, date)) {
      PrayerStatus.congregation => appText(
        context,
        'في جماعة',
        'In congregation',
      ),
      PrayerStatus.alone => appText(context, 'منفردًا', 'On my own'),
      null when logged => appText(context, 'تم التسجيل', 'Logged'),
      null when come => appText(context, 'سجّلها', 'Log it'),
      null => prayerClock(context, prayer.time),
    };
    return ListTile(
      minTileHeight: 54,
      contentPadding: const EdgeInsetsDirectional.fromSTEB(16, 0, 14, 0),
      leading: Icon(
        prayerIcon(prayer.name),
        color: come ? colors.accent : colors.muted,
      ),
      title: Text(appText(context, prayer.nameArabic, prayer.name)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          Text(
            status,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: logged ? colors.accent : colors.muted,
              fontWeight: logged ? FontWeight.w700 : null,
            ),
          ),
          Icon(
            logged ? Icons.check_circle_rounded : Icons.circle_outlined,
            size: 21,
            color: logged ? colors.accent : colors.border,
          ),
        ],
      ),
      enabled: come,
      onTap: come
          ? () => _edit(context, PrayerCheckIn(prayer: prayer, date: date))
          : null,
    );
  }

  Future<void> _edit(BuildContext context, PrayerCheckIn checkIn) async {
    if (!WorshipLog.prayerCompleted(checkIn.prayer.name, checkIn.date)) {
      return showPrayerCheckIn(context, checkIn);
    }
    final name = appText(
      context,
      checkIn.prayer.nameArabic,
      checkIn.prayer.name,
    );
    Widget option(
      BuildContext sheet,
      IconData icon,
      String label,
      void Function() save,
    ) => AppActionRow(
      icon: icon,
      label: label,
      opensScreen: false,
      onTap: () {
        save();
        Navigator.pop(sheet);
      },
    );
    await showAppSheet<void>(
      context,
      (sheet) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppSheetHeading(
              title: appText(context, 'صلاة $name', '$name prayer'),
              horizontalPadding: 4,
            ),
            AppActionGroup(
              children: [
                for (final (status, icon, label) in [
                  (
                    PrayerStatus.congregation,
                    Icons.groups_2_outlined,
                    appText(context, 'في جماعة', 'In congregation'),
                  ),
                  (
                    PrayerStatus.alone,
                    Icons.person_outline_rounded,
                    appText(context, 'منفردًا', 'On my own'),
                  ),
                ])
                  option(
                    sheet,
                    icon,
                    label,
                    () => WorshipLog.setPrayerStatus(
                      checkIn.prayer.name,
                      checkIn.date,
                      status,
                    ),
                  ),
                option(
                  sheet,
                  Icons.undo_rounded,
                  appText(context, 'إلغاء التسجيل', 'Remove from the log'),
                  () => WorshipLog.setPrayerCompleted(
                    checkIn.prayer.name,
                    checkIn.date,
                    false,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Totals extends StatelessWidget {
  const _Totals({required this.streak});

  final Streak streak;

  @override
  Widget build(BuildContext context) {
    final format = MaterialLocalizations.of(context).formatDecimal;
    final today = streak.today;
    var together = 0;
    for (var offset = 0; offset < 30; offset++) {
      together += WorshipLog.congregationCount(
        DateTime(today.year, today.month, today.day - offset),
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          for (final (value, label) in [
            (streak.longest, appText(context, 'أطول ثبات', 'Longest streak')),
            (
              WorshipLog.activeDays().length,
              appText(context, 'أيام العبادة', 'Days of worship'),
            ),
            (
              together,
              appText(
                context,
                'جماعة في ${format(30)} يومًا',
                'In congregation, 30 days',
              ),
            ),
          ])
            Expanded(
              child: _Total(value: format(value), label: label),
            ),
        ],
      ),
    );
  }
}

class _Total extends StatelessWidget {
  const _Total({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = HomePalette.of(context);
    final type = Theme.of(context).textTheme;
    return MergeSemantics(
      child: HomePanel(
        radius: 16,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 13, 8, 12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                value,
                style: type.headlineSmall?.copyWith(
                  color: colors.accent,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                label,
                textAlign: TextAlign.center,
                style: type.bodySmall?.copyWith(color: colors.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// This month as a calendar of worship days.
class _Month extends StatelessWidget {
  const _Month({required this.streak});

  final Streak streak;

  @override
  Widget build(BuildContext context) {
    final colors = HomePalette.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final format = MaterialLocalizations.of(context);
    final first = DateTime(streak.today.year, streak.today.month);
    final count = DateUtils.getDaysInMonth(first.year, first.month);
    final lead = (first.weekday - format.firstDayOfWeekIndex) % 7;
    final names = DateFormat.EEEE(locale);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle('${DateFormat.MMMM(locale).format(first)} ${first.year}'),
        HomePanel(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
            child: Column(
              children: [
                for (var row = 0; row * 7 < lead + count; row++)
                  Row(
                    children: [
                      for (var column = 0; column < 7; column++)
                        Expanded(
                          child: switch (row * 7 + column - lead + 1) {
                            final day when day < 1 || day > count =>
                              const SizedBox.shrink(),
                            final day => _cell(
                              context,
                              colors,
                              format.formatDecimal(day),
                              DateTime(first.year, first.month, day),
                              names,
                            ),
                          },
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

  Widget _cell(
    BuildContext context,
    HomePalette colors,
    String number,
    DateTime day,
    DateFormat names,
  ) {
    final state = streak.stateOf(day);
    final done = state == StreakDay.done;
    final today = day == streak.today;
    return Semantics(
      label:
          '${names.format(day)} $number'
          '${done ? '، ${appText(context, 'تم', 'done')}' : ''}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Center(
          child: Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: done
                  ? HomePalette.gold
                  : state == StreakDay.excused
                  ? colors.raised
                  : null,
              border: today && !done
                  ? Border.all(color: colors.accent, width: 1.4)
                  : null,
            ),
            child: Text(
              number,
              textScaler: MediaQuery.textScalerOf(
                context,
              ).clamp(maxScaleFactor: 1.3),
              style: TextStyle(
                fontSize: 12.5,
                height: 1.2,
                fontWeight: done || today ? FontWeight.w800 : FontWeight.w500,
                color: done
                    ? HomePalette.onGold
                    : state == StreakDay.future
                    ? colors.muted.withValues(alpha: .55)
                    : colors.muted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ExcusedToday extends StatelessWidget {
  const _ExcusedToday({required this.today});

  final DateTime today;

  @override
  Widget build(BuildContext context) => SwitchListTile.adaptive(
    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
    title: Text(appText(context, 'لديّ عذر شرعي اليوم', 'I am excused today')),
    subtitle: Text(
      appText(
        context,
        'لا نسألك عن الصلاة، ولا ينقطع ثباتك',
        'We do not ask about prayers, and your streak is not broken',
      ),
    ),
    value: WorshipLog.isExcused(today),
    onChanged: (value) => WorshipLog.setExcused(today, value),
  );
}

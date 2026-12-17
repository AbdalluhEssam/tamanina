import 'package:flutter/material.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../core/constants/app_constants.dart';
import '../../core/widgets/tamanina_ui.dart';
import '../home/ui/widgets/home_visuals.dart';
import '../statistics/data/worship_activity.dart';

class RamadanPeriod {
  RamadanPeriod(DateTime date)
    : date = WorshipLog.day(date),
      hijri = HijriCalendar.fromDate(date);

  final DateTime date;
  final HijriCalendar hijri;

  bool get isRamadan => hijri.hMonth == 9;
  int get year => hijri.hYear + (hijri.hMonth > 9 ? 1 : 0);
  DateTime get start => hijri.hijriToGregorian(year, 9, 1);
  int get daysUntilStart => _utcDay(start).difference(_utcDay(date)).inDays;
  int get daysInMonth => hijri.getDaysInMonth(year, 9);

  int get activeDays => !isRamadan
      ? 0
      : List.generate(
          hijri.hDay,
          (index) => DateTime(start.year, start.month, start.day + index),
        ).where((day) => WorshipLog.hasActivity(day)).length;

  static DateTime _utcDay(DateTime date) =>
      DateTime.utc(date.year, date.month, date.day);
}

class RamadanScreen extends StatelessWidget {
  const RamadanScreen({super.key, this.date});

  final DateTime? date;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(appText(context, 'رفيق رمضان', 'Ramadan companion')),
    ),
    body: SafeArea(
      top: false,
      child: ContentFrame(
        maxWidth: 640,
        child: WorshipLog.isAvailable
            ? ValueListenableBuilder(
                valueListenable: WorshipLog.box.listenable(),
                builder: (context, _, _) => _content(context),
              )
            : _content(context),
      ),
    ),
  );

  Widget _content(BuildContext context) {
    final period = RamadanPeriod(date ?? DateTime.now());
    final type = Theme.of(context).textTheme;
    final palette = HomePalette.of(context);
    final local = MaterialLocalizations.of(context);
    final start = local.formatMediumDate(period.start);
    final days = local.formatDecimal(
      period.isRamadan ? period.activeDays : period.daysUntilStart,
    );
    final dayOfMonth = local.formatDecimal(period.hijri.hDay);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      children: [
        HomePanel(
          background: HomePalette.deepGreen,
          border: HomePalette.deepGreen,
          artwork: Stack(
            fit: StackFit.expand,
            children: [
              const HomeArt('assets/images/journey_mosque.webp'),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      HomePalette.night.withValues(alpha: .1),
                      HomePalette.night,
                    ],
                  ),
                ),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 58, 22, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.nights_stay_outlined,
                  color: HomePalette.gold,
                  size: 29,
                ),
                const SizedBox(height: 14),
                Text(
                  period.isRamadan
                      ? appText(
                          context,
                          '$dayOfMonth رمضان',
                          'Ramadan $dayOfMonth',
                        )
                      : appText(
                          context,
                          'قبل رمضان',
                          'Before Ramadan',
                        ),
                  style: type.headlineMedium?.copyWith(
                    color: HomePalette.ivory,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  period.isRamadan
                      ? appText(
                          context,
                          'سجلت نشاطًا في $days من أيام رمضان.',
                          'You have logged activity on $days days this Ramadan.',
                        )
                      : appText(
                          context,
                          'متبقّي $days يومًا حسب التقويم. البداية المتوقعة $start.',
                          '$days days to go. Expected start $start.',
                        ),
                  style: type.bodyMedium?.copyWith(color: HomePalette.mist),
                ),
                if (period.isRamadan) ...[
                  const SizedBox(height: 12),
                  LinearProgressIndicator(
                    value: period.activeDays / period.daysInMonth,
                    color: HomePalette.gold,
                    backgroundColor: HomePalette.mist.withValues(alpha: .24),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        Text(
          appText(context, 'ورد اليوم', 'Today’s worship'),
          style: type.titleLarge,
        ),
        const SizedBox(height: 10),
        HomePanel(
          child: Column(
            children: [
              for (final (index, entry) in [
                (
                  AppRoutes.mushafReader,
                  WorshipActivity.quran,
                  Icons.menu_book_outlined,
                  'اقرأ من المصحف',
                  'Read the Mushaf',
                ),
                (
                  AppRoutes.hifz,
                  WorshipActivity.hifz,
                  Icons.mic_none_rounded,
                  'سمّع من حفظك',
                  'Recite from memory',
                ),
                (
                  AppRoutes.azkar,
                  WorshipActivity.adhkar,
                  Icons.wb_twilight_rounded,
                  'اقرأ الأذكار',
                  'Read adhkar',
                ),
              ].indexed) ...[
                if (index > 0)
                  Divider(
                    height: 1,
                    indent: 16,
                    endIndent: 16,
                    color: palette.border,
                  ),
                ListTile(
                  minTileHeight: 62,
                  leading: Icon(entry.$3, color: palette.accent),
                  title: Text(appText(context, entry.$4, entry.$5)),
                  trailing:
                      WorshipLog.hasActivity(period.date, activity: entry.$2)
                      ? Icon(
                          Icons.check_circle_outline_rounded,
                          color: palette.accent,
                          semanticLabel: appText(
                            context,
                            'اكتمل اليوم',
                            'Done today',
                          ),
                        )
                      : Icon(appChevron(context)),
                  onTap: () => Navigator.pushNamed(context, entry.$1),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

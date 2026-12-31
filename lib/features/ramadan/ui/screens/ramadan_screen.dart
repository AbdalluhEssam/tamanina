// Hallmark · screen: Ramadan companion · existing Tamanina visual system
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../../../core/calendar/hijri_day.dart';
import '../../../../core/services/prayer_service_enhanced.dart';
import '../../../../core/services/service_locator.dart';
import '../../../../core/widgets/hadith_card.dart';
import '../../../../core/widgets/tamanina_ui.dart';
import '../../../home/ui/widgets/home_visuals.dart';
import '../../../khatma/ui/widgets/khatma_card.dart';
import '../../../statistics/data/worship_activity.dart';
import '../../data/fasting_log.dart';
import '../../data/ramadan_period.dart';
import '../widgets/fasting_month.dart';
import '../widgets/last_ten_nights.dart';
import '../widgets/owed_fasts.dart';
import '../widgets/ramadan_hero.dart';
import '../widgets/ramadan_settings_sheet.dart';
import '../widgets/ramadan_today.dart';
import 'imsakiya_screen.dart';
import 'ramadan_reading_screen.dart';

/// The companion before, during and after Ramadan.
class RamadanScreen extends StatefulWidget {
  const RamadanScreen({super.key, this.now = DateTime.now, this.prayers});

  final DateTime Function() now;

  /// Taken from the service locator when null.
  final PrayerServiceEnhanced? prayers;

  @override
  State<RamadanScreen> createState() => _RamadanScreenState();
}

class _RamadanScreenState extends State<RamadanScreen> {
  late final PrayerServiceEnhanced? _prayers =
      widget.prayers ??
      (sl.isRegistered<PrayerServiceEnhanced>()
          ? sl<PrayerServiceEnhanced>()
          : null);
  final _changes = Listenable.merge([
    HijriDay.shift,
    if (WorshipLog.isAvailable) WorshipLog.box.listenable(),
  ]);
  FastTimes? _times;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final service = _prayers;
    if (service == null) return;
    final now = widget.now();
    Future<DailyPrayerTimes?> day(int offset) =>
        service.getPrayerTimes(DateTime(now.year, now.month, now.day + offset));
    final yesterday = await day(-1);
    final tomorrow = await day(1);
    // Last, because the service remembers the day it was asked for.
    final today = await day(0);
    if (!mounted || yesterday == null || today == null || tomorrow == null) {
      return;
    }
    setState(
      () => _times = (yesterday: yesterday, today: today, tomorrow: tomorrow),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(appText(context, 'رفيق رمضان', 'Ramadan companion')),
      actions: [
        IconButton(
          tooltip: appText(context, 'ضبط رمضان', 'Ramadan settings'),
          onPressed: () => showRamadanSettings(context),
          icon: const Icon(Icons.tune_rounded),
        ),
      ],
    ),
    body: SafeArea(
      top: false,
      child: ContentFrame(
        maxWidth: 640,
        child: ListenableBuilder(
          listenable: _changes,
          builder: (context, _) => _content(context),
        ),
      ),
    ),
  );

  /// Whether Fajr has not come yet, so that the night belongs to yesterday.
  bool get _beforeFajr {
    final fajr = _times?.today.fajr.time;
    return fajr != null && widget.now().isBefore(fajr);
  }

  Widget _content(BuildContext context) {
    final period = RamadanPeriod(widget.now());
    final today = period.date;
    final inRamadan = period.isRamadan;
    // A night starts at Maghrib on the day before it.
    final beforeFajr = _beforeFajr;
    final tonight = period.hijri.day + (beforeFajr ? 0 : 1);
    const gap = SizedBox(height: 22);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        RamadanHero(
          period: period,
          now: widget.now,
          times: _times,
          onElapsed: _load,
        ),
        if (inRamadan) ...[
          gap,
          RamadanToday(
            date: today,
            evening: beforeFajr
                ? DateTime(today.year, today.month, today.day - 1)
                : today,
          ),
          if (tonight >= LastTenNights.first &&
              tonight <= period.daysInMonth) ...[
            gap,
            LastTenNights(month: period.month, tonight: tonight),
          ],
          if (period.hijri.day >= period.daysInMonth - 2) ...[
            gap,
            const ZakatReminder(),
          ],
          gap,
          FastingMonth(month: period.month, today: today),
        ] else if (period.isShawwal) ...[
          gap,
          _ShawwalFasts(period: period),
        ],
        gap,
        KhatmaCard(today: today),
        gap,
        AppActionGroup(
          children: [
            AppActionRow(
              icon: Icons.calendar_month_outlined,
              label: appText(context, 'إمساكية الشهر', 'Month timetable'),
              onTap: _prayers == null
                  ? null
                  : () => _open(
                      ImsakiyaScreen(
                        month: period.month,
                        today: today,
                        prayers: _prayers,
                      ),
                    ),
            ),
            AppActionRow(
              icon: Icons.menu_book_outlined,
              label: appText(
                context,
                'أدعية وأحاديث رمضان',
                'Ramadan duas and hadith',
              ),
              onTap: () => _open(const RamadanReadingScreen()),
            ),
            AppActionRow(
              icon: Icons.notifications_active_outlined,
              label: appText(
                context,
                'تذكير السحور والإفطار',
                'Suhoor and iftar reminders',
              ),
              opensScreen: false,
              onTap: () => showRamadanSettings(context),
            ),
          ],
        ),
        gap,
        OwedFasts(today: today, canMakeUp: !inRamadan),
        gap,
        HadithCard(_hadithOfTheDay(period)),
      ],
    );
  }

  void _open(Widget screen) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));

  static const _duringRamadan = [
    '4196',
    '4498',
    '3546',
    '6271',
    '66270',
    '6179',
    '4438',
    '3738',
    '65240',
    '4202',
  ];

  static String _hadithOfTheDay(RamadanPeriod period) => period.isRamadan
      ? _duringRamadan[(period.hijri.day - 1) % _duringRamadan.length]
      : period.isShawwal
      ? '65523'
      // Owed days are made up before the next Ramadan arrives.
      : FastingLog.owed > 0
      ? '65504'
      : '10107';
}

/// The six voluntary fasts after Ramadan.
class _ShawwalFasts extends StatelessWidget {
  const _ShawwalFasts({required this.period});

  final RamadanPeriod period;

  @override
  Widget build(BuildContext context) {
    final palette = HomePalette.of(context);
    final type = Theme.of(context).textTheme;
    final format = MaterialLocalizations.of(context);
    final done = FastingLog.shawwalFasts(period.latest);
    final doneText = format.formatDecimal(done);
    final goal = format.formatDecimal(FastingLog.shawwalGoal);
    final eid = period.hijri.day == 1;
    final fasted = FastingLog.status(period.date) == FastStatus.fasted;
    return HomePanel(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              appText(context, 'ست من شوال', 'Six days of Shawwal'),
              style: type.titleLarge?.copyWith(color: palette.ink),
            ),
            const SizedBox(height: 10),
            Semantics(
              label: appText(
                context,
                '$doneText من $goal',
                '$doneText of $goal',
              ),
              child: Row(
                spacing: 8,
                children: [
                  for (var i = 0; i < FastingLog.shawwalGoal; i++)
                    Expanded(
                      child: Container(
                        height: 8,
                        decoration: BoxDecoration(
                          color: i < done ? HomePalette.gold : palette.raised,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (eid)
              Text(
                appText(
                  context,
                  'اليوم عيد، ولا صيام فيه. تبدأ من الغد.',
                  'Today is Eid, a day without fasting. Start from tomorrow.',
                ),
                style: type.bodyMedium?.copyWith(color: palette.muted),
              )
            else
              FilledButton.tonal(
                onPressed: () => FastingLog.setStatus(
                  period.date,
                  fasted ? null : FastStatus.fasted,
                ),
                child: Text(
                  fasted
                      ? appText(
                          context,
                          'سُجّل صيام اليوم',
                          'Today’s fast is logged',
                        )
                      : appText(context, 'سجّل صيام اليوم', 'Log today’s fast'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

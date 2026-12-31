import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/services/prayer_service_enhanced.dart';
import '../../../../core/services/service_locator.dart';
import '../../../../core/settings/settings_cubit.dart';
import '../../../../core/widgets/moon.dart';
import '../../../../core/widgets/tamanina_ui.dart';
import '../../../prayer_times/ui/screens/prayer_times_screen.dart';
import '../../../prayer_times/ui/widgets/next_prayer_panel.dart'
    show prayerClock;
import '../../../ramadan/data/ramadan_period.dart';
import '../../../ramadan/ui/widgets/ramadan_hero.dart' show ramadanWait;
import '../../../statistics/data/worship_activity.dart';
import '../widgets/home_daily_inspiration.dart';
import '../widgets/home_hero_card.dart';
import '../widgets/home_prayer_timeline.dart';
import '../widgets/home_quick_actions.dart';
import '../widgets/home_worship_tracker.dart';
import '../widgets/worship_hub.dart';
import '../widgets/home_visuals.dart';

class EnhancedHomeScreen extends StatefulWidget {
  const EnhancedHomeScreen({super.key, this.openTasbeeh});

  final VoidCallback? openTasbeeh;

  @override
  State<EnhancedHomeScreen> createState() => _EnhancedHomeScreenState();
}

class _EnhancedHomeScreenState extends State<EnhancedHomeScreen> {
  final _service = sl<PrayerServiceEnhanced>();
  late Future<({DailyPrayerTimes? today, PrayerTimeData? next})> _times;
  StreamSubscription<DailyPrayerTimes?>? _prayerSub;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _times = _loadTimes();
    _prayerSub = _service.prayerTimesStream.listen((_) => _refresh());
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _refresh());
  }

  void _refresh() {
    if (!mounted) return;
    setState(() {
      _times = _loadTimes();
    });
  }

  Future<({DailyPrayerTimes? today, PrayerTimeData? next})> _loadTimes() async {
    final today = await _service.getTodayPrayerTimes();
    final next = today == null
        ? null
        : today.nextPrayer ?? await _service.nextPrayer();
    return (today: today, next: next);
  }

  Future<void> _openPrayerTimes() async {
    await Navigator.pushNamed(context, AppRoutes.prayerTimes);
    _refresh();
  }

  Future<void> _changeCity() async {
    await choosePrayerCity(context);
    _refresh();
  }

  @override
  void dispose() {
    _prayerSub?.cancel();
    _timer?.cancel();
    super.dispose();
  }

  Widget _buildContent() {
    return FutureBuilder<({DailyPrayerTimes? today, PrayerTimeData? next})>(
      future: _times,
      builder: (context, snapshot) {
        final today = DateTime.now();
        final ramadan = RamadanPeriod(today);
        final schedule = snapshot.data?.today;
        final next = snapshot.data?.next;
        final loading =
            !snapshot.hasData &&
            snapshot.connectionState == ConnectionState.waiting;

        return RefreshIndicator(
          onRefresh: () async {
            _service.refreshLocation();
            _refresh();
            await _times;
          },
          child: ContentFrame(
            maxWidth: 640,
            child: ListView(
              key: const PageStorageKey('today-home'),
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                WorshipHub(
                  onOpenNotifications: () => Navigator.pushNamed(
                    context,
                    AppRoutes.notificationSettings,
                  ),
                  prayerCard: HomeHeroCard(
                    prayerTimes: schedule,
                    nextPrayer: next,
                    loading: loading,
                    onChangeCity: _changeCity,
                    onOpenPrayerTimes: _openPrayerTimes,
                    onOpenCalendar: () =>
                        Navigator.pushNamed(context, AppRoutes.calendar),
                    onPrayerReached: _refresh,
                  ),
                ),
                const SizedBox(height: 12),
                // During the month the companion comes first.
                if (ramadan.isRamadan) ...[
                  _RamadanEntry(
                    period: ramadan,
                    maghrib: schedule?.maghrib.time,
                  ),
                  const SizedBox(height: 12),
                ],
                _HifzEntry(today: today),
                const SizedBox(height: 12),
                HomeWorshipTracker(
                  today: today,
                  onOpenPrayerTimes: _openPrayerTimes,
                  onOpenQuran: () =>
                      Navigator.pushNamed(context, AppRoutes.mushafReader),
                  onOpenTasbeeh:
                      widget.openTasbeeh ??
                      () => Navigator.pushNamed(context, AppRoutes.sebha),
                  onOpenStatistics: () =>
                      Navigator.pushNamed(context, AppRoutes.statistics),
                  onOpenStreak: () =>
                      Navigator.pushNamed(context, AppRoutes.streak),
                ),
                const SizedBox(height: 9),
                HomePrayerTimeline(
                  today: today,
                  prayerTimes: schedule,
                  nextPrayer: next,
                  loading: loading,
                  onOpenAllPrayers: _openPrayerTimes,
                  onChooseCity: _changeCity,
                ),
                if (!ramadan.isRamadan) ...[
                  const SizedBox(height: 14),
                  _RamadanEntry(period: ramadan),
                ],
                const SizedBox(height: 14),
                const HomeQuickActions(),
                const SizedBox(height: 5),
                const HomeDailyInspiration(),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<SettingsCubit, SettingsState>(
      listener: (_, _) => _refresh(),
      child: WorshipLog.isAvailable
          ? ValueListenableBuilder(
              valueListenable: WorshipLog.box.listenable(),
              builder: (context, _, _) => _buildContent(),
            )
          : _buildContent(),
    );
  }
}

class _HifzEntry extends StatelessWidget {
  const _HifzEntry({required this.today});

  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final colors = HomePalette.of(context);
    final type = Theme.of(context).textTheme;
    final streak = WorshipLog.currentStreak(
      date: today,
      activity: WorshipActivity.hifz,
    );
    final days = MaterialLocalizations.of(context).formatDecimal(streak);
    return HomePanel(
      background: colors.raised,
      onTap: () => Navigator.pushNamed(context, AppRoutes.hifz),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 16, 12),
        child: Row(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: HomePalette.deepGreen,
                borderRadius: BorderRadius.circular(15),
              ),
              child: const SizedBox.square(
                dimension: 49,
                child: Icon(
                  Icons.mic_none_rounded,
                  color: HomePalette.gold,
                  size: 26,
                ),
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    appText(context, 'اختبر حفظك', 'Test your memorization'),
                    style: type.titleMedium?.copyWith(color: colors.ink),
                  ),
                  Text(
                    streak > 0
                        ? appText(
                            context,
                            'أيام التسميع المتتالية: $days',
                            'Recitation streak: $days days',
                          )
                        : appText(
                            context,
                            'سمّع صفحة من حفظك',
                            'Recite a page from memory',
                          ),
                    style: type.bodySmall?.copyWith(color: colors.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(appChevron(context), color: colors.accent, size: 19),
          ],
        ),
      ),
    );
  }
}

/// The way into the Ramadan companion. In Ramadan it shows today's moon, the
/// day and the time of iftar.
class _RamadanEntry extends StatelessWidget {
  const _RamadanEntry({required this.period, this.maghrib});

  final RamadanPeriod period;
  final DateTime? maghrib;

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    final format = MaterialLocalizations.of(context);
    final day = format.formatDecimal(period.hijri.day);
    final iftar = maghrib;
    final line = switch (period.isRamadan) {
      true when iftar != null && iftar.isAfter(DateTime.now()) => appText(
        context,
        'الإفطار ${prayerClock(context, iftar)}',
        'Iftar at ${prayerClock(context, iftar)}',
      ),
      true => appText(
        context,
        'وردك وصيامك وقيامك اليوم',
        'Your Quran, fast and night prayer today',
      ),
      false => ramadanWait(context, period),
    };
    return HomePanel(
      background: HomePalette.deepGreen,
      border: period.isRamadan ? HomePalette.gold.withValues(alpha: .4) : null,
      onTap: () => Navigator.pushNamed(context, AppRoutes.ramadan),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Moon(
              day: period.hijri.day,
              size: 38,
              light: HomePalette.goldLight,
              shade: HomePalette.mist.withValues(alpha: .18),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    period.isRamadan
                        ? appText(context, '$day رمضان', 'Ramadan $day')
                        : appText(context, 'رفيق رمضان', 'Ramadan companion'),
                    style: type.titleLarge?.copyWith(color: HomePalette.ivory),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    line,
                    style: type.bodySmall?.copyWith(color: HomePalette.mist),
                  ),
                ],
              ),
            ),
            Icon(appChevron(context), size: 19, color: HomePalette.gold),
          ],
        ),
      ),
    );
  }
}

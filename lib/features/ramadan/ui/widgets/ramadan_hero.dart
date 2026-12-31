// Hallmark · component: Ramadan hero · existing Tamanina visual system
import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/services/prayer_service_enhanced.dart';
import '../../../../core/widgets/moon.dart';
import '../../../../core/widgets/tamanina_ui.dart';
import '../../../home/ui/widgets/home_visuals.dart';
import '../../../prayer_times/ui/widgets/next_prayer_panel.dart'
    show prayerClock;
import '../../../statistics/data/streak.dart' show daysLabel;
import '../../data/fast_clock.dart';
import '../../data/ramadan_period.dart';

/// Prayer times for the day before, the day itself and the day after.
typedef FastTimes = ({
  DailyPrayerTimes yesterday,
  DailyPrayerTimes today,
  DailyPrayerTimes tomorrow,
});

/// The day of Ramadan with its moon, and the wait for iftar or for Fajr.
class RamadanHero extends StatelessWidget {
  const RamadanHero({
    super.key,
    required this.period,
    required this.now,
    this.times,
    this.onElapsed,
  });

  final RamadanPeriod period;
  final DateTime Function() now;
  final FastTimes? times;

  /// Called once when the wait ends, so newer times can be loaded.
  final VoidCallback? onElapsed;

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    final local = MaterialLocalizations.of(context);
    final times = this.times;
    final (title, line) = _lines(context, local);
    return HomePanel(
      radius: 24,
      background: HomePalette.deepGreen,
      border: HomePalette.gold.withValues(alpha: .28),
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
                  HomePalette.night.withValues(alpha: .3),
                  HomePalette.night.withValues(alpha: .94),
                ],
              ),
            ),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: type.headlineMedium?.copyWith(
                          color: HomePalette.ivory,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        line,
                        style: type.bodyMedium?.copyWith(
                          color: HomePalette.mist,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Moon(
                  day: period.hijri.day,
                  size: 62,
                  light: HomePalette.goldLight,
                  shade: HomePalette.mist.withValues(alpha: .16),
                ),
              ],
            ),
            if (period.isRamadan && times != null) ...[
              const SizedBox(height: 26),
              FastCountdown(times: times, now: now, onElapsed: onElapsed),
            ],
          ],
        ),
      ),
    );
  }

  (String, String) _lines(BuildContext context, MaterialLocalizations local) {
    if (period.isRamadan) {
      final day = local.formatDecimal(period.hijri.day);
      return (
        appText(context, '$day رمضان', 'Ramadan $day'),
        local.formatFullDate(period.date),
      );
    }
    if (period.isShawwal && period.hijri.day <= 3) {
      return (
        appText(
          context,
          'تقبّل الله منا ومنكم',
          'May Allah accept from us all',
        ),
        appText(context, 'أيام عيد الفطر المبارك', 'The days of Eid al-Fitr'),
      );
    }
    final wait = ramadanWait(context, period);
    if (period.isShawwal) {
      final day = local.formatDecimal(period.hijri.day);
      return (appText(context, '$day شوال', '$day Shawwal'), wait);
    }
    final start = local.formatMediumDate(period.start);
    return (
      wait,
      appText(
        context,
        'البداية المتوقعة $start، والعبرة برؤية الهلال.',
        'Expected on $start, once the moon is sighted.',
      ),
    );
  }
}

/// How long is left until the first day of Ramadan.
String ramadanWait(BuildContext context, RamadanPeriod period) {
  final days = period.daysUntilStart;
  final number = MaterialLocalizations.of(context).formatDecimal(days);
  return days == 1
      ? appText(context, 'رمضان غدًا', 'Ramadan is tomorrow')
      : appText(
          context,
          '${daysLabel(days, number, arabic: true)} على رمضان',
          '$number days to Ramadan',
        );
}

/// Counts down to Maghrib while fasting, and to Fajr during the night.
class FastCountdown extends StatefulWidget {
  const FastCountdown({
    super.key,
    required this.times,
    required this.now,
    this.onElapsed,
  });

  final FastTimes times;
  final DateTime Function() now;
  final VoidCallback? onElapsed;

  @override
  State<FastCountdown> createState() => _FastCountdownState();
}

class _FastCountdownState extends State<FastCountdown> {
  late final Timer _timer;
  late FastClock _clock = _read();
  late DateTime _reloadAt = _midnight();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void didUpdateWidget(FastCountdown old) {
    super.didUpdateWidget(old);
    if (old.times != widget.times) {
      _clock = _read();
      _reloadAt = _midnight();
    }
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  FastClock _read() => FastClock.at(
    widget.now(),
    yesterday: widget.times.yesterday,
    today: widget.times.today,
    tomorrow: widget.times.tomorrow,
  );

  DateTime _midnight() {
    final now = widget.now();
    return DateTime(now.year, now.month, now.day + 1);
  }

  void _tick() {
    setState(() => _clock = _read());
    if (!widget.now().isBefore(_reloadAt)) {
      _reloadAt = _midnight();
      widget.onElapsed?.call();
    }
  }

  static String _clockFace(Duration left) {
    final seconds = left.isNegative ? 0 : left.inSeconds;
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(seconds ~/ 3600)}:${two(seconds ~/ 60 % 60)}'
        ':${two(seconds % 60)}';
  }

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    final lastThird = _clock.lastThird;
    final times = lastThird == null
        ? [
            (appText(context, 'الفجر', 'Fajr'), widget.times.today.fajr.time),
            (appText(context, 'المغرب', 'Maghrib'), _clock.until),
            (appText(context, 'العشاء', 'Isha'), widget.times.today.isha.time),
          ]
        : [
            (appText(context, 'الثلث الأخير', 'Last third'), lastThird),
            (
              appText(context, 'الإمساك', 'Imsak'),
              _clock.until.subtract(FastClock.precaution),
            ),
            (appText(context, 'الفجر', 'Fajr'), _clock.until),
          ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _clock.fasting
                    ? appText(context, 'باقي على الإفطار', 'Until iftar')
                    : appText(context, 'باقي على الفجر', 'Until Fajr'),
                style: type.titleSmall?.copyWith(color: HomePalette.mist),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  _clockFace(_clock.left),
                  textDirection: TextDirection.ltr,
                  style: type.displayMedium?.copyWith(
                    color: HomePalette.goldLight,
                    fontWeight: FontWeight.w800,
                    height: 1.25,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        ExcludeSemantics(
          child: LinearProgressIndicator(
            value: _clock.progress,
            minHeight: 6,
            color: HomePalette.gold,
            backgroundColor: HomePalette.mist.withValues(alpha: .24),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            for (final (label, time) in times) _Time(label: label, time: time),
          ],
        ),
      ],
    );
  }
}

class _Time extends StatelessWidget {
  const _Time({required this.label, required this.time});

  final String label;
  final DateTime time;

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    return Expanded(
      child: MergeSemantics(
        child: Column(
          children: [
            Text(
              label,
              style: type.bodySmall?.copyWith(color: HomePalette.mist),
            ),
            Text(
              prayerClock(context, time),
              textAlign: TextAlign.center,
              style: type.titleSmall?.copyWith(
                color: HomePalette.ivory,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

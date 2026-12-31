// Hallmark · screen: Ramadan timetable · existing Tamanina visual system
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/services/location_service.dart' show localizedCityName;
import '../../../../core/services/prayer_service_enhanced.dart';
import '../../../../core/services/share_picture.dart';
import '../../../../core/widgets/tamanina_ui.dart';
import '../../../home/ui/widgets/home_visuals.dart';
import '../../data/fast_clock.dart';
import '../../data/ramadan_period.dart';

/// The prayer times of every day of Ramadan, to read or to share.
class ImsakiyaScreen extends StatefulWidget {
  const ImsakiyaScreen({
    super.key,
    required this.month,
    required this.today,
    required this.prayers,
  });

  final RamadanMonth month;
  final DateTime today;
  final PrayerServiceEnhanced prayers;

  @override
  State<ImsakiyaScreen> createState() => _ImsakiyaScreenState();
}

class _ImsakiyaScreenState extends State<ImsakiyaScreen> {
  late final Future<List<DailyPrayerTimes>> _days = _load();
  final _picture = GlobalKey();
  bool _sharing = false;

  Future<List<DailyPrayerTimes>> _load() async => [
    for (final date in widget.month.dates)
      ?await widget.prayers.getPrayerTimes(date),
  ];

  Future<void> _share(BuildContext button) async {
    setState(() => _sharing = true);
    try {
      await sharePicture(button, _picture, name: 'tamanina-imsakiya');
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              appText(
                context,
                'تعذّرت المشاركة الآن',
                'Could not share right now',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _days,
    builder: (context, snapshot) {
      final days = snapshot.data ?? const <DailyPrayerTimes>[];
      return Scaffold(
        appBar: AppBar(
          title: Text(appText(context, 'إمساكية رمضان', 'Ramadan timetable')),
          actions: [
            Builder(
              builder: (button) => IconButton(
                tooltip: appText(
                  context,
                  'شارك الإمساكية',
                  'Share the timetable',
                ),
                onPressed: days.isEmpty || _sharing
                    ? null
                    : () => _share(button),
                icon: const Icon(Icons.ios_share_rounded),
              ),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: ContentFrame(
            maxWidth: 640,
            child: switch (snapshot.connectionState) {
              ConnectionState.done when days.isNotEmpty =>
                SingleChildScrollView(
                  child: RepaintBoundary(
                    key: _picture,
                    child: ImsakiyaTable(
                      month: widget.month,
                      days: days,
                      today: widget.today,
                    ),
                  ),
                ),
              ConnectionState.done => Center(
                child: Text(
                  appText(
                    context,
                    'اختر مدينتك أولًا من مواقيت الصلاة.',
                    'Choose your city in prayer times first.',
                  ),
                ),
              ),
              _ => const ListSkeleton(rows: 8),
            },
          ),
        ),
      );
    },
  );
}

class ImsakiyaTable extends StatelessWidget {
  const ImsakiyaTable({
    super.key,
    required this.month,
    required this.days,
    required this.today,
  });

  final RamadanMonth month;
  final List<DailyPrayerTimes> days;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final palette = HomePalette.of(context);
    final type = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).languageCode;
    final arabic = locale == 'ar';
    final format = MaterialLocalizations.of(context);
    final date = DateFormat('E d/M', locale);
    final clock = DateFormat('h:mm', locale);
    final city = days.first.cityName;
    final headings = [
      '',
      appText(context, 'اليوم', 'Day'),
      appText(context, 'الإمساك', 'Imsak'),
      appText(context, 'الفجر', 'Fajr'),
      appText(context, 'الظهر', 'Dhuhr'),
      appText(context, 'العصر', 'Asr'),
      appText(context, 'المغرب', 'Maghrib'),
      appText(context, 'العشاء', 'Isha'),
    ];

    Widget cell(String text, {TextStyle? style, double vertical = 7}) =>
        Padding(
          padding: EdgeInsets.symmetric(vertical: vertical, horizontal: 1),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(text, textAlign: TextAlign.center, style: style),
          ),
        );

    final plain = type.bodyMedium?.copyWith(color: palette.ink, height: 1.2);
    final strong = plain?.copyWith(
      color: palette.accent,
      fontWeight: FontWeight.w800,
    );
    return ColoredBox(
      color: palette.background,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 18),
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
                        appText(
                          context,
                          'رمضان ${month.year}',
                          'Ramadan ${month.year}',
                        ),
                        style: type.titleLarge?.copyWith(color: palette.ink),
                      ),
                      if (city.isNotEmpty)
                        Text(
                          localizedCityName(city, arabic: arabic),
                          style: type.bodyMedium?.copyWith(
                            color: palette.muted,
                          ),
                        ),
                    ],
                  ),
                ),
                const BrandMark(size: 28),
                const SizedBox(width: 8),
                Text(
                  appText(context, 'طمأنينة', 'Tamanina'),
                  style: type.titleMedium?.copyWith(
                    color: palette.ink,
                    fontFamily: 'Reem Kufi',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            HomePanel(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                child: Table(
                  columnWidths: const {
                    0: FlexColumnWidth(.55),
                    1: FlexColumnWidth(1.6),
                  },
                  defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                  children: [
                    TableRow(
                      children: [
                        for (final heading in headings)
                          cell(
                            heading,
                            style: type.labelMedium?.copyWith(
                              color: palette.muted,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                      ],
                    ),
                    for (final (index, day) in days.indexed)
                      TableRow(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          color: month.dateOf(index + 1) == today
                              ? HomePalette.gold.withValues(alpha: .26)
                              : index.isEven
                              ? palette.raised
                              : null,
                        ),
                        children: [
                          cell(
                            format.formatDecimal(index + 1),
                            style: plain?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          cell(
                            date.format(month.dateOf(index + 1)),
                            style: plain?.copyWith(fontSize: 11),
                          ),
                          cell(
                            clock.format(FastClock.imsak(day)),
                            style: plain,
                          ),
                          cell(clock.format(day.fajr.time), style: strong),
                          cell(clock.format(day.dhuhr.time), style: plain),
                          cell(clock.format(day.asr.time), style: plain),
                          cell(clock.format(day.maghrib.time), style: strong),
                          cell(clock.format(day.isha.time), style: plain),
                        ],
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              appText(
                context,
                'الإمساك قبل الفجر بعشر دقائق احتياطًا، والصيام يبدأ من الفجر. '
                    'قد يتقدّم الشهر أو يتأخّر يومًا حسب رؤية الهلال.',
                'Imsak is ten minutes before Fajr as a precaution; the fast '
                    'starts at Fajr. The month may move by a day with the moon.',
              ),
              textAlign: TextAlign.center,
              style: type.bodySmall?.copyWith(color: palette.muted),
            ),
          ],
        ),
      ),
    );
  }
}

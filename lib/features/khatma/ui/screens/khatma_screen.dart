// Hallmark · screen: khatma · existing Tamanina visual system
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../../../core/widgets/hadith_card.dart';
import '../../../../core/widgets/section_title.dart';
import '../../../../core/widgets/tamanina_ui.dart';
import '../../../home/ui/widgets/home_visuals.dart';
import '../../../quran/ui/screens/simple_mushaf_page_screen.dart';
import '../../../ramadan/data/ramadan_period.dart';
import '../../../statistics/data/streak.dart' show daysLabel;
import '../../../statistics/data/worship_activity.dart';
import '../../data/khatma_plan.dart';
import '../widgets/khatma_card.dart' show khatmaLine, pagesLabel;
import '../widgets/khatma_ring.dart';

/// Plans a reading of the whole Quran and keeps the reader's place in it.
class KhatmaScreen extends StatelessWidget {
  const KhatmaScreen({super.key, this.now = DateTime.now});

  final DateTime Function() now;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(appText(context, 'الختمة', 'Khatma'))),
    body: SafeArea(
      top: false,
      child: ContentFrame(
        maxWidth: 640,
        child: ValueListenableBuilder(
          valueListenable: WorshipLog.box.listenable(),
          builder: (context, _, _) {
            final today = WorshipLog.day(now());
            return switch (KhatmaPlan.saved()) {
              final plan? => _Progress(plan: plan, today: today),
              null => _Setup(today: today),
            };
          },
        ),
      ),
    ),
  );
}

class _Setup extends StatefulWidget {
  const _Setup({required this.today});

  final DateTime today;

  @override
  State<_Setup> createState() => _SetupState();
}

class _SetupState extends State<_Setup> {
  late final _ramadan = RamadanPeriod(widget.today);
  late DateTime _start = _ramadanStart;
  late int _days = _ramadanDays;
  int _times = 1;

  DateTime get _ramadanStart =>
      _ramadan.isRamadan ? widget.today : _ramadan.start;

  int get _ramadanDays => _ramadan.isRamadan
      ? _ramadan.daysInMonth - _ramadan.hijri.day + 1
      : _ramadan.daysInMonth;

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    final palette = HomePalette.of(context);
    final format = MaterialLocalizations.of(context);
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final daily = (KhatmaPlan.mushafPages * _times / _days).ceil();
    final afterPrayer = (daily / 5).ceil();
    String pages(int count) =>
        pagesLabel(count, format.formatDecimal(count), arabic: arabic);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        HomePanel(
          radius: 24,
          background: HomePalette.deepGreen,
          border: HomePalette.gold.withValues(alpha: .28),
          artwork: const Opacity(
            opacity: .35,
            child: HomeArt('assets/images/journey_quran.webp'),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 34, 20, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  appText(
                    context,
                    '${pages(daily)} كل يوم',
                    '${pages(daily)} a day',
                  ),
                  style: type.headlineMedium?.copyWith(
                    color: HomePalette.goldLight,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  appText(
                    context,
                    'نحو ${pages(afterPrayer)} بعد كل صلاة',
                    'About ${pages(afterPrayer)} after each prayer',
                  ),
                  style: type.bodyLarge?.copyWith(color: HomePalette.mist),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 22),
        SectionTitle(appText(context, 'متى تختم؟', 'Over how long?')),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: Text(
                _ramadan.isRamadan
                    ? appText(context, 'ما بقي من رمضان', 'The rest of Ramadan')
                    : appText(context, 'في رمضان القادم', 'Next Ramadan'),
              ),
              selected: _start == _ramadanStart && _days == _ramadanDays,
              onSelected: (_) => setState(() {
                _start = _ramadanStart;
                _days = _ramadanDays;
              }),
            ),
            for (final days in const [30, 60, 90, 180])
              ChoiceChip(
                label: Text(
                  daysLabel(days, format.formatDecimal(days), arabic: arabic),
                ),
                selected: _start == widget.today && _days == days,
                onSelected: (_) => setState(() {
                  _start = widget.today;
                  _days = days;
                }),
              ),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: Text(
                appText(context, 'عدد الختمات', 'How many readings'),
                style: type.titleMedium?.copyWith(color: palette.ink),
              ),
            ),
            IconButton(
              tooltip: appText(context, 'أقل', 'Fewer'),
              onPressed: _times == 1 ? null : () => setState(() => _times--),
              icon: const Icon(Icons.remove_rounded),
            ),
            Text(
              format.formatDecimal(_times),
              style: type.titleLarge?.copyWith(color: palette.ink),
            ),
            IconButton(
              tooltip: appText(context, 'أكثر', 'More'),
              onPressed: _times == KhatmaPlan.maxTimes
                  ? null
                  : () => setState(() => _times++),
              icon: const Icon(Icons.add_rounded),
            ),
          ],
        ),
        const SizedBox(height: 18),
        FilledButton(
          onPressed: () =>
              KhatmaPlan(start: _start, days: _days, times: _times).save(),
          child: Text(
            _start.isAfter(widget.today)
                ? appText(
                    context,
                    'جهّز ختمة رمضان',
                    'Prepare the Ramadan khatma',
                  )
                : appText(context, 'ابدأ الختمة', 'Start the khatma'),
          ),
        ),
        const SizedBox(height: 22),
        const HadithCard('6275'),
      ],
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.plan, required this.today});

  final KhatmaPlan plan;
  final DateTime today;

  Future<void> _choosePlace(BuildContext context) async {
    final page = await showQuranPageDialog(
      context,
      current: KhatmaPlan.mushafPage(plan.done == 0 ? 1 : plan.done),
      pageCount: KhatmaPlan.mushafPages,
    );
    if (page == null) return;
    final before = (plan.round - 1) * KhatmaPlan.mushafPages;
    await plan.reach(before + page, today).save();
  }

  Future<void> _discard(BuildContext context) async {
    final confirmed = await showAppPrompt(
      context,
      icon: Icons.restart_alt_rounded,
      title: appText(context, 'ختمة جديدة؟', 'Start a new khatma?'),
      body: appText(
        context,
        'سيُحذف موضعك في هذه الختمة.',
        'Your place in this one will be removed.',
      ),
      action: appText(context, 'ختمة جديدة', 'Start new'),
      cancel: appText(context, 'رجوع', 'Back'),
      destructive: true,
    );
    if (confirmed == true) await KhatmaPlan.discard();
  }

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    final format = MaterialLocalizations.of(context);
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final left = plan.daysLeft(today);
    final done = format.formatDecimal(plan.done);
    final pages = format.formatDecimal(plan.pages);
    final early = today.isBefore(plan.start);
    final portionDone = plan.isPortionDone(today);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        HomePanel(
          radius: 24,
          background: HomePalette.deepGreen,
          border: HomePalette.gold.withValues(alpha: .28),
          artwork: const Opacity(
            opacity: .3,
            child: HomeArt('assets/images/journey_quran.webp'),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 26, 18, 20),
            child: Column(
              children: [
                KhatmaRing(progress: plan.progress, size: 124),
                const SizedBox(height: 16),
                Text(
                  khatmaLine(context, plan, today),
                  textAlign: TextAlign.center,
                  style: type.titleLarge?.copyWith(
                    color: HomePalette.ivory,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  [
                    appText(
                      context,
                      '$done من $pages صفحة',
                      '$done of $pages pages',
                    ),
                    if (plan.times > 1)
                      appText(
                        context,
                        'الختمة ${format.formatDecimal(plan.round)} من ${format.formatDecimal(plan.times)}',
                        'Reading ${format.formatDecimal(plan.round)} of ${format.formatDecimal(plan.times)}',
                      ),
                    if (!plan.isFinished)
                      early
                          ? appText(
                              context,
                              'تبدأ ${format.formatMediumDate(plan.start)}',
                              'Starts ${format.formatMediumDate(plan.start)}',
                            )
                          : appText(
                              context,
                              'باقي ${daysLabel(left, format.formatDecimal(left), arabic: arabic)}',
                              '${daysLabel(left, format.formatDecimal(left), arabic: arabic)} left',
                            ),
                  ].join(' • '),
                  textAlign: TextAlign.center,
                  style: type.bodyMedium?.copyWith(color: HomePalette.mist),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (plan.isFinished)
          FilledButton(
            onPressed: KhatmaPlan.discard,
            child: Text(
              appText(context, 'ابدأ ختمة جديدة', 'Start a new khatma'),
            ),
          )
        else ...[
          FilledButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) =>
                    SimpleMushafPageScreen(initialPage: plan.nextPage),
              ),
            ),
            icon: const Icon(Icons.menu_book_rounded),
            label: Text(
              appText(
                context,
                'اقرأ من صفحة ${format.formatDecimal(plan.nextPage)}',
                'Read from page ${format.formatDecimal(plan.nextPage)}',
              ),
            ),
          ),
          if (!portionDone) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => plan.reach(plan.portion(today).to, today).save(),
              icon: const Icon(Icons.check_rounded),
              label: Text(
                appText(
                  context,
                  'أتممت ورد اليوم',
                  'I finished today’s reading',
                ),
              ),
            ),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 10, 4, 18),
            child: Text(
              appText(
                context,
                'يتقدّم موضعك وحده كلما قرأت صفحة وقلبتها في المصحف. '
                    'وإن فاتك يوم وزّعنا صفحاته على ما بقي.',
                'Your place moves on as you read and turn pages in the '
                    'Mushaf. Pages from a missed day are spread over the rest.',
              ),
              style: type.bodySmall?.copyWith(
                color: HomePalette.of(context).muted,
              ),
            ),
          ),
          AppActionGroup(
            children: [
              AppActionRow(
                icon: Icons.edit_location_alt_outlined,
                label: appText(
                  context,
                  'عدّل آخر صفحة قرأتها',
                  'Correct the last page you read',
                ),
                opensScreen: false,
                onTap: () => _choosePlace(context),
              ),
              AppActionRow(
                icon: Icons.restart_alt_rounded,
                label: appText(context, 'ختمة جديدة', 'New khatma'),
                opensScreen: false,
                onTap: () => _discard(context),
              ),
            ],
          ),
        ],
        const SizedBox(height: 18),
        const HadithCard('6275'),
      ],
    );
  }
}

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../../../core/widgets/tamanina_ui.dart';
import '../../../home/ui/widgets/home_visuals.dart';
import '../../../statistics/data/worship_activity.dart';
import '../cubit/adhkar_cubit.dart';
import 'adhkar_detail_screen.dart';

String adhkarCategoryName(
  BuildContext context,
  AdhkarCategory category,
) => switch (category) {
  AdhkarCategory.morning => appText(context, 'أذكار الصباح', 'Morning adhkar'),
  AdhkarCategory.evening => appText(context, 'أذكار المساء', 'Evening adhkar'),
  AdhkarCategory.sleep => appText(context, 'أذكار النوم', 'Bedtime adhkar'),
  AdhkarCategory.postPrayer => appText(
    context,
    'أذكار بعد الصلاة',
    'After prayer',
  ),
  AdhkarCategory.misc => appText(context, 'أذكار متنوعة', 'Other adhkar'),
  AdhkarCategory.situations => appText(
    context,
    'أدعية المواقف',
    'For every occasion',
  ),
  AdhkarCategory.prayer => appText(context, 'أذكار الصلاة', 'In the prayer'),
  AdhkarCategory.quran => appText(
    context,
    'أدعية من القرآن',
    'Duas from the Quran',
  ),
};

IconData _icon(BuildContext context, AdhkarCategory category) =>
    switch (category) {
      AdhkarCategory.morning => platformIcon(
        context,
        Icons.wb_sunny_outlined,
        CupertinoIcons.sunrise,
      ),
      AdhkarCategory.evening => platformIcon(
        context,
        Icons.wb_twilight,
        CupertinoIcons.sunset,
      ),
      AdhkarCategory.sleep => platformIcon(
        context,
        Icons.nightlight_outlined,
        CupertinoIcons.moon,
      ),
      AdhkarCategory.postPrayer => platformIcon(
        context,
        Icons.schedule_outlined,
        CupertinoIcons.clock,
      ),
      AdhkarCategory.misc => platformIcon(
        context,
        Icons.auto_stories_outlined,
        CupertinoIcons.book,
      ),
      AdhkarCategory.situations => platformIcon(
        context,
        Icons.explore_outlined,
        CupertinoIcons.compass,
      ),
      AdhkarCategory.prayer => Icons.mosque_outlined,
      AdhkarCategory.quran => platformIcon(
        context,
        Icons.format_quote_rounded,
        CupertinoIcons.text_quote,
      ),
    };

class AdhkarScreen extends StatelessWidget {
  const AdhkarScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = HomePalette.of(context);
    final theme = Theme.of(context);
    Widget collection(AdhkarCategory category) => ListTile(
      minTileHeight: 58,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      leading: Icon(_icon(context, category), color: colors.accent),
      title: Text(
        adhkarCategoryName(context, category),
        style: theme.textTheme.titleSmall,
      ),
      trailing: Icon(appChevron(context), color: colors.muted, size: 17),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => AdhkarDetailScreen(category: category),
        ),
      ),
    );

    Widget group(List<AdhkarCategory> categories) => HomePanel(
      child: Column(
        children: [
          for (final (index, category) in categories.indexed) ...[
            if (index > 0)
              Divider(
                height: 1,
                indent: 16,
                endIndent: 16,
                color: colors.border,
              ),
            collection(category),
          ],
        ],
      ),
    );

    Widget streak() {
      final count = WorshipLog.currentStreak(activity: WorshipActivity.adhkar);
      final days = MaterialLocalizations.of(context).formatDecimal(count);
      return HomePanel(
        background: HomePalette.deepGreen,
        border: HomePalette.deepGreen,
        artwork: const HomeArt('assets/images/home_horizon.webp'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 19, 18, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                _icon(context, AdhkarCategory.morning),
                color: HomePalette.gold,
                size: 24,
              ),
              const SizedBox(height: 11),
              Text(
                appText(context, 'ورد الأذكار', 'Your daily adhkar'),
                style: theme.textTheme.titleLarge?.copyWith(
                  color: HomePalette.ivory,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                count == 0
                    ? appText(
                        context,
                        'ابدأ بذكر واحد اليوم.',
                        'Start with one dhikr today.',
                      )
                    : appText(
                        context,
                        'أيام الذكر المتتالية: $days',
                        'Adhkar streak: $days days',
                      ),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: HomePalette.mist,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(appText(context, 'الأذكار', 'Adhkar'))),
      body: SafeArea(
        top: false,
        child: ContentFrame(
          maxWidth: 640,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (WorshipLog.isAvailable)
                ValueListenableBuilder(
                  valueListenable: WorshipLog.box.listenable(),
                  builder: (_, _, _) => streak(),
                )
              else
                streak(),
              const SizedBox(height: 12),
              group(const [AdhkarCategory.morning, AdhkarCategory.evening]),
              const SizedBox(height: 22),
              Text(
                appText(
                  context,
                  'أذكار لأوقات أخرى',
                  'Adhkar for other moments',
                ),
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              group(const [
                AdhkarCategory.postPrayer,
                AdhkarCategory.sleep,
                AdhkarCategory.misc,
              ]),
              const SizedBox(height: 22),
              Text(
                appText(context, 'أدعية مأثورة', 'Duas from the sources'),
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              group(const [
                AdhkarCategory.situations,
                AdhkarCategory.quran,
                AdhkarCategory.prayer,
              ]),
            ],
          ),
        ),
      ),
    );
  }
}

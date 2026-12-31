// Hallmark · component: prayer check-in sheet · existing Tamanina visual system
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/widgets/hadith_card.dart';
import '../../../../core/widgets/tamanina_ui.dart';
import '../../../../core/widgets/verse_card.dart';
import '../../../home/ui/widgets/home_visuals.dart';
import '../../../prayer_times/ui/widgets/next_prayer_panel.dart';
import '../../data/prayer_check_in.dart';
import '../../data/streak.dart';
import '../../data/worship_activity.dart';
import 'streak_hero.dart';
import 'streak_share.dart';

/// Asks how a prayer was prayed, logs the answer and shows the streak.
Future<void> showPrayerCheckIn(
  BuildContext context,
  PrayerCheckIn checkIn,
) async {
  await checkIn.markAsked();
  if (!context.mounted) return;
  await showAppSheet<void>(
    context,
    (_) => PrayerCheckInSheet(checkIn: checkIn),
  );
}

enum _Answer { congregation, alone, notYet }

class PrayerCheckInSheet extends StatefulWidget {
  const PrayerCheckInSheet({super.key, required this.checkIn});

  final PrayerCheckIn checkIn;

  @override
  State<PrayerCheckInSheet> createState() => _PrayerCheckInSheetState();
}

class _PrayerCheckInSheetState extends State<PrayerCheckInSheet> {
  _Answer? _answer;

  PrayerCheckIn get _checkIn => widget.checkIn;

  Future<void> _choose(_Answer answer) async {
    HapticFeedback.lightImpact();
    final status = switch (answer) {
      _Answer.congregation => PrayerStatus.congregation,
      _Answer.alone => PrayerStatus.alone,
      _Answer.notYet => null,
    };
    await (status == null
        ? _checkIn.markAsked(askAgain: true)
        : WorshipLog.setPrayerStatus(
            _checkIn.prayer.name,
            _checkIn.date,
            status,
          ));
    if (mounted) setState(() => _answer = answer);
  }

  Future<void> _excuse() async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final message = appText(
      context,
      'لن نسألك عن الصلاة اليوم، وثباتك محفوظ',
      'We will not ask again today, and your streak is safe',
    );
    await WorshipLog.setExcused(_checkIn.date, true);
    if (!mounted) return;
    Navigator.pop(context);
    messenger?.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    child: AnimatedSize(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: switch (_answer) {
        null => _question(context),
        final answer => _result(context, answer),
      },
    ),
  );

  Widget _question(BuildContext context) {
    final type = Theme.of(context).textTheme;
    final prayer = _checkIn.prayer;
    final friday =
        prayer.name == 'Dhuhr' && _checkIn.date.weekday == DateTime.friday;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HomePanel(
          radius: 22,
          background: HomePalette.deepGreen,
          border: HomePalette.gold.withValues(alpha: .28),
          artwork: const Opacity(
            opacity: .42,
            child: HomeArt(
              'assets/images/home_prayer_dome.webp',
              mirrorInEnglish: true,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
            child: Column(
              children: [
                Icon(
                  prayerIcon(prayer.name),
                  color: HomePalette.gold,
                  size: 30,
                ),
                const SizedBox(height: 10),
                Semantics(
                  header: true,
                  child: Text(
                    friday
                        ? appText(
                            context,
                            'هل أدّيت صلاة الجمعة أو الظهر؟',
                            'Have you prayed Jumuah or Dhuhr?',
                          )
                        : appText(
                            context,
                            'هل أدّيت صلاة ${prayer.nameArabic}؟',
                            'Have you prayed ${prayer.name}?',
                          ),
                    textAlign: TextAlign.center,
                    style: type.headlineSmall?.copyWith(
                      color: HomePalette.ivory,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  appText(
                    context,
                    'دخل وقتها ${prayerClock(context, prayer.time)}',
                    'Its time began at ${prayerClock(context, prayer.time)}',
                  ),
                  style: type.bodyMedium?.copyWith(color: HomePalette.mist),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        _Choice(
          icon: Icons.groups_2_outlined,
          label: appText(context, 'في جماعة', 'In congregation'),
          onTap: () => _choose(_Answer.congregation),
        ),
        const SizedBox(height: 8),
        _Choice(
          icon: Icons.person_outline_rounded,
          label: appText(context, 'منفردًا', 'On my own'),
          onTap: () => _choose(_Answer.alone),
        ),
        const SizedBox(height: 8),
        _Choice(
          icon: Icons.schedule_rounded,
          label: appText(context, 'لم أصلِّ بعد', 'Not yet'),
          quiet: true,
          onTap: () => _choose(_Answer.notYet),
        ),
        const SizedBox(height: 12),
        const VerseCard(surah: 2, ayah: 238),
        const SizedBox(height: 4),
        TextButton(
          onPressed: _excuse,
          child: Text(
            appText(context, 'لديّ عذر شرعي اليوم', 'I am excused today'),
          ),
        ),
        Text(
          appText(
            context,
            'يُسجَّل اختيارك في ثباتك على هذا الجهاز فقط',
            'Your answer is kept in your streak, on this device only',
          ),
          textAlign: TextAlign.center,
          style: type.bodySmall?.copyWith(color: HomePalette.of(context).muted),
        ),
      ],
    );
  }

  Widget _result(BuildContext context, _Answer answer) {
    final prayed = answer != _Answer.notYet;
    final inTime = _checkIn.inTime(DateTime.now());
    final streak = Streak.read();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (prayed)
          StreakHero(
            streak: streak,
            flameSize: 88,
            lit: true,
            message: appText(
              context,
              'تقبّل الله منك',
              'May Allah accept it from you',
            ),
          )
        else
          AppSheetHeading(
            horizontalPadding: 4,
            title: inTime
                ? appText(
                    context,
                    'ما زال في الوقت متّسع',
                    'There is still time',
                  )
                : appText(
                    context,
                    'بادر بقضائها الآن',
                    'Make it up as soon as you can',
                  ),
            description: appText(
              context,
              'سنسألك مرة أخرى عندما تفتح التطبيق لاحقًا.',
              'We will ask again when you open the app later.',
            ),
          ),
        const SizedBox(height: 12),
        HadithCard(
          _narration(_checkIn.prayer.name, answer, inTime: inTime),
          brief: prayed,
        ),
        if (prayed && inTime) ...[
          const SizedBox(height: 8),
          _Choice(
            icon: Icons.auto_awesome_outlined,
            label: appText(context, 'أذكار بعد الصلاة', 'Adhkar after prayer'),
            onTap: () => Navigator.popAndPushNamed(
              context,
              AppRoutes.postPrayerAdhkar,
            ),
          ),
        ],
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: FilledButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  prayed
                      ? appText(context, 'متابعة', 'Continue')
                      : appText(context, 'حسنًا', 'OK'),
                ),
              ),
            ),
            if (prayed) ...[
              const SizedBox(width: 10),
              IconButton.filledTonal(
                tooltip: appText(context, 'مشاركة الثبات', 'Share your streak'),
                onPressed: () => shareStreak(context, streak),
                icon: const Icon(Icons.ios_share_rounded),
              ),
            ],
          ],
        ),
      ],
    );
  }

  /// A bundled narration about this prayer and the way it was prayed.
  static String _narration(
    String prayer,
    _Answer answer, {
    required bool inTime,
  }) => switch ((answer, prayer)) {
    (_Answer.notYet, _) => inTime ? '3365' : '65088',
    (_, 'Fajr') => '5435',
    (_Answer.congregation, 'Isha') => '65734',
    (_, 'Asr') => '4198',
    (_Answer.congregation, _) => '3441',
    (_, 'Maghrib') => '3591',
    _ => '4968',
  };
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.icon,
    required this.label,
    required this.onTap,
    this.quiet = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool quiet;

  @override
  Widget build(BuildContext context) {
    final colors = HomePalette.of(context);
    return HomePanel(
      radius: 16,
      background: quiet ? colors.surface : colors.raised,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 14, 10),
          child: Row(
            children: [
              Icon(icon, color: quiet ? colors.muted : colors.accent, size: 24),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: quiet ? colors.muted : colors.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

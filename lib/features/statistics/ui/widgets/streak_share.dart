// Hallmark · component: streak share card · existing Tamanina visual system
import 'package:flutter/material.dart';

import '../../../../core/services/share_picture.dart';
import '../../../../core/widgets/hadith_card.dart';
import '../../../../core/widgets/tamanina_ui.dart';
import '../../../home/ui/widgets/home_visuals.dart';
import '../../data/streak.dart';
import 'streak_hero.dart';

/// Previews the picture and hands it to the phone's share sheet.
Future<void> shareStreak(BuildContext context, Streak streak) =>
    showAppSheet<void>(context, (_) => _ShareSheet(streak: streak));

class _ShareSheet extends StatefulWidget {
  const _ShareSheet({required this.streak});

  final Streak streak;

  @override
  State<_ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<_ShareSheet> {
  final _picture = GlobalKey();
  bool _busy = false;

  Future<void> _share(BuildContext button) async {
    setState(() => _busy = true);
    try {
      await sharePicture(button, _picture, name: 'tamanina-streak');
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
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
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RepaintBoundary(
          key: _picture,
          child: StreakShareCard(streak: widget.streak),
        ),
        const SizedBox(height: 14),
        Builder(
          builder: (button) => FilledButton.icon(
            onPressed: _busy ? null : () => _share(button),
            icon: const Icon(Icons.ios_share_rounded, size: 20),
            label: Text(appText(context, 'مشاركة', 'Share')),
          ),
        ),
      ],
    ),
  );
}

class StreakShareCard extends StatelessWidget {
  const StreakShareCard({super.key, required this.streak});

  final Streak streak;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: HomePalette.night,
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          StreakHero(
            streak: streak,
            lit: streak.length > 0,
            message: appText(
              context,
              'عبادة كل يوم، ولو قليلة',
              'A little worship, every day',
            ),
            footer: const Padding(
              padding: EdgeInsets.only(top: 16),
              child: HadithCard('5845', brief: true, onDark: true),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 12, 0, 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const BrandMark(size: 24),
                const SizedBox(width: 8),
                Text(
                  appText(context, 'طمأنينة', 'Tamanina'),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: HomePalette.ivory,
                    fontFamily: 'Reem Kufi',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

// Hallmark · component: Ramadan day checklist · existing Tamanina visual system
import 'package:flutter/material.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/widgets/section_title.dart';
import '../../../../core/widgets/tamanina_ui.dart';
import '../../../home/ui/widgets/home_visuals.dart';
import '../../../khatma/data/khatma_plan.dart';
import '../../../statistics/data/worship_activity.dart';
import '../../data/fasting_log.dart';
import '../../data/ramadan_deeds.dart';
import 'fasting_day_sheet.dart';

/// What to do today in Ramadan. The app ticks what it already knows about.
class RamadanToday extends StatelessWidget {
  const RamadanToday({super.key, required this.date, required this.evening});

  final DateTime date;

  /// The evening on which the current or coming night begins.
  final DateTime evening;

  DateTime _dateOf(RamadanDeed deed) =>
      deed == RamadanDeed.taraweeh ? evening : date;

  @override
  Widget build(BuildContext context) {
    final palette = HomePalette.of(context);
    final format = MaterialLocalizations.of(context);
    final done = format.formatDecimal(
      RamadanDeed.values.where((deed) => deed.isDone(_dateOf(deed))).length,
    );
    final all = format.formatDecimal(RamadanDeed.values.length);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          appText(context, 'يومك في رمضان', 'Your day in Ramadan'),
          trailing: appText(context, '$done من $all', '$done of $all'),
        ),
        HomePanel(
          child: Column(
            children: [
              for (final (index, deed) in RamadanDeed.values.indexed) ...[
                if (index > 0)
                  Divider(
                    height: 1,
                    indent: 16,
                    endIndent: 16,
                    color: palette.border,
                  ),
                _DeedRow(deed: deed, date: _dateOf(deed)),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _DeedRow extends StatelessWidget {
  const _DeedRow({required this.deed, required this.date});

  final RamadanDeed deed;
  final DateTime date;

  (IconData, String) _label(BuildContext context) => switch (deed) {
    RamadanDeed.fasting => (
      Icons.nights_stay_outlined,
      appText(context, 'صيام اليوم', 'Today’s fast'),
    ),
    RamadanDeed.prayers => (
      Icons.mosque_outlined,
      appText(context, 'الصلوات الخمس', 'The five prayers'),
    ),
    RamadanDeed.quran => (
      Icons.menu_book_outlined,
      KhatmaPlan.saved() == null
          ? appText(context, 'اقرأ من المصحف', 'Read the Mushaf')
          : appText(context, 'ورد الختمة', 'Khatma reading'),
    ),
    RamadanDeed.adhkar => (
      Icons.wb_twilight_rounded,
      appText(context, 'الأذكار', 'Adhkar'),
    ),
    RamadanDeed.taraweeh => (
      Icons.dark_mode_outlined,
      appText(context, 'التراويح أو قيام الليل', 'Taraweeh or night prayer'),
    ),
    RamadanDeed.dua => (
      Icons.front_hand_outlined,
      appText(context, 'دعاء وأنت صائم', 'Dua while fasting'),
    ),
    RamadanDeed.charity => (
      Icons.volunteer_activism_outlined,
      appText(context, 'صدقة أو إفطار صائم', 'Charity or feeding someone'),
    ),
  };

  String? _detail(BuildContext context) {
    final format = MaterialLocalizations.of(context);
    switch (deed) {
      case RamadanDeed.fasting:
        return FastingLog.status(date) == FastStatus.toMakeUp
            ? appText(context, 'يوم تقضيه بعد رمضان', 'A day to make up later')
            : null;
      case RamadanDeed.prayers:
        final count = format.formatDecimal(
          WorshipLog.count(WorshipActivity.prayer, date),
        );
        return appText(context, 'سجّلت $count من 5', '$count of 5 logged');
      case RamadanDeed.quran:
        final plan = KhatmaPlan.saved();
        if (plan == null || plan.isFinished) return null;
        final portion = plan.portion(date);
        final from = format.formatDecimal(KhatmaPlan.mushafPage(portion.from));
        final to = format.formatDecimal(KhatmaPlan.mushafPage(portion.to));
        return appText(context, 'من صفحة $from إلى $to', 'Pages $from to $to');
      default:
        return null;
    }
  }

  void _open(BuildContext context) {
    switch (deed) {
      case RamadanDeed.fasting:
        showFastingDaySheet(context, date);
      case RamadanDeed.prayers:
        Navigator.pushNamed(context, AppRoutes.streak);
      case RamadanDeed.quran:
        Navigator.pushNamed(
          context,
          KhatmaPlan.saved() == null
              ? AppRoutes.mushafReader
              : AppRoutes.khatma,
        );
      case RamadanDeed.adhkar:
        Navigator.pushNamed(context, AppRoutes.azkar);
      case RamadanDeed.taraweeh || RamadanDeed.dua || RamadanDeed.charity:
        deed.tick(date, done: !deed.isDone(date));
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = HomePalette.of(context);
    final (icon, title) = _label(context);
    final detail = _detail(context);
    final done = deed.isDone(date);
    return Semantics(
      checked: done,
      child: ListTile(
        minTileHeight: 58,
        leading: Icon(icon, color: palette.accent),
        title: Text(title),
        subtitle: detail == null ? null : Text(detail),
        trailing: done
            ? Icon(Icons.check_circle_rounded, color: palette.accent)
            : deed.manual
            ? Icon(Icons.circle_outlined, color: palette.muted)
            : Icon(appChevron(context), size: 19, color: palette.muted),
        onTap: () => _open(context),
      ),
    );
  }
}

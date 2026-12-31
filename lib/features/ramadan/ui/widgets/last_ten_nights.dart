// Hallmark · component: last ten nights · existing Tamanina visual system
import 'package:flutter/material.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/widgets/hadith_card.dart';
import '../../../../core/widgets/section_title.dart';
import '../../../../core/widgets/tamanina_ui.dart';
import '../../../home/ui/widgets/home_visuals.dart';
import '../../data/ramadan_deeds.dart';
import '../../data/ramadan_period.dart';

/// The nights from the 21st on. A night comes before its day, so the night of
/// the 21st starts at Maghrib on the 20th.
class LastTenNights extends StatelessWidget {
  const LastTenNights({super.key, required this.month, required this.tonight});

  static const first = 21;

  final RamadanMonth month;

  /// The number of the night we are in.
  final int tonight;

  /// Night prayer is logged on the evening the night begins.
  DateTime _evening(int night) => month.dateOf(night - 1);

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    final format = MaterialLocalizations.of(context);
    final night = format.formatDecimal(tonight);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          appText(context, 'العشر الأواخر', 'The last ten nights'),
          trailing: appText(context, 'ليلة $night', 'Night $night'),
        ),
        HomePanel(
          background: HomePalette.deepGreen,
          border: HomePalette.gold.withValues(alpha: .28),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  spacing: 4,
                  children: [
                    for (var n = first; n <= month.length; n++)
                      Expanded(
                        child: _Night(
                          number: format.formatDecimal(n),
                          odd: n.isOdd,
                          tonight: n == tonight,
                          prayed: RamadanDeed.taraweeh.isDone(_evening(n)),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  appText(
                    context,
                    'الليالي الوتر بالذهبي، والمملوءة ليالٍ قمتها.',
                    'Odd nights are gold. A filled night is one you prayed.',
                  ),
                  style: type.bodySmall?.copyWith(color: HomePalette.mist),
                ),
                const SizedBox(height: 12),
                const HadithCard('ibnmajah-3850', onDark: true),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        HadithCard(tonight.isOdd ? '4540' : '4944'),
      ],
    );
  }
}

/// Zakat al-Fitr, on the days it is given.
class ZakatReminder extends StatelessWidget {
  const ZakatReminder({super.key});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      HadithCard(
        '4520',
        label: appText(
          context,
          'زكاة الفطر قبل صلاة العيد',
          'Zakat al-Fitr, before the Eid prayer',
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
        child: Text(
          appText(
            context,
            'اسأل دار الإفتاء في بلدك عن المقدار هذا العام.',
            'Ask your local fatwa authority for this year’s amount.',
          ),
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: HomePalette.of(context).muted),
        ),
      ),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton.icon(
          onPressed: () => Navigator.pushNamed(context, AppRoutes.zakat),
          icon: const Icon(Icons.calculate_outlined, size: 18),
          label: Text(appText(context, 'حاسبة الزكاة', 'Zakat calculator')),
        ),
      ),
    ],
  );
}

class _Night extends StatelessWidget {
  const _Night({
    required this.number,
    required this.odd,
    required this.tonight,
    required this.prayed,
  });

  final String number;
  final bool odd;
  final bool tonight;
  final bool prayed;

  @override
  Widget build(BuildContext context) {
    final tone = odd ? HomePalette.gold : HomePalette.mist;
    return Semantics(
      label: [
        appText(context, 'ليلة $number', 'Night $number'),
        if (prayed) appText(context, 'قمتها', 'prayed'),
      ].join('، '),
      excludeSemantics: true,
      child: AspectRatio(
        aspectRatio: .82,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: prayed ? tone : null,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: tone.withValues(alpha: tonight ? 1 : .4),
              width: tonight ? 2 : 1,
            ),
          ),
          child: Center(
            child: Text(
              number,
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: tonight || odd ? FontWeight.w800 : FontWeight.w500,
                color: prayed ? HomePalette.onGold : tone,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

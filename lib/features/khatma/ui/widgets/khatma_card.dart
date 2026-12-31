// Hallmark · component: khatma card · existing Tamanina visual system
import 'package:flutter/material.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/widgets/tamanina_ui.dart';
import '../../../home/ui/widgets/home_visuals.dart';
import '../../data/khatma_plan.dart';
import 'khatma_ring.dart';

/// Today's reading of the khatma, or an invitation to start one.
class KhatmaCard extends StatelessWidget {
  const KhatmaCard({super.key, required this.today});

  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    final plan = KhatmaPlan.saved();
    return HomePanel(
      background: HomePalette.deepGreen,
      artwork: const Opacity(
        opacity: .22,
        child: HomeArt('assets/images/journey_quran.webp'),
      ),
      onTap: () => Navigator.pushNamed(context, AppRoutes.khatma),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    plan == null
                        ? appText(
                            context,
                            'اختم القرآن',
                            'Read the whole Quran',
                          )
                        : appText(context, 'ختمتك', 'Your khatma'),
                    style: type.titleLarge?.copyWith(color: HomePalette.ivory),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    khatmaLine(context, plan, today),
                    style: type.bodyMedium?.copyWith(color: HomePalette.mist),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            if (plan == null)
              Icon(appChevron(context), size: 19, color: HomePalette.gold)
            else
              KhatmaRing(progress: plan.progress, size: 58),
          ],
        ),
      ),
    );
  }
}

/// One line on what is left to read today.
String khatmaLine(BuildContext context, KhatmaPlan? plan, DateTime today) {
  if (plan == null) {
    return appText(
      context,
      'نقسّم المصحف على أيامك ونتابع معك',
      'We divide the Mushaf over your days and keep your place',
    );
  }
  if (plan.isFinished) {
    return appText(context, 'أتممت الختمة، تقبّل الله', 'You have finished');
  }
  if (plan.isPortionDone(today)) {
    return appText(context, 'أتممت ورد اليوم', 'Today’s reading is done');
  }
  final format = MaterialLocalizations.of(context);
  final portion = plan.portion(today);
  final from = format.formatDecimal(KhatmaPlan.mushafPage(plan.done + 1));
  final to = format.formatDecimal(KhatmaPlan.mushafPage(portion.to));
  return appText(
    context,
    'ورد اليوم: من صفحة $from إلى $to',
    'Today: pages $from to $to',
  );
}

/// A number of pages in words, such as "3 صفحات" or "3 pages".
String pagesLabel(int count, String number, {required bool arabic}) {
  if (!arabic) return '$number ${count == 1 ? 'page' : 'pages'}';
  final rest = count % 100;
  return switch (count) {
    1 => 'صفحة واحدة',
    2 => 'صفحتان',
    _ => '$number ${rest >= 3 && rest <= 10 ? 'صفحات' : 'صفحة'}',
  };
}

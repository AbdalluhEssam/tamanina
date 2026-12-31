// Hallmark · screen: Ramadan hadith and duas · existing Tamanina visual system
import 'package:flutter/material.dart';

import '../../../../core/widgets/hadith_card.dart';
import '../../../../core/widgets/tamanina_ui.dart';

/// Narrations on Ramadan, by the moment they are needed.
class RamadanReadingScreen extends StatefulWidget {
  const RamadanReadingScreen({super.key});

  @override
  State<RamadanReadingScreen> createState() => _RamadanReadingScreenState();
}

class _RamadanReadingScreenState extends State<RamadanReadingScreen> {
  static const _topics = [
    (
      ar: 'السحور والإفطار',
      en: 'Suhoor and iftar',
      ids: ['65511', '4498', '4438', '6185', '4457', '6105', '10110', '6271'],
    ),
    (
      ar: 'فضل الصيام',
      en: 'Virtue of fasting',
      ids: ['4196', '10107', '3546', '3738'],
    ),
    (
      ar: 'صيامك',
      en: 'Your fast',
      ids: ['4525', '66270', '65508', '4439', '3449'],
    ),
    (
      ar: 'القيام والقرآن',
      en: 'Night prayer and Quran',
      ids: ['65512', '6179', '65240'],
    ),
    (
      ar: 'العشر الأواخر',
      en: 'The last ten nights',
      ids: ['ibnmajah-3850', '4202', '4540', '4944', '3755', '4495'],
    ),
    (ar: 'زكاة الفطر', en: 'Zakat al-Fitr', ids: ['4520', '65602', '4454']),
    (
      ar: 'الهلال وما بعد رمضان',
      en: 'The new moon, and after',
      ids: ['6177', '65492', '65504', '65523'],
    ),
  ];

  int _topic = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        appText(context, 'أدعية وأحاديث رمضان', 'Ramadan duas and hadith'),
      ),
    ),
    body: SafeArea(
      top: false,
      child: ContentFrame(
        maxWidth: 640,
        child: ListView(
          // Each topic starts from its first narration.
          key: ValueKey(_topic),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (index, topic) in _topics.indexed)
                  ChoiceChip(
                    label: Text(appText(context, topic.ar, topic.en)),
                    selected: index == _topic,
                    onSelected: (_) => setState(() => _topic = index),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            for (final id in _topics[_topic].ids)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: HadithCard(id),
              ),
            Text(
              appText(
                context,
                'هذه أحاديث للتذكير. لحكم حالتك اسأل أهل العلم.',
                'These narrations are reminders. Ask a scholar about your own case.',
              ),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

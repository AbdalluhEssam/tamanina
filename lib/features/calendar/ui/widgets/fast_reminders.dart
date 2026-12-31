// Hallmark · component: voluntary fast reminders · existing Tamanina visual system
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/services/reminder_updates.dart';
import '../../../../core/widgets/section_title.dart';
import '../../../../core/widgets/tamanina_ui.dart';
import '../../data/fast_reminder.dart';

/// Chooses the voluntary fasts to be reminded of, and the time.
class FastReminders extends StatefulWidget {
  const FastReminders({super.key});

  @override
  State<FastReminders> createState() => _FastRemindersState();
}

class _FastRemindersState extends State<FastReminders> {
  SharedPreferences? _preferences;
  bool _denied = false;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((preferences) {
      if (mounted) setState(() => _preferences = preferences);
    });
  }

  Future<void> _turn(
    SharedPreferences preferences,
    FastReminder reminder,
    bool on,
  ) async {
    await reminder.save(preferences, on: on);
    if (!mounted) return;
    setState(() => _denied = false);
    final allowed = await updateReminders(turnedOn: on);
    if (mounted) setState(() => _denied = !allowed);
  }

  Future<void> _pickTime(SharedPreferences preferences, TimeOfDay time) async {
    final picked = await showTimePicker(context: context, initialTime: time);
    if (picked == null) return;
    await FastReminder.saveMinuteOfDay(
      preferences,
      picked.hour * 60 + picked.minute,
    );
    if (mounted) setState(() {});
    await updateReminders();
  }

  @override
  Widget build(BuildContext context) {
    final preferences = _preferences;
    if (preferences == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final minute = FastReminder.minuteOfDay(preferences);
    final time = TimeOfDay(hour: minute ~/ 60, minute: minute % 60);
    final any = FastReminder.values.any((it) => it.isOn(preferences));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          appText(
            context,
            'ذكّرني بصيام التطوع في الليلة السابقة',
            'Remind me of voluntary fasts the evening before',
          ),
        ),
        AppActionGroup(
          children: [
            for (final reminder in FastReminder.values)
              SwitchListTile.adaptive(
                title: Text(switch (reminder) {
                  FastReminder.week => appText(
                    context,
                    'الإثنين والخميس',
                    'Mondays and Thursdays',
                  ),
                  FastReminder.whiteDays => appText(
                    context,
                    'الأيام البيض (13 و14 و15)',
                    'White days (13, 14 and 15)',
                  ),
                  FastReminder.greatDays => appText(
                    context,
                    'عرفة وتاسوعاء وعاشوراء',
                    'Arafah, Tasua and Ashura',
                  ),
                }),
                value: reminder.isOn(preferences),
                onChanged: (on) => _turn(preferences, reminder, on),
              ),
            if (any)
              ListTile(
                minTileHeight: 56,
                title: Text(appText(context, 'وقت التذكير', 'Reminder time')),
                trailing: Text(
                  time.format(context),
                  style: theme.textTheme.titleSmall,
                ),
                onTap: () => _pickTime(preferences, time),
              ),
          ],
        ),
        if (_denied)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
            child: Text(
              appText(
                context,
                'اسمح بالإشعارات من إعدادات الجهاز ليصلك التذكير.',
                'Allow notifications in your device settings to be reminded.',
              ),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ),
      ],
    );
  }
}

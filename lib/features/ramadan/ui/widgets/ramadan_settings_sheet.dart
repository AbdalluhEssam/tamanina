// Hallmark · component: Ramadan settings · existing Tamanina visual system
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/services/reminder_updates.dart';
import '../../../../core/widgets/labeled_choices.dart';
import '../../../../core/widgets/tamanina_ui.dart';
import '../../../calendar/ui/widgets/hijri_shift_picker.dart';
import '../../data/ramadan_reminders.dart';

/// Reminders for suhoor and iftar, and the day the month starts.
Future<void> showRamadanSettings(BuildContext context) async {
  final preferences = await SharedPreferences.getInstance();
  if (!context.mounted) return;
  await showAppSheet<void>(
    context,
    (_) => _RamadanSettings(preferences: preferences),
  );
}

class _RamadanSettings extends StatefulWidget {
  const _RamadanSettings({required this.preferences});

  final SharedPreferences preferences;

  @override
  State<_RamadanSettings> createState() => _RamadanSettingsState();
}

class _RamadanSettingsState extends State<_RamadanSettings> {
  bool _denied = false;

  Future<void> _remind(RamadanReminder reminder, int minutes) async {
    await reminder.save(widget.preferences, minutes);
    if (!mounted) return;
    setState(() => _denied = false);
    final allowed = await updateReminders(turnedOn: minutes > 0);
    if (mounted) setState(() => _denied = !allowed);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final format = MaterialLocalizations.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSheetHeading(
            title: appText(context, 'ضبط رمضان', 'Ramadan settings'),
            horizontalPadding: 0,
          ),
          for (final reminder in RamadanReminder.values) ...[
            LabeledChoices(
              title: switch (reminder) {
                RamadanReminder.suhoor => appText(
                  context,
                  'ذكّرني بالسحور قبل الفجر',
                  'Remind me of suhoor before Fajr',
                ),
                RamadanReminder.iftar => appText(
                  context,
                  'ذكّرني بالدعاء قبل المغرب',
                  'Remind me to make dua before Maghrib',
                ),
              },
              options: [
                (0, appText(context, 'بدون', 'Off')),
                for (final minutes in reminder.choices)
                  (
                    minutes,
                    appText(
                      context,
                      '${format.formatDecimal(minutes)} د',
                      '${format.formatDecimal(minutes)} min',
                    ),
                  ),
              ],
              selected: reminder.minutes(widget.preferences),
              onSelected: (minutes) => _remind(reminder, minutes),
            ),
            const SizedBox(height: 18),
          ],
          if (_denied)
            Padding(
              padding: const EdgeInsets.only(bottom: 18),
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
          const HijriShiftPicker(),
        ],
      ),
    );
  }
}

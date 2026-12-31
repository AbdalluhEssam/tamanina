import 'package:flutter/material.dart';

import '../../../../core/calendar/hijri_day.dart';
import '../../../../core/services/reminder_updates.dart';
import '../../../../core/widgets/labeled_choices.dart';
import '../../../../core/widgets/tamanina_ui.dart';

/// Moves the Hijri date to the one the user's country announced.
class HijriShiftPicker extends StatelessWidget {
  const HijriShiftPicker({super.key, this.now = DateTime.now});

  final DateTime Function() now;

  Future<void> _save(int days) async {
    await HijriDay.saveShift(days);
    // Some reminders follow the days of the month.
    await updateReminders();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    return ValueListenableBuilder(
      valueListenable: HijriDay.shift,
      builder: (context, shift, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          LabeledChoices(
            title: appText(
              context,
              'التاريخ الهجري اليوم: ${HijriDay.of(now()).label(arabic: arabic)}',
              'Hijri date today: ${HijriDay.of(now()).label(arabic: arabic)}',
            ),
            options: [
              for (
                var days = -HijriDay.maxShift;
                days <= HijriDay.maxShift;
                days++
              )
                (
                  days,
                  days == 0
                      ? appText(context, 'كما هو', 'As is')
                      : '\u200E${days > 0 ? '+' : '−'}${days.abs()}',
                ),
            ],
            selected: shift,
            onSelected: _save,
          ),
          Text(
            appText(
              context,
              'عدّله إذا أعلنت بلدك الهلال قبل التقويم أو بعده.',
              'Change it if your country sights the moon earlier or later.',
            ),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

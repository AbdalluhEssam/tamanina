// Hallmark · screen: Hijri calendar · existing Tamanina visual system
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../../../core/calendar/hijri_day.dart';
import '../../../../core/widgets/hadith_card.dart';
import '../../../../core/widgets/tamanina_ui.dart';
import '../../../statistics/data/worship_activity.dart';
import '../../data/occasion.dart';
import '../widgets/calendar_hero.dart';
import '../widgets/calendar_month.dart';
import '../widgets/fast_reminders.dart';
import '../widgets/hijri_shift_picker.dart';
import '../widgets/occasion_day.dart';
import '../widgets/upcoming_occasions.dart';

/// The Hijri year, its occasions and the fasts that go with them.
class HijriCalendarScreen extends StatefulWidget {
  const HijriCalendarScreen({super.key, this.now = DateTime.now});

  final DateTime Function() now;

  @override
  State<HijriCalendarScreen> createState() => _HijriCalendarScreenState();
}

class _HijriCalendarScreenState extends State<HijriCalendarScreen> {
  final _scroll = ScrollController();
  final _changes = Listenable.merge([
    HijriDay.shift,
    if (WorshipLog.isAvailable) WorshipLog.box.listenable(),
  ]);
  late DateTime _selected = WorshipLog.day(widget.now());

  /// Months away from the one the selected day is in.
  int _offset = 0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _select(DateTime date) => setState(() {
    _selected = date;
    _offset = 0;
  });

  void _show(DateTime date) {
    _select(date);
    if (MediaQuery.disableAnimationsOf(context)) return _scroll.jumpTo(0);
    _scroll.animateTo(
      0,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(appText(context, 'التقويم الهجري', 'Hijri calendar')),
      actions: [
        IconButton(
          tooltip: appText(context, 'ضبط التاريخ', 'Adjust the date'),
          onPressed: () => showAppSheet<void>(
            context,
            (_) => SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: HijriShiftPicker(now: widget.now),
            ),
          ),
          icon: const Icon(Icons.tune_rounded),
        ),
      ],
    ),
    body: SafeArea(
      top: false,
      child: ContentFrame(
        maxWidth: 640,
        child: ListenableBuilder(
          listenable: _changes,
          builder: (context, _) => _content(context),
        ),
      ),
    ),
  );

  Widget _content(BuildContext context) {
    final today = WorshipLog.day(widget.now());
    final selected = HijriDay.of(_selected);
    final index = selected.year * 12 + selected.month - 1 + _offset;
    final month = HijriMonth(index ~/ 12, index % 12 + 1);
    final note = Occasion.monthHadith(month.month);
    const gap = SizedBox(height: 22);
    return ListView(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        CalendarHero(today: today, onTap: () => _show(today)),
        const SizedBox(height: 14),
        CalendarMonth(
          month: month,
          today: today,
          selected: _selected,
          onSelected: _select,
          onMove: (by) {
            final year = (index + by) ~/ 12;
            if (year < HijriDay.firstYear || year > HijriDay.lastYear) return;
            setState(() => _offset += by);
          },
        ),
        const SizedBox(height: 14),
        OccasionDay(date: _selected, today: today),
        if (note != null) ...[
          const SizedBox(height: 12),
          HadithCard(
            note,
            label: appText(
              context,
              'في شهر ${month.name(arabic: true)}',
              'In ${month.name(arabic: false)}',
            ),
          ),
        ],
        gap,
        UpcomingOccasions(today: today, onSelected: _show),
        gap,
        const FastReminders(),
      ],
    );
  }
}

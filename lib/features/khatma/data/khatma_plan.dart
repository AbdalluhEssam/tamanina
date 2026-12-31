import 'dart:convert';
import 'dart:math' as math;

import '../../statistics/data/worship_activity.dart';

/// Reading the whole Quran, once or more, over a number of days.
///
/// Pages are counted from the start of the plan, so in a second reading page 1
/// of the Mushaf is page 605 of the plan.
class KhatmaPlan {
  KhatmaPlan({
    required DateTime start,
    required this.days,
    this.times = 1,
    Map<String, int> reached = const {},
  }) : start = WorshipLog.day(start),
       _reached = Map.unmodifiable(reached);

  factory KhatmaPlan._fromJson(Map<String, dynamic> json) => KhatmaPlan(
    start: DateTime.parse(json['start'] as String),
    days: json['days'] as int,
    times: json['times'] as int,
    reached: (json['reached'] as Map).cast<String, int>(),
  );

  static const mushafPages = 604;
  static const maxTimes = 10;
  static const _key = 'khatma_plan';

  final DateTime start;
  final int days;
  final int times;

  /// The last page finished on each day that had any reading.
  final Map<String, int> _reached;

  int get pages => mushafPages * times;
  int get done => _reached.values.fold(0, math.max);
  bool get isFinished => done >= pages;
  double get progress => done / pages;

  DateTime get lastDay =>
      DateTime(start.year, start.month, start.day + days - 1);

  /// Which reading the user is in, from one.
  int get round => math.min(done ~/ mushafPages + 1, times);

  /// The Mushaf page to open next.
  int get nextPage => mushafPage(math.min(done + 1, pages));

  static int mushafPage(int planPage) => (planPage - 1) % mushafPages + 1;

  static String _date(DateTime date) =>
      WorshipLog.day(date).toIso8601String().split('T').first;

  int _doneBefore(DateTime day) {
    final today = _date(day);
    return _reached.entries
        .where((entry) => entry.key.compareTo(today) < 0)
        .fold(0, (most, entry) => math.max(most, entry.value));
  }

  /// Days left including [today]. Late readers still get a portion.
  int daysLeft(DateTime today) {
    final first = today.isBefore(start) ? start : WorshipLog.day(today);
    final left =
        DateTime.utc(
          lastDay.year,
          lastDay.month,
          lastDay.day,
        ).difference(DateTime.utc(first.year, first.month, first.day)).inDays +
        1;
    return math.max(1, left);
  }

  /// The pages to read [today], in plan pages. What was missed on earlier days
  /// is spread over the days left.
  ({int from, int to}) portion(DateTime today) {
    final before = _doneBefore(today);
    final share = ((pages - before) / daysLeft(today)).ceil();
    return (
      from: math.min(before + 1, pages),
      to: math.min(before + share, pages),
    );
  }

  bool isPortionDone(DateTime today) => done >= portion(today).to;

  int readOn(DateTime today) => math.max(0, done - _doneBefore(today));

  /// This plan after finishing up to [page] on [today]. Moving back also
  /// corrects the days before.
  KhatmaPlan reach(int page, DateTime today) {
    final target = page.clamp(0, pages);
    return KhatmaPlan(
      start: start,
      days: days,
      times: times,
      reached: {
        for (final MapEntry(:key, :value) in _reached.entries)
          key: math.min(value, target),
        _date(today): target,
      },
    );
  }

  static KhatmaPlan? saved() {
    if (!WorshipLog.isAvailable) return null;
    final json = WorshipLog.box.get(_key) as String?;
    if (json == null) return null;
    try {
      return KhatmaPlan._fromJson(jsonDecode(json) as Map<String, dynamic>);
    } on Object {
      return null;
    }
  }

  Future<void> save() => WorshipLog.box.put(
    _key,
    jsonEncode({
      'start': _date(start),
      'days': days,
      'times': times,
      'reached': _reached,
    }),
  );

  static Future<void> discard() => WorshipLog.box.delete(_key);

  /// Moves the plan on when its next page was read in the Mushaf.
  static Future<void> pageRead(int mushafPage, [DateTime? now]) async {
    final plan = saved();
    if (plan == null || plan.isFinished || plan.nextPage != mushafPage) return;
    await plan.reach(plan.done + 1, now ?? DateTime.now()).save();
  }
}

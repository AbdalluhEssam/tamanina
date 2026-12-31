import '../../khatma/data/khatma_plan.dart';
import '../../statistics/data/worship_activity.dart';
import 'fasting_log.dart';

/// The acts of worship followed on each day of Ramadan.
enum RamadanDeed {
  fasting,
  prayers,
  quran,
  adhkar,
  taraweeh(manual: true),
  dua(manual: true),
  charity(manual: true);

  const RamadanDeed({this.manual = false});

  /// Ticked by the user. The others follow from what the app already logs.
  final bool manual;

  bool isDone(DateTime date) => switch (this) {
    fasting => FastingLog.status(date) == FastStatus.fasted,
    prayers => WorshipLog.count(WorshipActivity.prayer, date) >= 5,
    quran => _readQuran(date),
    adhkar => WorshipLog.hasActivity(date, activity: WorshipActivity.adhkar),
    taraweeh || dua || charity => _ticked(date).contains(name),
  };

  Future<void> tick(DateTime date, {required bool done}) async {
    assert(manual, 'Only the user ticks $name');
    if (!WorshipLog.isAvailable) return;
    final names = {..._ticked(date)};
    done ? names.add(name) : names.remove(name);
    await WorshipLog.box.put(_key(date), names.toList());
  }

  static bool _readQuran(DateTime date) {
    final plan = KhatmaPlan.saved();
    return plan != null && !plan.isFinished
        ? plan.isPortionDone(date)
        : WorshipLog.hasActivity(date, activity: WorshipActivity.quran);
  }

  static String _key(DateTime date) =>
      'ramadan_deeds_${WorshipLog.day(date).toIso8601String().split('T').first}';

  static List<String> _ticked(DateTime date) => !WorshipLog.isAvailable
      ? const []
      : List<String>.from(
          WorshipLog.box.get(_key(date), defaultValue: const <String>[])
              as List,
        );
}

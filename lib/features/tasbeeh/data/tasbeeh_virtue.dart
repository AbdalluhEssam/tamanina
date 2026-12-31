/// Which narration belongs to which dhikr.
///
/// Each id is a text in `HadithLibrary`. A narration that promises a reward for
/// a set number is only shown for the counter that reaches that number.
abstract final class TasbeehVirtue {
  /// 33 tasbeeh, 33 tahmeed, 34 takbeer.
  static const afterPrayer = '6259';

  static const _tahlil = '3567';
  static const _istighfar = '4809';
  static const _salawat = '65928';
  static const _salawatEnglish = '65087';
  static const _subhanAllahWaBihamdih = '5516';
  static const _laHawla = '5477';
  static const _anyDhikr = '4716';

  /// The narration for a counter: -1 is the three-stage tasbeeh, the rest are
  /// the single-phrase counters in the order the tasbeeh screen lists them.
  static String forMode(int mode, {required bool arabic}) => switch (mode) {
    -1 => afterPrayer,
    0 => _tahlil,
    1 => _istighfar,
    // The shorter narration has no published English translation.
    2 => arabic ? _salawat : _salawatEnglish,
    3 => _subhanAllahWaBihamdih,
    4 => _laHawla,
    _ => _anyDhikr,
  };
}

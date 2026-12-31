import '../../../core/calendar/hijri_day.dart';

/// What is said about fasting on a day.
enum FastRuling { obligatory, recommended, forbidden }

/// A day or season with an act of worship tied to it.
///
/// Only what a graded narration supports is listed, and [hadith] names it.
enum Occasion {
  ramadan(FastRuling.obligatory, ['10107']),
  lastTen(FastRuling.obligatory, ['4540']),
  eidFitr(FastRuling.forbidden, ['muslim-1138']),
  tenDays(FastRuling.recommended, ['6255']),
  arafah(FastRuling.recommended, ['65874']),
  eidAdha(FastRuling.forbidden, ['muslim-1138']),
  tashreeq(FastRuling.forbidden, ['65519']),
  tasua(FastRuling.recommended, ['muslim-1134']),
  ashura(FastRuling.recommended, ['65874', '10121']),
  whiteDay(FastRuling.recommended, ['tirmidhi-761']),
  monday(FastRuling.recommended, ['6183']),
  thursday(FastRuling.recommended, ['6183']);

  const Occasion(this.ruling, this.hadith);

  final FastRuling ruling;
  final List<String> hadith;

  bool get isEid => this == eidFitr || this == eidAdha;

  String name({required bool arabic}) => switch (this) {
    ramadan => arabic ? 'رمضان' : 'Ramadan',
    lastTen => arabic ? 'العشر الأواخر' : 'The last ten nights',
    eidFitr => arabic ? 'عيد الفطر' : 'Eid al-Fitr',
    tenDays => arabic ? 'عشر ذي الحجة' : 'Ten days of Dhul Hijjah',
    arafah => arabic ? 'يوم عرفة' : 'Day of Arafah',
    eidAdha => arabic ? 'عيد الأضحى' : 'Eid al-Adha',
    tashreeq => arabic ? 'أيام التشريق' : 'Days of Tashreeq',
    tasua => arabic ? 'تاسوعاء' : 'Tasua',
    ashura => arabic ? 'عاشوراء' : 'Ashura',
    whiteDay => arabic ? 'الأيام البيض' : 'White days',
    monday => arabic ? 'الإثنين' : 'Monday',
    thursday => arabic ? 'الخميس' : 'Thursday',
  };

  /// What falls on [date], the most particular first.
  static List<Occasion> on(DateTime date) {
    final hijri = HijriDay.of(date);
    final day = hijri.day;
    final season = switch (hijri.month) {
      HijriDay.ramadan => day > 20 ? lastTen : ramadan,
      HijriDay.shawwal when day == 1 => eidFitr,
      HijriDay.dhulHijjah when day < 9 => tenDays,
      HijriDay.dhulHijjah when day == 9 => arafah,
      HijriDay.dhulHijjah when day == 10 => eidAdha,
      HijriDay.dhulHijjah when day <= 13 => tashreeq,
      HijriDay.muharram when day == 9 => tasua,
      HijriDay.muharram when day == 10 => ashura,
      _ => null,
    };
    return [
      ?season,
      // Voluntary fasts have no place where one is owed or not allowed.
      if (season == null || season.ruling == FastRuling.recommended) ...[
        if (day >= 13 && day <= 15) whiteDay,
        if (date.weekday == DateTime.monday) monday,
        if (date.weekday == DateTime.thursday) thursday,
      ],
    ];
  }

  /// The occasions of the coming year with their first day, nearest first.
  static List<(Occasion, DateTime)> upcoming(DateTime from) {
    final today = DateTime(from.year, from.month, from.day);
    final year = HijriDay.of(today).year;
    final dates = [
      for (final (occasion, month, day) in [
        (ashura, HijriDay.muharram, 10),
        (ramadan, HijriDay.ramadan, 1),
        (eidFitr, HijriDay.shawwal, 1),
        (tenDays, HijriDay.dhulHijjah, 1),
        (arafah, HijriDay.dhulHijjah, 9),
        (eidAdha, HijriDay.dhulHijjah, 10),
      ])
        (
          occasion,
          [
            for (final year in [year, year + 1])
              HijriMonth(year, month).dateOf(day),
          ].firstWhere((date) => !date.isBefore(today)),
        ),
    ];
    return dates..sort((a, b) => a.$2.compareTo(b.$2));
  }

  /// A narration about fasting in a Hijri [month] as a whole.
  static String? monthHadith(int month) => switch (month) {
    HijriDay.muharram => '11261',
    HijriDay.shaban => '65517',
    HijriDay.shawwal => '65523',
    _ => null,
  };
}

# Worship companion

What the app does around prayer, Ramadan and the Quran, and the rules behind it.

## Ramadan

`lib/features/ramadan` is reached from Home. During Ramadan its entry sits right under the prayer card
and shows the iftar time. The rest of the year it shows how long is left.

| Part | Rule |
|---|---|
| Hijri date | Umm al-Qura, read only through `HijriDay` (`lib/core/calendar/hijri_day.dart`). The user can shift it by up to two days when their country announces another date; every Hijri date in the app follows. |
| Countdown | To Fajr at night, to Maghrib by day (`FastClock`). |
| Imsak column | Ten minutes before Fajr, marked as a precaution. Fasting starts at Fajr. |
| Today's deeds | Fasting, prayers, Quran and adhkar are ticked from what the app already logs. Tarawih, dua and charity are ticked by hand. |
| Fasting log | A day is *fasted* or *to make up* (`FastingLog`). Days to make up, an earlier balance and days already made up give the days still owed. The six days of Shawwal are counted after Eid. |
| Reminders | Suhoor (minutes before Fajr) and dua before Maghrib. Off until the user picks a time. Notification ids 23000–23059. Quiet hours do not hide them, because the user chose the time. |

They are planned in the same time-sorted list as prayer alerts, so they count towards the 64 pending
notifications iOS allows.

## Hijri calendar and voluntary fasts

`lib/features/calendar`, opened from the date on Home.

- `Occasion.on(date)` lists what falls on a day. It holds only what a graded narration supports, and
  each occasion names its narration. Days whose observance scholars differ on are left out.
- A day is never both recommended and forbidden: Ramadan, the two Eids and Tashreeq hide the weekly and
  white-day fasts (`test/calendar_test.dart` checks a whole year).
- A fast logged here is the same record as in the Ramadan screen (`FastingLog`).
- `FastReminder` tells the user the evening before a voluntary fast. Off until chosen. Notification ids
  23100–23129.

## Zakat

`Zakat` (`lib/features/zakat`) takes a fortieth once wealth less debts reaches the value of 85 grams of
gold. The rule follows Egypt's Dar al-Ifta, fatwas
[6203](https://www.dar-alifta.org/ar/fatwa/details/16827) and
[6231](https://www.dar-alifta.org/ar/fatwa/details/17117). The user types the price of gold, because
authorities differ on the karat. Nothing typed is stored.

## Khatma

`KhatmaPlan` (`lib/features/khatma/data/khatma_plan.dart`) spreads 604 pages, times the number of
khatmas, over the days left. Missed pages are divided again instead of piling up. A page counts once
it has been open for 15 seconds in the Mushaf reader and is the next page of the plan; leafing
through does not count.

## Tafsir

Long-press an ayah in either Mushaf layout for its meaning, or open **تفسير الصفحة** from the page
menu or **تفسير القرآن** from the Quran tab. Both texts are bundled and read off the main thread
(`QuranNotes`).

## Prayer check-in and streak

- `PrayerCheckIn` asks about the latest prayer when the app is opened at least 15 minutes after its
  time: in congregation, on my own, or not yet. It asks once per prayer; "not yet" asks again after 30
  minutes. It can be turned off in the notification settings.
- `Streak` counts days with any logged worship. Days marked as excused neither add to it nor break it.

## Adhkar and duas

`assets/data/adhkar/` holds eight collections (`AdhkarCategory`). The first five are routines that are
counted and completed daily; situations, Quran duas and prayer duas are for looking up, with a search.

An item is either `arabicText` or a reference to the bundled Quran (`"verses": "2:255"`), with:

- `hadith`: ids of the narrations in `hadith.json` it is taken from. Its source and grade come from there.
- `count`: more than one only when a narration gives the number.
- `id`: never change or reuse one. Favourites and daily counts are stored by it.

To add a dhikr, copy its words from the narration and name the id. A HadeethEnc id is fetched by the
next run of `tool/build_sacred_texts.py`; anything else goes in that script's `BOOK_HADITH` or in
`tool/graded_narrations.json`, with its grade and the page it was read on. `test/adhkar_test.dart`
fails when the words are not in the narration, when a grade is weak or when an id disappears.

## Prayer times in the notification shade and widgets

- **Android:** `PrayerBoard.kt` keeps one silent notification with the current prayer, a running
  countdown and today's times. Android runs the clocks; the app redraws only at prayer times and at
  midnight.
- **iOS** has no permanent notification. The prayer widget offers lock-screen sizes instead.
- **Widgets offered:** Prayer/Dhikr, Moment of dhikr, Tasbeeh, Streak. Morning, Evening and Quran only
  opened a screen, so they are hidden from the picker. Copies already placed keep working.

## Text and audio sources

| Content | Source | Terms |
|---|---|---|
| Hadith (`assets/data/hadith.json`) | [HadeethEnc.com](https://hadeethenc.com) | Unmodified, with attribution and version |
| At-Tafsir al-Muyassar, Saheeh International (`assets/data/quran_notes/`) | [QuranEnc.com](https://quranenc.com) | Unmodified, with attribution and version |
| Narrations HadeethEnc does not carry | [fawazahmed0/hadith-api](https://github.com/fawazahmed0/hadith-api), Arabic only | The Unlicense |
| Seven graded narrations (`tool/graded_narrations.json`) | [en.tohed.com](https://en.tohed.com), page address kept with each one | Classical text and Al-Albani's grade |
| Recitations | `cdn.islamic.network`, [EveryAyah.com](https://everyayah.com) | Streamed or downloaded by the user, not bundled |

`python3 tool/build_sacred_texts.py` rebuilds the bundled texts. Never edit them by hand, and never add
a narration without its source and grade.

## Previews

`test/preview/` renders screens to images without a device. The files do not end in `_test.dart`, so
the normal test run skips them.
